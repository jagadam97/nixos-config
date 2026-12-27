# Nauvoo - Main workstation configuration
{ config, pkgs, lib, ... }:

{
  imports = [
    ./hardware.nix
    ./disko.nix
  ];

  # Hostname
  networking.hostName = "nauvoo";

  # User configuration
  users.users.dj = {
    isNormalUser = true;
    description = "dj";
    extraGroups = [ "networkmanager" "wheel" "docker" "libvirtd" ];
    linger = true;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII0PaRuEIaOKCyD0C/MNT00ZSjCFC+K2LpNzMIDOacd2 dinesh.reddy@macbook"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILSq6auAIbiGxtbPFZCDikNILv61rjuzX+bAsZxbpUuo openpgp:0x4F1F8757 dineshjagadam@gmail.com"
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQDXs8gealQWXMlEN++Ew7V4EqUFf7Cd+Pnr06ZqtYtdO+SYmA4fdmc9qz5/GI2JJnzs0+sHak4ZCtUihYWN3raeFy/zubKDcycZI44Lcy5SjJhfprg/c/XAags3GuZEnzhlXuqS6Uzeljgps+6gx7eiSHM/tFFV2T3kOoisq0z7kDqsi6Aq1tblMoHyvvUBPjO1huRiqcECrNFA4SnqJMVtspvIpLN74O568NDkc40ZQtcDbdbjZgfRpXx+xVWwO4gGwbrqrAZ8llItrQsGtmC6WoH8c+CUMguJqn7T4cb9nzvbFDDQLKga3DKWqZjnjwAz9lkENfPMWiZeW7kw/Yte99TCDxEm3YGfa6v/QH9JggCscSRg1Zf1UZ3VlEVXev7QvOD16DfDKeCa0z6bfvle6VUi64jVZVYAILdpGFFzrJ18L/ttZdWZYwKIXp18lcWjyGWJDsY6OcdR3XGtI5k4ey8UVa384V5pl36bP1KpD0VN6oAvHWszluHdVpZR4Gk= dines@Optimus"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIg3tJuOvpBMqDvBjBrq5KxkE5ZiK/Dlr28uSSm1mx7U"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHMJ9s1gDUT9aJaLTGDH4gdXAXjbfoBHJYLd9aSxI9qQ jagadam97@razorback"
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQC8XOyYQY63ubyeTPeVQj46FoejjSVkZ+P1L5a89jpAxCQ0/oO9HgaX/uaGU+F+R8+GL07M9BTc2jxMH/8Cxpu+q3mefVpYzVLRLskNLfqG1j5YWSvgwm8VnYWrP9u+AWwfmnHiIH2cRWmBepIdTjKRjVo634yiuvNY6Zm7tTJWY06FDy3OUz7K9DC/AoHuBLNV9cpUAN2nQHNnl3c3DhRXbtrujBtsN4Sxfa+96zcwK+1OSolGCW7xkS+LDk1l3dExtInCTg5XsVx7x25BHbqiiSaih/wcS1DTH4qZ1vpyXxOyPDQwhs9m9co9NG7VJfyX+EfIclS5Ybe7/WIgDmCBzfrionmdBTdFZcRrWSm3dohrVCdWBHaKQF9WhXgxCGXsVSncdUJeh6z43jmzxSFwIjQuKvM1PuaIHk9KfvQAmIV6nfdlK1PK0cTIUU7vid/8tUPrC5cmtON7M7o99y8Mhscwxja0KklYOMLejJBrmBdyBNFPGnVFBOQBxAjRDVM= root@coder"
    ];
  };

  # Boot configuration
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelModules = [ "kvm-amd" "kvm-intel" ];

  # Enable binfmt emulation for aarch64-linux builds
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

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

  # DNS
  networking.nameservers = [ "1.1.1.1" "8.8.8.8" ];
  services.resolved.enable = true;

  # Kernel networking tweaks
  boot.kernel.sysctl = {
    "net.ipv4.conf.all.rp_filter" = 2;
    "net.ipv4.conf.default.rp_filter" = 0;
    "net.ipv4.ip_forward" = 1;
  };

  # SOPS configuration for this host
  sops.defaultSopsFile = ./secrets.yaml;
  sops.defaultSopsFormat = "yaml";
  sops.age.keyFile = "/var/lib/sops-nix/keys.txt";

  sops.secrets.juspay_api_key = {
    # sops-nix needs to know this secret exists in your .yaml file
    # Default owner is root, change if needed
    owner = "dj"; 
  };

}
