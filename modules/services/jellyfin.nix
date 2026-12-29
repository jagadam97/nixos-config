# Jellyfin media server
{ pkgs, ... }:

{
  services.jellyfin = {
    enable = true;
    openFirewall = true;
    dataDir = "/var/lib/jellyfin";
    configDir = "/var/lib/jellyfin/config";
    cacheDir = "/var/cache/jellyfin";
    logDir = "/var/log/jellyfin";
  };

  # Use jellyfin-ffmpeg for hardware transcoding support
  environment.systemPackages = [ pkgs.jellyfin-ffmpeg ];

  # Define the tmpfs RAM disk right here next to the service
  fileSystems."/var/cache/jellyfin/transcodes" = {
    device = "tmpfs";
    fsType = "tmpfs";
    options = [
      "rw"
      "nosuid"
      "nodev"
      "noexec"
      "relatime"
      "size=10G"
      "mode=0755"
      "uid=jellyfin"
      "gid=jellyfin"
    ];
  };

  systemd = {
    # Ensure Jellyfin doesn't start until the RAM disk filesystem is mounted
    services.jellyfin = {
      requires = [ "var-cache-jellyfin-transcodes.mount" ];
      after = [ "var-cache-jellyfin-transcodes.mount" ];
    };
    tmpfiles.rules = [
       "e /var/cache/jellyfin/transcodes 0755 jellyfin jellyfin 1h -"
    ];
    timers.systemd-tmpfiles-clean.timerConfig = {
      OnBootSec = "15m";
      OnUnitActiveSec = "15m";
    };
  };

  # Ensure jellyfin can access media directories
  users.users.jellyfin.extraGroups = [
      "users"
      "video"
      "render"
    ];
}
