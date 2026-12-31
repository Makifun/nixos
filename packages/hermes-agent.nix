{
  nixpkgs,
  hermes-agent,
  system,
}:
let
  pkgs = nixpkgs.legacyPackages.${system};
  inherit (pkgs) lib;

  # Hermes applies a patchelf backport unconditionally. nixpkgs 0.19.3 already
  # contains the fix, so skip the duplicate patch there.
  needsBackport =
    lib.versionAtLeast pkgs.patchelf.version "0.19" && lib.versionOlder pkgs.patchelf.version "0.19.3";
  pmPackages = lib.filterAttrs (_: lib.isDerivation) (
    pkgs.callPackage "${hermes-agent}/nix/pm-packages.nix" {
      patchelf =
        pkgs.patchelf
        // lib.optionalAttrs (!needsBackport) {
          overrideAttrs = _: pkgs.patchelf;
        };
    }
  );
  base = hermes-agent.packages.${system}.default;
in
base.override {
  inherit pmPackages;
}
