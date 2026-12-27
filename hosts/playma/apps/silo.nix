{
  baseFacts,
  config,
  hosts,
  lib,
  pkgs,
  ...
}:
let
  hostname = config.networking.hostName;
  siloBase = "/${hostname}/${hostname}/silo";
  siloUrl = "https://silo.${baseFacts.domainName}";
  # renovate: datasource=docker depName=ghcr.io/silo-server/silo-server
  siloTag = "build-3569";

  # OIDC plugin config, read at startup. The Authentik provider is in
  # the authentik repo (silo.tf).
  deploymentConfig = pkgs.writeText "silo-deployment.yaml" ''
    apiVersion: 1
    plugins:
      silo.auth.oidc:
        version: 0.3.1
        config:
          display_name:
            value: Authentik
          connection:
            issuer_url: https://auth.${baseFacts.domainName}/application/o/silo/
            client_id: silo
            client_secret: { fromEnv: SILO_OIDC_CLIENT_SECRET }
            scopes: openid profile email groups
          access:
            admin_groups: silo-admins
        auth_binding:
          capability_id: oidc
          enabled: true
          auto_provision: true
          callback: stable
  '';
in
{
  sops.secrets.silo-secret-key = {
    sopsFile = ../secrets.yaml;
    mode = "0400";
    restartUnits = [ "podman-silo.service" ];
  };

  sops.secrets.silo-oidc-client-secret = {
    sopsFile = ../secrets.yaml;
    mode = "0400";
    restartUnits = [ "podman-silo.service" ];
  };

  systemd.tmpfiles.rules = [
    "d '${siloBase}/config'             0750 1000 1000 - -"
    "d '${siloBase}/download-artifacts' 0750 1000 1000 - -"
    "d '/transcode/silo'                0775 1000 1000 - -"
  ];

  # Start after rclone mounts /cloud so media is available on startup.
  systemd.services.podman-silo = {
    after = [ "rclone-cloud.service" ];
    bindsTo = [ "rclone-cloud.service" ];
    serviceConfig.TimeoutStopSec = lib.mkForce "150s";
  };

  virtualisation.oci-containers.containers.silo = {
    image = "ghcr.io/silo-server/silo-server:${siloTag}";
    extraOptions = [
      "--network=host"
      "--device=/dev/dri:/dev/dri"
      "--stop-timeout=120"
      "--no-healthcheck"
    ];
    environment = {
      TZ = config.time.timeZone;
      PUID = "1000";
      PGID = "1000";
      PORT = "8095";
      ENABLE_REDIS = "true";
      ENABLE_MEILISEARCH = "false";
      ENABLE_NODE_ACCESS = "false";
      FILE__SECRET_KEY = "/run/secrets/master-key";
      FILE__SILO_OIDC_CLIENT_SECRET = "/run/secrets/oidc-client-secret";
      SILO_CONFIG_FILE = "/etc/silo-deployment.yaml";
      SILO_PUBLIC_URL = siloUrl;
      SILO_TRUSTED_PROXIES = "${hosts.opnsense}/32,${hosts.ligma}/32,127.0.0.1/32";
      SILO_SIGNUP_ENABLED = "false";
      SILO_JELLYFIN_ENABLED = "true";
      SILO_JELLYFIN_PUBLIC_URL = "https://silofin.${baseFacts.domainName}";
      SILO_JELLYFIN_SERVER_NAME = "Silofin";
      SILO_AUDIOBOOKSHELF_ENABLED = "false";
      SILO_LAN_DISCOVERY = "true";
      SILO_NET_TCP_CONGESTION = "off";
      SILO_NET_TCP_SEND_BUFFER = "off";
      SILO_HW_ACCEL = "qsv";
      SILO_HW_DEVICE = "/dev/dri/renderD128";
      SILO_TRANSCODE_ENABLED = "true";
      SILO_TRANSCODE_DIR = "/tmp/silo-transcode";
      SILO_DOWNLOAD_ARTIFACT_DIR = "/tmp/silo-download-artifacts";
    };
    volumes = [
      "${siloBase}/config:/config"
      "${siloBase}/download-artifacts:/tmp/silo-download-artifacts"
      "/transcode/silo:/tmp/silo-transcode"
      "/cloud:/cloud:ro"
      "${config.sops.secrets.silo-secret-key.path}:/run/secrets/master-key:ro"
      "${config.sops.secrets.silo-oidc-client-secret.path}:/run/secrets/oidc-client-secret:ro"
      "${deploymentConfig}:/etc/silo-deployment.yaml:ro"
    ];
  };

  # Web/API only via ligma's Traefik.
  networking.firewall.extraInputRules = ''
    tcp dport 8095 ip saddr ${hosts.ligma}/32 accept comment "Silo from ligma"
    tcp dport 8096 ip saddr ${hosts.ligma}/32 accept comment "Silofin from ligma"
  '';
}
