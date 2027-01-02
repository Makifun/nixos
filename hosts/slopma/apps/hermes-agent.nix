{
  baseFacts,
  config,
  hermesPackage,
  hosts,
  lib,
  pkgs,
  ...
}:
let
  terminal = import ./hermes-terminal-image.nix {
    inherit pkgs;
    inherit (baseFacts) domainName userName;
  };
in
{
  imports = [ ./hermes-terminal.nix ];

  sops.secrets.hermes-env = {
    format = "yaml";
    sopsFile = ../secrets.yaml;
    owner = "hermes";
    group = "hermes";
    mode = "0400";
    restartUnits = [ "hermes-agent.service" ];
  };

  systemd.tmpfiles.rules = [
    "d '/slopma/slopma/hermes' 2770 hermes hermes - -"
    "d '/slopma/slopma/hermes/output' 2770 hermes hermes - -"
  ];

  networking.firewall.extraInputRules = ''
    tcp dport 9119 ip saddr ${hosts.ligma}/32 accept comment "Hermes webapp from ligma"
  '';

  services.hermes-agent = {
    enable = true;
    package = hermesPackage;
    addToSystemPackages = true;
    stateDir = "/slopma/slopma/hermes";
    workingDirectory = "/slopma/slopma/hermes/workspace";
    environmentFiles = [ config.sops.secrets.hermes-env.path ];
    extraPackages = [
      pkgs.agent-browser
      pkgs.chromium
      pkgs.jq
    ];

    settings = {
      model = {
        provider = "opencode-go";
        default = "deepseek-v4.1-flash";
      };
      timezone = baseFacts.timeZone;
      toolsets = [
        "browser"
        "clarify"
        "code_execution"
        "cronjob"
        "delegation"
        "file"
        "kanban"
        "memory"
        "session_search"
        "skills"
        "terminal"
        "todo"
        "web"
      ];

      terminal = {
        backend = "docker";
        cwd = "/workspace";
        timeout = 180;
        docker_image = terminal.imageRef;
        docker_shared_container_key = "slopma-${terminal.version}";
        docker_run_as_host_user = false;
        container_cpu = 2;
        container_memory = 2048;
        container_disk = 20480;
        container_persistent = true;
        docker_persist_across_processes = true;
        docker_orphan_reaper = true;
        docker_volumes = [
          "/slopma/slopma/hermes/output:/output"
          "/slopma/slopma/hermes/workspace:/workspace"
        ];
        docker_forward_env = [
          "GH_TOKEN"
          "FORGEJO_TOKEN"
        ];
        docker_extra_args = [
          "--userns=host"
          "--network=pasta:-4,-a,10.0.2.100,-n,24,-g,10.0.2.2,--map-host-loopback,none,--map-guest-addr,none,--dns-host,${hosts.technitium}"
          "--dns=${hosts.technitium}"
          "--dns-search=."
          "--cpus=2"
          "--memory=2048m"
          "--pids-limit=2048"
        ];
      };

      code_execution = {
        mode = "strict";
        timeout = 300;
        max_tool_calls = 50;
      };

      browser = {
        engine = "auto";
        executable_path = "${pkgs.chromium}/bin/chromium";
        chromium_sandbox = "auto";
        headed = false;
        inactivity_timeout = 120;
        command_timeout = 30;
        auto_local_for_private_urls = false;
      };

      approvals = {
        mode = "manual";
        timeout = 300;
        cron_mode = "deny";
        unattended_mode = "deny";
      };

      security = {
        redact_secrets = true;
        allow_private_urls = false;
        allow_lazy_installs = false;
      };

      compression = {
        enabled = true;
        threshold = 0.85;
      };

      checkpoints = {
        enabled = true;
        max_snapshots = 20;
      };

      cron.allow_agent_scheduling = true;

      webapp = {
        enabled = true;
        host = hosts.slopma;
        port = 9119;
        public_url = "https://hermes.${baseFacts.domainName}";
      };

      dashboard = {
        public_url = "";
        trusted_proxies = [ hosts.ligma ];
        hsts = true;
        oauth = {
          provider = "self-hosted";
          self_hosted = {
            issuer = "https://auth.${baseFacts.domainName}/application/o/hermes/";
            client_id = "hermes";
            scopes = "openid profile email offline_access";
          };
        };
      };
    };
  };
}
