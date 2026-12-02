# NetBird client (NetBird Cloud), running alongside Tailscale
{ config, lib, ... }:

{
  # One-time setup key from app.netbird.io, per host in its secrets.yaml.
  # Only needed for first enrollment; peers log in with their own key after
  # netbird-login only runs at boot/unit change; re-run it when the key rotates
  sops.secrets.netbird_setup_key.restartUnits = [ "netbird-login.service" ];

  services.netbird.enable = true;

  services.netbird.clients.default = {
    # 51820 is taken on nauvoo by the wstunnel UDP listener for wg0
    port = 51830;
    # Tailscale's ts-input chain drops any 100.64.0.0/10 source not arriving
    # on tailscale0. NetBird's own address is in that range, so local queries
    # to its default resolver (<netbird-ip>:53, via lo) were silently dropped
    # and every lookup on the host failed. Serving on loopback sidesteps it.
    dns-resolver.address = "127.0.0.153";
    login = {
      enable = true;
      setupKeyFile = config.sops.secrets.netbird_setup_key.path;
    };
  };

  # Same reason as wg0: asymmetric routes over wt0 trip strict rp_filter
  networking.firewall.checkReversePath = lib.mkDefault "loose";
}
