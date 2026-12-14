# GUI Applications managed via Homebrew casks
{ config, pkgs, lib, ... }:

{
  # Enable Homebrew for casks that aren't in nixpkgs
  homebrew = {
    enable = true;
    onActivation.autoUpdate = true;
    onActivation.cleanup = "zap";
    onActivation.extraFlags = [ "--force" ];
    onActivation.upgrade = true;

    taps = [
      # Fonts are now in homebrew/cask, no need for cask-fonts tap
    ];

    inherit (import ./brew-packages.nix) brews casks;
  };
}
