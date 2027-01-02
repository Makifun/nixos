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
  # The upstream Nix package defaults version to "0.0.0" when the caller
  # passes none, so the install stamp reports 0.0.0 and version-gated features
  # (e.g. Android notifications need >= 0.23.6) refuse to work.
  # Bump with flake.lock updates: c50cac7 = v1.1.3 + 57 commits (2027-01-02).
  version = "1.1.3";
  distance = 57;
}
