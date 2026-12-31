{ ... }:
{
  backrest.extraPaths = [ "/slopma/hermes" ];

  virtualisation.oci-containers.containers.backrest.volumes = [
    "/slopma/hermes:/slopma/hermes:ro"
  ];
}
