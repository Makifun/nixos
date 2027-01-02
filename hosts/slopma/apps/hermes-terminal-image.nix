{
  pkgs,
  domainName,
  userName,
}:
let
  root = pkgs.buildEnv {
    name = "hermes-terminal-root";
    paths = with pkgs; [
      age
      bashInteractive
      bat
      bzip2
      cacert
      coreutils
      curl
      deadnix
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
      nix
      nix-du
      nix-output-monitor
      nix-prefetch-git
      nix-tree
      nix-update
      nixfmt
      nodejs
      openssh
      procps
      python3
      ripgrep
      sops
      ssh-to-age
      statix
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
  extraCommands = ''
        mkdir -p tmp workspace root usr
        chmod 1777 tmp
        ln -s /bin usr/bin

        # Single-user Nix state and config; the container runs as root.
        mkdir -p etc/nix nix/var/nix/db nix/var/nix/gcroots nix/var/nix/profiles
        printf '%s\n' \
          'experimental-features = nix-command flakes' \
          'build-users-group =' \
          'sandbox = false' \
          'filter-syscalls = false' \
          > etc/nix/nix.conf

        # fakeNss points root at /var/empty; give it the writable /root.
        rm -f etc/passwd
        printf '%s\n' \
          'root:x:0:0:root:/root:/bin/bash' \
          'nobody:x:65534:65534:nobody:/var/empty:/bin/sh' \
          > etc/passwd

        # Forgejo HTTPS auth using the FORGEJO_TOKEN forwarded by the terminal settings.
        cat > bin/git-credential-forgejo <<'EOF'
    #!/bin/sh
    [ "$1" = get ] || exit 0
    [ -n "$FORGEJO_TOKEN" ] || exit 0
    printf 'username=%s\npassword=%s\n' '${userName}' "$FORGEJO_TOKEN"
    EOF
        chmod +x bin/git-credential-forgejo

        # HTTPS git auth for GitHub (gh credential helper) and Forgejo (token helper).
        printf '%s\n' \
          '[credential "https://github.com"]' \
          '  helper = !/bin/gh auth git-credential' \
          "[credential \"https://git.${domainName}\"]" \
          '  helper = /bin/git-credential-forgejo' \
          > etc/gitconfig
  '';
  config = {
    Cmd = [ "/bin/bash" ];
    WorkingDir = "/workspace";
    Env = [
      "PATH=/bin:/usr/bin"
      "SSL_CERT_FILE=/etc/ssl/certs/ca-bundle.crt"
      "GIT_SSL_CAINFO=/etc/ssl/certs/ca-bundle.crt"
    ];
  };
  # Hash the whole image definition, not just `root`, so extraCommands/config
  # edits also trigger `hermes-terminal-image.service` to reload the image.
  version = builtins.substring 0 16 (
    builtins.hashString "sha256" (
      builtins.toJSON [
        (toString root)
        extraCommands
        config
      ]
    )
  );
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
    inherit extraCommands;
    config = config // {
      Labels."org.makifun.hermes.terminal.version" = version;
    };
  };
}
