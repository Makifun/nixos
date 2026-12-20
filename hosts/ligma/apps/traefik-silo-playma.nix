{ baseFacts, hosts, ... }:
let
  siloPort = 8095;
in
{
  # No forwardAuth: Silo does its own OIDC login.
  services.traefik.dynamicConfigOptions.http = {
    routers.silo = {
      rule = "Host(`silo.${baseFacts.domainName}`)";
      entryPoints = [ "websecure" ];
      service = "silo-svc";
      tls = {
        certResolver = "letsencrypt";
        domains = [ { main = "*.${baseFacts.domainName}"; } ];
      };
    };
    services."silo-svc".loadBalancer.servers = [
      { url = "http://${hosts.playma}:${toString siloPort}"; }
    ];
  };

  ligma.dnsRecords."silo.${baseFacts.domainName}".value = hosts.ligma;
}
