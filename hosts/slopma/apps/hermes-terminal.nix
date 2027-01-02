{
  baseFacts,
  config,
  lib,
  pkgs,
  ...
}:
let
  hermesUid = 999;
  cfg = config.services.hermes-agent;
  terminal = import ./hermes-terminal-image.nix {
    inherit pkgs;
    inherit (baseFacts) domainName userName;
  };
  userManager = "user@${toString hermesUid}.service";
  runtimeDir = "/run/user/${toString hermesUid}";
  tmpDir = "${cfg.stateDir}/tmp";
  podman = lib.getExe config.virtualisation.podman.package;
  podmanRemote = pkgs.writeShellScriptBin "hermes-podman" ''
    exec ${podman} --remote --url unix://${runtimeDir}/hermes-podman.sock "$@"
  '';
  pruneTimer = {
    Persistent = true;
    RandomizedDelaySec = "30min";
  };
in
{
  # Keep a stable UID for the rootless Podman user manager and socket.
  users.users.hermes = {
    uid = hermesUid;
    subUidRanges = [
      {
        startUid = 2000000;
        count = 65536;
      }
    ];
    subGidRanges = [
      {
        startGid = 2000000;
        count = 65536;
      }
    ];
  };

  environment.systemPackages = [ podmanRemote ];

  systemd.tmpfiles.rules = [
    "d '${tmpDir}' 0700 hermes hermes - -"
  ];

  services.hermes-agent.environment.HERMES_DOCKER_BINARY = lib.getExe podmanRemote;
  systemd.services.hermes-agent = {
    environment.HERMES_DOCKER_BINARY = lib.getExe podmanRemote;
    unitConfig.RequiresMountsFor = "/slopma/slopma";
  };

  systemd.user.sockets.hermes-podman = {
    description = "Hermes rootless Podman socket";
    unitConfig.ConditionUser = "hermes";
    socketConfig = {
      ListenStream = "%t/hermes-podman.sock";
      SocketMode = "0600";
      RemoveOnStop = true;
    };
  };

  systemd.user.services.hermes-podman = {
    description = "Hermes rootless Podman API";
    unitConfig.ConditionUser = "hermes";
    requires = [ "hermes-podman.socket" ];
    after = [ "hermes-podman.socket" ];
    environment = {
      HOME = cfg.stateDir;
      TMPDIR = tmpDir;
    };
    serviceConfig = {
      Type = "exec";
      ExecStart = "${podman} system service --time=0";
      KillMode = "process";
      Delegate = true;
    };
  };

  systemd.services.hermes-terminal-image = {
    description = "Start the Hermes Podman socket and load the terminal image";
    requires = [
      userManager
      "systemd-tmpfiles-setup.service"
    ];
    after = [
      userManager
      "systemd-tmpfiles-setup.service"
    ];
    before = [ "hermes-agent.service" ];
    requiredBy = [ "hermes-agent.service" ];
    unitConfig.RequiresMountsFor = "/slopma/slopma";
    environment = {
      HOME = cfg.stateDir;
      TMPDIR = tmpDir;
      XDG_RUNTIME_DIR = runtimeDir;
      DBUS_SESSION_BUS_ADDRESS = "unix:path=${runtimeDir}/bus";
    };
    serviceConfig = {
      User = "hermes";
      Group = "hermes";
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = "5min";
    };
    restartTriggers = [ terminal.image ];
    script = ''
      ${pkgs.systemd}/bin/systemctl --user start hermes-podman.socket
      test "$(${lib.getExe podmanRemote} info --format '{{.Host.Security.Rootless}}')" = true
      have=""
      if ${lib.getExe podmanRemote} image exists ${lib.escapeShellArg terminal.imageRef}; then
        have="$(${lib.getExe podmanRemote} image inspect ${lib.escapeShellArg terminal.imageRef} 2>/dev/null | ${pkgs.jq}/bin/jq -r '.[0] | (.Labels // .Config.Labels // {})["org.makifun.hermes.terminal.version"] // ""' || true)"
      fi
      if [ "$have" != ${lib.escapeShellArg terminal.version} ]; then
        ${lib.getExe podmanRemote} load --input ${terminal.image}
      fi
      ${lib.getExe podmanRemote} image exists ${lib.escapeShellArg terminal.imageRef}
    '';
  };

  systemd.services.hermes-terminal-image-prune = {
    description = "Prune old dangling images from the rootless Hermes Podman store";
    startAt = "weekly";
    requires = [ "hermes-terminal-image.service" ];
    after = [ "hermes-terminal-image.service" ];
    serviceConfig = {
      User = "hermes";
      Group = "hermes";
      Type = "oneshot";
      ExecStart = "${lib.getExe podmanRemote} image prune --force --filter=until=336h";
    };
  };
  systemd.timers.hermes-terminal-image-prune.timerConfig = pruneTimer;
}
