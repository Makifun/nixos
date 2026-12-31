{
  config,
  pkgs,
  lib,
  modulesPath,
  ...
}:
{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    ./disko-config.nix
    ../../common
    ./apps/hermes-agent.nix
  ];
  networking = {
    hostName = "slopma";
    useDHCP = true;
    hostId = "62f4a9d1";
  };
  services.qemuGuest.enable = true;
  system.stateVersion = "27.05";
}
