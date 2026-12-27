# Nauvoo - Main workstation configuration
{ config, pkgs, lib, ... }:

{
  imports = [
    ./hardware.nix
    ./disko.nix
    ../../modules/services/docker.nix
    ../../modules/services/flaresolver.nix
    ../../modules/services/encrypted-dns.nix
  ];

  # Hostname
  networking.hostName = "razorback";

  environment.systemPackages = with pkgs; [
    handbrake
    jellyfin-desktop
    mpv
    android-studio
    # adb/fastboot. programs.adb was removed upstream — systemd 258 grants
    # uaccess on Android devices automatically, so the package is all we need.
    android-tools
  ];

  # Latest kernel for Arrow Lake + HDR Wayland
  boot.kernelPackages = pkgs.linuxPackages_latest;

  # User configuration
  users.users.jagadam97 = {
    isNormalUser = true;
    description = "jagadam97";
    extraGroups = [ "networkmanager" "wheel" "docker" "libvirtd" ];
    linger = true;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILSq6auAIbiGxtbPFZCDikNILv61rjuzX+bAsZxbpUuo openpgp:0x4F1F8757 dineshjagadam@gmail.com"
    ];
  };

  # Boot configuration
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelModules = [ "kvm-amd" "kvm-intel" ];

  # Enable binfmt emulation for aarch64-linux builds
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  # Thunderbolt KVM/dock fix: the kernel resets the TB host controller at boot
  # (thunderbolt.host_reset defaults to Y on 7.x), which wedges the dock's USB
  # xHCI controller — keyboard/mouse stay dead until the cable is replugged.
  # Disabling the reset lets the USB devices enumerate normally at boot.
  boot.kernelParams = [ "thunderbolt.host_reset=0" ];
  boot.extraModprobeConfig = "options thunderbolt host_reset=0";

  # Never sleep/suspend/hibernate — this box runs long jobs (scrapes, builds)
  # and acts as a server. Masking the targets makes any suspend attempt fail,
  # and IdleAction=ignore stops logind from auto-suspending on inactivity.
  systemd.targets.sleep.enable = false;
  systemd.targets.suspend.enable = false;
  systemd.targets.hibernate.enable = false;
  systemd.targets.hybrid-sleep.enable = false;
  services.logind.settings.Login = {
    IdleAction = "ignore";
    HandleSuspendKey = "ignore";
    HandleHibernateKey = "ignore";
    HandleLidSwitch = "ignore";
  };

  # Networking
  networking.networkmanager.enable = true;
  networking.firewall.enable = false;
  networking.firewall.checkReversePath = lib.mkDefault "loose";

  systemd.services.NetworkManager-wait-online.enable = true;
  systemd.network.wait-online.enable = true;

  # Timezone
  time.timeZone = "Asia/Kolkata";

  # System state version
  system.stateVersion = "26.11";

  # Encrypted DNS via dnscrypt-proxy → AGH on beast.jagadam97.uk.
  # ISP interferes with TCP/853 here; dnscrypt-proxy will fail-over to DoH on 443.
  # AGH labels queries with ClientID "razorback" via the DoH path / DoT SNI.
  services.encryptedDns = {
    enable = true;
    dohStamp = "sdns://AgcAAAAAAAAADzE2MS4xMTguMTYyLjE1OAAWcmF6b3JiYWNrLmphZ2FkYW05Ny51axQvZG5zLXF1ZXJ5L3Jhem9yYmFjaw";
    dotStamp = "sdns://AwcAAAAAAAAADzE2MS4xMTguMTYyLjE1OAAWcmF6b3JiYWNrLmphZ2FkYW05Ny51aw";
    rawDotFallback = "161.118.162.158#razorback.jagadam97.uk";
  };

  # Kernel networking tweaks
  boot.kernel.sysctl = {
    "net.ipv4.conf.all.rp_filter" = 2;
    "net.ipv4.conf.default.rp_filter" = 0;
    "net.ipv4.ip_forward" = 1;
    # ISP advertises an IPv6 default route but never hands out a global
    # prefix, so every AAAA connection wastes ~5s on a SYN timeout before
    # falling back to v4. Disable v6 until the upstream is fixed.
    "net.ipv6.conf.all.disable_ipv6" = 1;
    "net.ipv6.conf.default.disable_ipv6" = 1;
  };

  # SOPS configuration for this host
  sops.defaultSopsFile = ./secrets.yaml;
  sops.defaultSopsFormat = "yaml";
  sops.age.keyFile = "/var/lib/sops-nix/keys.txt";

  sops.secrets.juspay_api_key = {
    # sops-nix needs to know this secret exists in your .yaml file
    # Default owner is root, change if needed
    owner = "jagadam97";
  };
}
