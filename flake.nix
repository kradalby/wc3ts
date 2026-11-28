{
  # Inputs are tack pins (.tack/pins.toml); `tack update` moves them.
  # Placeholders so plain flakes can `follows` them (manic-systems/tack#260);
  # an https empty file because garnix rejects file:///dev/null.
  inputs = {
    empty = {
      url = "file+https://raw.githubusercontent.com/NixOS/nixpkgs/619c39f6eac5d1ed6b8f073a9414baf7034b2356/nixos/tests/empty-file";
      flake = false;
    };
    nixpkgs.follows = "empty";
    go.follows = "empty";
    flake-utils.follows = "empty";
  };

  outputs =
    { self, ... }@args:
    let
      inputs = (import ./.tack) {
        overrides = args.tackOverrides or { };
        flakeInputs = args;
      };
      inherit (inputs) nixpkgs flake-utils kranix;
      kn = kranix.lib;
      callApp = pkgs: kn.callGoApp pkgs inputs.go ./package.nix { };
      common =
        pkgs:
        let
          package = callApp pkgs;
        in
        {
          inherit pkgs package;
          inherit (package) pname vendorHash;
          root = ./.;
          # go.dev's newest Go; nixpkgs lags it.
          goSource = inputs.go;
        };
    in
    {
      overlays.default = final: _: { wc3ts = callApp final; };
    }
    # eachDefaultSystem still lists x86_64-darwin, which nixpkgs 26.11 dropped:
    # evaluating any output for it throws.
    // flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        common' = common pkgs;
        tools = kn.goDevTools common';
      in
      {
        packages.default = callApp pkgs;

        formatter = kn.formatter common';

        checks = {
          build = callApp pkgs;
          golangci-lint = kn.goLint common';
          formatting = kn.goFormat common';
          goreleaser = pkgs.runCommand "goreleaser-check" { nativeBuildInputs = [ pkgs.goreleaser ]; } ''
            cp -r ${self} source
            chmod -R u+w source
            cd source
            goreleaser check
            touch $out
          '';
        };

        devShells.default = pkgs.mkShell {
          buildInputs = with pkgs; [
            # Go
            tools.go
            tools.gopls

            # Linting and Formatting
            tools.golangci-lint
            tools.gofumpt
            tools.gotools # provides goimports
            golines
            nixfmt

            # Build
            gnumake

            # Pre-commit
            prek

            # Testing
            gotestsum

            # Release
            goreleaser

            # Icons / packaging (make icons, goreleaser nfpms/app bundle)
            imagemagick
            libicns
            zip

            # Utilities
            git
            git-absorb
          ];
          shellHook = ''
            # A go.mod ahead of the pinned Go must fail loudly, not download a
            # toolchain from go.dev outside the store.
            export GOTOOLCHAIN=local
          '';
        };
      }
    );
}
