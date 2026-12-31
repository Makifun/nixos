{ pkgs }:
let
  root = pkgs.buildEnv {
    name = "hermes-terminal-root";
    paths = with pkgs; [
      bashInteractive
      coreutils
      findutils
      gnugrep
      gnused
      gawk
      gnutar
      gzip
      bzip2
      xz
      which
      procps
      less
      file
      curl
      wget
      git
      openssh
      gh
      jq
      ripgrep
      fd
      bat
      python3
      nodejs
      cacert
      iproute2
      dnsutils
      dockerTools.fakeNss
      getent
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
