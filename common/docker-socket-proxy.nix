{
  config,
  hosts,
  ...
}:
let
  hostname = config.networking.hostName;
  # renovate: datasource=docker depName=ghcr.io/linuxserver/socket-proxy
  socketProxyTag = "3.4.10-r0-ls110";
in
{
  virtualisation.oci-containers.containers.docker-socket-proxy = {
    image = "ghcr.io/linuxserver/socket-proxy:${socketProxyTag}";
    environment = {
      CONTAINERS = "1";
      INFO = "1";
      VERSION = "1";
      STATS = "1";
    };
    volumes = [
      "/run/podman/podman.sock:/var/run/docker.sock:ro"
    ];
    ports = [ "${hosts.${hostname}}:2375:2375" ];
  };

  networking.firewall.extraInputRules = ''
    tcp dport 2375 ip saddr ${hosts.ligma} accept comment "docker-socket-proxy for homepage on ligma"
  '';
}
