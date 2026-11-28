# callPackage-style, so `.override { buildGoModule = …; }` swaps the Go.
{ lib, buildGoModule }:
buildGoModule (finalAttrs: {
  pname = "wc3ts";
  version = "0-unstable-2026-12-01";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./go.mod
      ./go.sum
      (lib.fileset.fileFilter (f: f.hasExt "go") ./.)
    ];
  };
  vendorHash = "sha256-03mqrI4Ik6YPL/2Fcjt3/REIfdcdmWbk1BSvRYBE2o4=";
  ldflags = [ "-X github.com/kradalby/wc3ts/version.version=${finalAttrs.version}" ];
  meta.mainProgram = "wc3ts";
})
