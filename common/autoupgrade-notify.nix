{
  baseFacts,
  config,
  pkgs,
  ...
}:
{
  sops.secrets.nixos-upgrade-gotify-token = {
    format = "yaml";
    sopsFile = ../common/secrets.yaml;
  };

  systemd.services."nixos-upgrade".unitConfig = {
    OnSuccess = [ "nixos-upgrade-notify@success.service" ];
    OnFailure = [ "nixos-upgrade-notify@failure.service" ];
  };

  systemd.services."nixos-upgrade-notify@" = {
    description = "Gotify notification for nixos-upgrade (%i)";
    serviceConfig = {
      Type = "oneshot";
      TimeoutStartSec = "5min";
      LoadCredential = "token:${config.sops.secrets.nixos-upgrade-gotify-token.path}";
      Environment = "STATUS=%i";
    };
    path = [
      pkgs.curl
      pkgs.coreutils
      pkgs.gnused
      pkgs.systemd
    ];
    script = ''
            set -u
            token="$(cat "$CREDENTIALS_DIRECTORY/token")"
            generation="$(readlink /nix/var/nix/profiles/system 2>/dev/null | sed -n 's/^.*system-\([0-9]\+\)-link$/\1/p')"
            nixos_version="$(/run/current-system/sw/bin/nixos-version 2>/dev/null || echo unknown)"
            if [ "$STATUS" = "success" ]; then
              title="${config.networking.hostName} OK 🎉"
              prio=3
              msg="Generation: $generation
      NixOS: $nixos_version"
            else
              title="${config.networking.hostName} FAILED 😭"
              prio=8
              journal="$(journalctl -u nixos-upgrade.service -n 40 --no-pager 2>&1 | tail -c 3500)"
              msg="Generation: $generation
      NixOS: $nixos_version

      $journal"
            fi
            # Gotify may still be restarting after the switch (502 via Traefik).
            attempt=1
            while [ "$attempt" -le 12 ]; do
              if curl -fsS -X POST "https://gotify.${baseFacts.domainName}/message?token=$token" \
                -F "title=$title" \
                -F "message=$msg" \
                -F "priority=$prio"; then
                exit 0
              fi
              attempt=$((attempt + 1))
              [ "$attempt" -le 12 ] && sleep 10
            done
            exit 1
    '';
  };
}
