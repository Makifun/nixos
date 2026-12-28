{ baseFacts, hosts, ... }:
let
  drppHost = "drpp.${baseFacts.domainName}";
in
{
  # No forwardAuth here: the sugma Gateway routes drpp.makifun.se to the
  # Authentik k8s proxy outpost (local.sugma_apps in authentik/apps.tf).
  services.traefik.dynamicConfigOptions.http = {
    routers.drpp = {
      rule = "Host(`${drppHost}`)";
      entryPoints = [ "websecure" ];
      service = "drpp-svc";
      tls = {
        certResolver = "letsencrypt";
        domains = [ { main = "*.${baseFacts.domainName}"; } ];
      };
    };
    services."drpp-svc".loadBalancer = {
      servers = [ { url = "https://${hosts.sugmaGW}"; } ];
      serversTransport = "drpp-sugma-transport";
    };
    serversTransports."drpp-sugma-transport" = {
      serverName = drppHost;
      insecureSkipVerify = true;
    };
  };

  ligma.dnsRecords."drpp.${baseFacts.domainName}".value = hosts.ligma;
}
