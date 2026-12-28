{ baseFacts, hosts, ... }:
let
  drpsHost = "drps.${baseFacts.domainName}";
in
{
  # No forwardAuth here: the sugma Gateway routes drps.makifun.se to the
  # Authentik k8s proxy outpost (local.sugma_apps in authentik/apps.tf).
  services.traefik.dynamicConfigOptions.http = {
    routers.drps = {
      rule = "Host(`${drpsHost}`)";
      entryPoints = [ "websecure" ];
      service = "drps-svc";
      tls = {
        certResolver = "letsencrypt";
        domains = [ { main = "*.${baseFacts.domainName}"; } ];
      };
    };
    services."drps-svc".loadBalancer = {
      servers = [ { url = "https://${hosts.sugmaGW}"; } ];
      serversTransport = "drps-sugma-transport";
    };
    serversTransports."drps-sugma-transport" = {
      serverName = drpsHost;
      insecureSkipVerify = true;
    };
  };

  ligma.dnsRecords."drps.${baseFacts.domainName}".value = hosts.ligma;
}
