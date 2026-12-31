{ baseFacts, hosts, ... }:
let
  hermesPort = 9119;
  hostRule = "Host(`hermes.${baseFacts.domainName}`)";
  tls = {
    certResolver = "letsencrypt";
    domains = [ { main = "*.${baseFacts.domainName}"; } ];
  };
in
{
  # No forwardAuth: Hermes does its own Authentik OIDC login.
  services.traefik.dynamicConfigOptions.http = {
    routers = {
      hermes-host-terminal-deny = {
        rule = "${hostRule} && (Path(`/api/host-terminal`) || PathRegexp(`^/api/relay/[^/]+/api/host-terminal/?$`))";
        priority = 1000;
        entryPoints = [ "websecure" ];
        service = "hermes-svc";
        middlewares = [ "hermes-deny-host-terminal" ];
        tls = tls;
      };
      hermes = {
        rule = hostRule;
        priority = 10;
        entryPoints = [ "websecure" ];
        service = "hermes-svc";
        tls = tls;
      };
    };
    middlewares.hermes-deny-host-terminal.ipAllowList.sourceRange = [ "127.0.0.1/32" ];
    services.hermes-svc.loadBalancer.servers = [
      { url = "http://${hosts.slopma}:${toString hermesPort}"; }
    ];
  };

  ligma.dnsRecords."hermes.${baseFacts.domainName}".value = hosts.ligma;
}
