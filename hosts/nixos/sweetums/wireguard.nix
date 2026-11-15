{ config, pkgs, ... }:
let
  firewallaKey = "lrYC0rCHEycx9Lurc7kH8tkHmCdufdCd9oKN6WewT00=";
in
{
  age.secrets = {
    firewalla-wg-key.file = ../../../secrets/sweetums-firewalla-wg.age;
    # One line: <hostname>:51820. Kept out of the public repo because the
    # dynamic DNS name resolves to the home IP.
    firewalla-endpoint.file = ../../../secrets/sweetums-firewalla-endpoint.age;
  };

  # Client of the Firewalla Gold's WireGuard server at home
  networking.wireguard.interfaces.wg0 = {
    ips = [ "10.189.239.164/32" ];
    mtu = 1412;
    privateKeyFile = config.age.secrets.firewalla-wg-key.path;
    peers = [
      {
        name = "firewalla";
        publicKey = firewallaKey;
        # Never 0.0.0.0/0: each entry becomes a route, and a default route
        # through the tunnel cuts off public SSH
        allowedIPs = [
          "10.189.239.0/24" # Firewalla VPN
          "10.10.10.0/24" # home LAN
        ];
        # No endpoint or keepalive here: both are set below, from the secret
      }
    ];
  };

  # Sets the endpoint from the secret and resolves the hostname again every
  # 5 minutes, like dynamicEndpointRefreshSeconds. Keepalive is set in the same
  # call so turning it on sends the first packet once the endpoint is known.
  # Bound to the peer unit, whose stop script removes the peer: whenever that
  # unit restarts, this one restarts after it and sets the endpoint again.
  systemd.services.wireguard-wg0-endpoint = {
    description = "WireGuard wg0: Firewalla endpoint from agenix";
    requires = [ "wireguard-wg0-peer-firewalla.service" ];
    partOf = [ "wireguard-wg0-peer-firewalla.service" ];
    wants = [ "network-online.target" ];
    after = [
      "wireguard-wg0-peer-firewalla.service"
      "network-online.target"
    ];
    wantedBy = [ "wireguard-wg0-peer-firewalla.service" ];
    path = [ pkgs.wireguard-tools ];
    environment.WG_ENDPOINT_RESOLUTION_RETRIES = "infinity";
    serviceConfig = {
      Restart = "always";
      RestartSec = 60;
    };
    unitConfig.StartLimitIntervalSec = 0;
    # The secret is read on every pass, so a changed endpoint is picked up
    # without a restart
    script = ''
      while true; do
        endpoint=$(cat ${config.age.secrets.firewalla-endpoint.path})
        wg set wg0 peer ${firewallaKey} endpoint "$endpoint" persistent-keepalive 25
        sleep 300
      done
    '';
  };
}
