{ pkgs }:
let
  root = pkgs.buildEnv {
    name = "hermes-terminal-root";
    paths = with pkgs; [
      bashInteractive
      bat
      bzip2
      cacert
      coreutils
      curl
      dnsutils
      dockerTools.fakeNss
      fd
      file
      findutils
      gawk
      getent
      gh
      git
      gnugrep
      gnused
      gnutar
      gzip
      iproute2
      jq
      less
      nodejs
      openssh
      procps
      python3
      ripgrep
      wget
      which
      xz
    ];
    pathsToLink = [
      "/bin"
      "/etc"
      "/share"
    ];
  };
  version = builtins.substring 0 16 (builtins.hashString "sha256" (builtins.toString root));
  imageName = "localhost/hermes-terminal";
  imageTag = "latest";
in
{
  inherit
    root
    version
    imageName
    imageTag
    ;
  imageRef = "${imageName}:${imageTag}";
  image = pkgs.dockerTools.buildLayeredImage {
    name = imageName;
    tag = imageTag;
    contents = [ root ];
    extraCommands = ''
      mkdir -p tmp workspace root usr
      chmod 1777 tmp
      ln -s /bin usr/bin
    '';
    config = {
      Cmd = [ "/bin/bash" ];
      WorkingDir = "/workspace";
      Labels."org.makifun.hermes.terminal.version" = version;
      Env = [
        "PATH=/bin:/usr/bin"
        "SSL_CERT_FILE=/etc/ssl/certs/ca-bundle.crt"
        "GIT_SSL_CAINFO=/etc/ssl/certs/ca-bundle.crt"
      ];
    };
  };
}
