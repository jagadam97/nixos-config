# Per-user Nix settings for the standalone home-manager setup (no root).
#
# hosts/macbook/nix-custom.nix writes /etc/nix/nix.custom.conf and
# /etc/nix/machines, which needs root. Without admin rights the same remote
# builders go in ~/.config/nix/nix.conf instead. The daemon honours `builders`
# from here because dinesh.reddy is in trusted-users (set by the Determinate
# installer in /etc/nix/nix.custom.conf).
#
# The offload SSH is still opened by the root nix-daemon: it reads the key file
# directly, so the key must have NO passphrase.
{ ... }:

{
  xdg.configFile."nix/machines".text = ''
    ssh-ng://dj@alienx.owl-coho.ts.net?remote-program=/nix/var/nix/profiles/default/bin/nix-daemon x86_64-linux,aarch64-linux /Users/dinesh.reddy/.ssh/id_ed25519 32 3 nixos-test,benchmark,big-parallel,uid-range,kvm - c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUROcXlwazVwczFBM1h4cVAvWFpuQmJ2Z1hldmpzQzVCaEFLL05Mb0V6OEMgcm9vdEBtYW10aGEtMk4zNzJMMUtIUTJGCg==
    ssh-ng://dj@nauvoo.netbird.cloud?remote-program=/run/current-system/sw/bin/nix-daemon x86_64-linux,aarch64-linux /Users/dinesh.reddy/.ssh/id_ed25519 16 2 nixos-test,benchmark,big-parallel,kvm - c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUVaYnU0Wm9zUW1DUlI0dWVIeVR6VWx5Rjk5a1prYzRpNVh6dzI5OXB5N0Ugcm9vdEBuYXV2b28K
  '';

  xdg.configFile."nix/nix.conf".text = ''
    # Managed by home-manager: home/users/dinesh.reddy/nix-user-conf.nix
    builders = @/Users/dinesh.reddy/.config/nix/machines
    builders-use-substitutes = false
  '';
}
