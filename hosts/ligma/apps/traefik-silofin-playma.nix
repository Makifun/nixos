{ baseFacts, hosts, ... }:
let
  silofinPort = 8096;
in
{
  services.traefik.dynamicConfigOptions.http = {
    routers.silofin = {
      rule = "Host(`silofin.${baseFacts.domainName}`)";
      entryPoints = [ "websecure" ];
      service = "silofin-svc";
      tls = {
        certResolver = "letsencrypt";
        domains = [ { main = "*.${baseFacts.domainName}"; } ];
      };
    };
    services."silofin-svc".loadBalancer.servers = [
      { url = "http://${hosts.playma}:${toString silofinPort}"; }
    ];
  };

  ligma.dnsRecords."silofin.${baseFacts.domainName}".value = hosts.ligma;
}
