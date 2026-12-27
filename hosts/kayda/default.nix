# Kayda - Laptop homelab server (Intel i5-8300H + GTX 1050 Ti Mobile)
{ config, pkgs, lib, ... }:

{
  imports = [
    ./hardware.nix
    ./disko.nix
    ../../modules/services/encrypted-dns.nix
  ];

  # Hostname
  networking.hostName = "kayda";

  # User configuration
  users.users.jagadam97 = {
    isNormalUser = true;
    description = "jagadam97";
    hashedPassword = "$6$BdzCOxfkibSHCtcR$OQ3XWbqj3QXkvwdYuUWo/yWOypBNGJOX0eBcElD7MDxoTNpqf01mYM8bf5K6HfzorhL5.RYnVZ6lD1atMlda01";
    extraGroups = [ "networkmanager" "wheel" "video" "render" ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII0PaRuEIaOKCyD0C/MNT00ZSjCFC+K2LpNzMIDOacd2 dinesh.reddy@macbook"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILSq6auAIbiGxtbPFZCDikNILv61rjuzX+bAsZxbpUuo openpgp:0x4F1F8757 dineshjagadam@gmail.com"
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQDXs8gealQWXMlEN++Ew7V4EqUFf7Cd+Pnr06ZqtYtdO+SYmA4fdmc9qz5/GI2JJnzs0+sHak4ZCtUihYWN3raeFy/zubKDcycZI44Lcy5SjJhfprg/c/XAags3GuZEnzhlXuqS6Uzeljgps+6gx7eiSHM/tFFV2T3kOoisq0z7kDqsi6Aq1tblMoHyvvUBPjO1huRiqcECrNFA4SnqJMVtspvIpLN74O568NDkc40ZQtcDbdbjZgfRpXx+xVWwO4gGwbrqrAZ8llItrQsGtmC6WoH8c+CUMguJqn7T4cb9nzvbFDDQLKga3DKWqZjnjwAz9lkENfPMWiZeW7kw/Yte99TCDxEm3YGfa6v/QH9JggCscSRg1Zf1UZ3VlEVXev7QvOD16DfDKeCa0z6bfvle6VUi64jVZVYAILdpGFFzrJ18L/ttZdWZYwKIXp18lcWjyGWJDsY6OcdR3XGtI5k4ey8UVa384V5pl36bP1KpD0VN6oAvHWszluHdVpZR4Gk= dines@Optimus"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIg3tJuOvpBMqDvBjBrq5KxkE5ZiK/Dlr28uSSm1mx7U"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHMJ9s1gDUT9aJaLTGDH4gdXAXjbfoBHJYLd9aSxI9qQ jagadam97@razorback"
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQC8XOyYQY63ubyeTPeVQj46FoejjSVkZ+P1L5a89jpAxCQ0/oO9HgaX/uaGU+F+R8+GL07M9BTc2jxMH/8Cxpu+q3mefVpYzVLRLskNLfqG1j5YWSvgwm8VnYWrP9u+AWwfmnHiIH2cRWmBepIdTjKRjVo634yiuvNY6Zm7tTJWY06FDy3OUz7K9DC/AoHuBLNV9cpUAN2nQHNnl3c3DhRXbtrujBtsN4Sxfa+96zcwK+1OSolGCW7xkS+LDk1l3dExtInCTg5XsVx7x25BHbqiiSaih/wcS1DTH4qZ1vpyXxOyPDQwhs9m9co9NG7VJfyX+EfIclS5Ybe7/WIgDmCBzfrionmdBTdFZcRrWSm3dohrVCdWBHaKQF9WhXgxCGXsVSncdUJeh6z43jmzxSFwIjQuKvM1PuaIHk9KfvQAmIV6nfdlK1PK0cTIUU7vid/8tUPrC5cmtON7M7o99y8Mhscwxja0KklYOMLejJBrmBdyBNFPGnVFBOQBxAjRDVM= root@coder"
    ];
    linger = true;
  };

  # Boot configuration
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # aarch64-linux via QEMU binfmt, so this host can build pella's closure and
  # push it over. pella is a 4GB Pi on a microSD with no GitHub credentials, so
  # it neither should nor can build for itself - deploys are driven from here.
  # Emulated builds are slow, but pella's closure is almost entirely cached;
  # only the scraper and the activation scripts are actually built.
  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  # Networking - static IP via NetworkManager
  # Interface: enp3s0 (confirmed via ip a on Ubuntu)
  networking.networkmanager.enable = true;
  networking.interfaces.enp3s0.ipv4.addresses = [{
    address = "192.168.4.200";
    prefixLength = 24;
  }];
  networking.defaultGateway = "192.168.4.1";
  # Encrypted DNS via dnscrypt-proxy → AGH on beast.jagadam97.uk.
  # AGH labels queries with ClientID "kayda" via the DoH path / DoT SNI.
  services.encryptedDns = {
    enable = true;
    dohStamp = "sdns://AgcAAAAAAAAADzE2MS4xMTguMTYyLjE1OAASa2F5ZGEuamFnYWRhbTk3LnVrEC9kbnMtcXVlcnkva2F5ZGE";
    dotStamp = "sdns://AwcAAAAAAAAADzE2MS4xMTguMTYyLjE1OAASa2F5ZGEuamFnYWRhbTk3LnVr";
    rawDotFallback = "161.118.162.158#kayda.jagadam97.uk";
    # Home DNS for the LAN: the ASUS router's DHCP hands out 192.168.4.200.
    lanListenAddresses = [ "192.168.4.200:53" ];
  };

  # Firewall
  networking.firewall.enable = false;

  # Timezone
  time.timeZone = "Asia/Kolkata";

  # Leave nix.settings.extra-platforms at its default so i686-linux is included
  # (needed for 32-bit NVIDIA libs via hardware.graphics.enable32Bit).
  # nix.settings.extra-platforms = lib.mkForce [];

  # System state version
  system.stateVersion = "26.11";

  # SOPS configuration for this host
  sops.defaultSopsFile = ./secrets.yaml;
  sops.defaultSopsFormat = "yaml";
  sops.age.keyFile = "/var/lib/sops-nix/keys.txt";
}
