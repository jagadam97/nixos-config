# Extras for the standalone (no admin) home-manager setup on the work MacBook.
#
# Stands in for the parts of hosts/macbook that need no root. Not imported by
# the nix-darwin config, which already does these at system level.
#
# Can't be done without root, so not here: Touch ID sudo, hostname, timezone,
# tailscaled/netbird daemons, the cron-cleanup daemon.
{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:

let
  home = config.home.homeDirectory;
  brew = import ../../../hosts/macbook/brew-packages.nix;
  # Standalone-only casks. Ghostty is ghostty-bin on the nix-darwin host, but
  # here it must come from brew: it keeps its Developer ID signature, so macOS
  # App Management blocks home-manager's checkAppManagementPermission write
  # into it, and granting that permission needs admin. Same for VS Code (cask in
  # brew-packages.nix): don't add Developer ID-signed apps to home.packages.
  casks = brew.casks ++ [ "ghostty" ];
  brewfile = pkgs.writeText "Brewfile" (
    ''
      cask_args appdir: "${home}/Applications"
    ''
    + lib.concatMapStrings (b: ''brew "${b}"'' + "\n") brew.brews
    + lib.concatMapStrings (c: ''cask "${c}"'' + "\n") casks
  );
in
{
  imports = [
    inputs.sops-nix.homeManagerModules.sops
    ./nix-user-conf.nix
  ];

  # --- Nix housekeeping -----------------------------------------------------

  # Periodic nix-collect-garbage (launchd agent), as nixone had.
  nix.gc.automatic = true;

  # Weekly direnv/nix-direnv hygiene; see hosts/macbook/admin.nix for why.
  launchd.agents.direnv-prune = {
    enable = true;
    config = {
      ProgramArguments = [
        "${pkgs.writeShellScript "direnv-prune" ''
          set -uo pipefail
          export PATH="${
            lib.makeBinPath [
              pkgs.direnv
              pkgs.findutils
              pkgs.coreutils
            ]
          }"
          echo "=== direnv-prune $(date -u '+%Y-%m-%dT%H:%M:%SZ') ==="
          direnv prune || true
          if [ -d "$HOME/repos" ]; then
            find "$HOME/repos" -maxdepth 4 -type d -name .direnv -mtime +30 \
              -prune -print -exec rm -rf {} +
          fi
        ''}"
      ];
      StartCalendarInterval = [
        {
          Weekday = 0;
          Hour = 3;
          Minute = 30;
        }
      ];
      StandardOutPath = "${home}/Library/Logs/direnv-prune.log";
      StandardErrorPath = "${home}/Library/Logs/direnv-prune.log";
    };
  };

  # --- Shell ----------------------------------------------------------------

  # Bigger stack for large (GHC) builds, as nixone's work.nix had.
  programs.zsh.initContent = lib.mkBefore "ulimit -s 65500";

  # Login bash too, so `bash -l` scripts get the Nix environment.
  programs.bash = {
    enable = true;
    initExtra = "ulimit -s 65500";
  };

  home.shellAliases = {
    g = "git";
    lg = "lazygit";
    hms = "home-manager switch -b bak --flake ${home}/repos/nixos-config#dinesh.reddy";
  };

  home.sessionVariables = {
    # Casks go to ~/Applications: /Applications needs admin.
    HOMEBREW_CASK_OPTS = "--appdir=${home}/Applications";
    NAUVOO_NIX_BUILDERS = "ssh-ng://dj@nauvoo.netbird.cloud?remote-program=/run/current-system/sw/bin/nix-daemon x86_64-linux,aarch64-linux ${home}/.ssh/id_ed25519 16 1 nixos-test,benchmark,big-parallel,kvm - c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSUVaYnU0Wm9zUW1DUlI0dWVIeVR6VWx5Rjk5a1prYzRpNVh6dzI5OXB5N0Ugcm9vdEBuYXV2b28K";
  };

  # ~/.ssh/config: just pulls in ssh_custom, where the real host entries live.
  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    includes = [ "ssh_custom" ];
  };
  home.file.".ssh/ssh_custom".source = ./ssh_custom;

  programs.git.ignores = [
    "*~"
    "*.swp"
  ];

  # --- Packages, fonts, apps ------------------------------------------------

  home.packages = with pkgs; [
    # was environment.systemPackages / fonts.packages in hosts/macbook
    alacritty
    # The ghostty cask ships no CLI; keep `ghostty` on PATH.
    (writeShellScriptBin "ghostty" ''exec "$HOME/Applications/Ghostty.app/Contents/MacOS/ghostty" "$@"'')
    nerd-fonts.fira-code
    nerd-fonts.jetbrains-mono

    # from nixone
    cachix
    sd
    nixpkgs-fmt
    nix-info

    bitwarden-cli # `bw`
  ];

  # Homebrew: home-manager has no module for it, so write ~/.Brewfile and run
  # `brew bundle` on every switch, like nix-darwin's homebrew module did
  # (install + upgrade, then zap anything not listed: cleanup = "zap").
  # cask_args puts apps in ~/Applications (no admin needed for plain .app casks).
  home.file.".Brewfile".source = brewfile;

  home.activation.brewBundle = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [[ -x /opt/homebrew/bin/brew ]]; then
      verboseEcho "Running brew bundle"
      run /opt/homebrew/bin/brew bundle --file=${brewfile} \
        || warnEcho "brew bundle failed; re-run: brew bundle --global"
      run /opt/homebrew/bin/brew bundle cleanup --file=${brewfile} --force --zap \
        || warnEcho "brew bundle cleanup failed"
    else
      warnEcho "Homebrew not found at /opt/homebrew; skipping Brewfile"
    fi
  '';

  # copyApps re-copies apps into ~/Applications/Home Manager Apps, but
  # Spotlight doesn't always index the fresh copies as applications (seen with
  # Jellyfin Desktop: bundle id came up null, so it never showed in Spotlight).
  # Register them with LaunchServices and re-import them after every copy.
  home.activation.indexApps = lib.hm.dag.entryAfter [ "copyApps" ] ''
    dir="${home}/Applications/Home Manager Apps"
    if [[ -d "$dir" ]]; then
      for app in "$dir"/*.app; do
        run /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app" || true
        run /usr/bin/mdimport "$app" || true
      done
    fi
  '';

  # --- macOS user defaults (was system.defaults) ----------------------------
  # Dock/Finder pick these up after: killall Dock Finder

  targets.darwin.defaults = {
    NSGlobalDomain = {
      AppleShowAllExtensions = true;
      AppleKeyboardUIMode = 3;
      InitialKeyRepeat = 15;
      KeyRepeat = 2;
      NSAutomaticSpellingCorrectionEnabled = false;
    };
    "com.apple.dock" = {
      autohide = true;
      mru-spaces = false;
      orientation = "bottom";
    };
    "com.apple.finder".FXPreferredViewStyle = "clmv";
    "com.apple.screensaver".askForPasswordDelay = 10;
  };

  # Caps Lock -> Escape at login (was system.keyboard.remapCapsLockToEscape).
  # hidutil needs no root for the current user's session.
  launchd.agents.remap-capslock = {
    enable = true;
    config = {
      ProgramArguments = [
        "/usr/bin/hidutil"
        "property"
        "--set"
        ''{"UserKeyMapping":[{"HIDKeyboardModifierMappingSrc":30064771129,"HIDKeyboardModifierMappingDst":30064771113}]}''
      ];
      RunAtLoad = true;
    };
  };

  # --- Secrets --------------------------------------------------------------
  # Decrypted by a user launchd agent with a personal age key, since the host
  # SSH key nix-darwin used is root-only. Needs one-time setup:
  #   age-keygen -o ~/.config/sops/age/keys.txt
  # then add its public key to .sops.yaml for hosts/macbook/secrets.yaml and
  # `sops updatekeys hosts/macbook/secrets.yaml` on a machine that can decrypt.
  sops = {
    defaultSopsFile = ../../../hosts/macbook/secrets.yaml;
    defaultSopsFormat = "yaml";
    age.keyFile = "${home}/.config/sops/age/keys.txt";
    # Fixed path (default contains %r, which the shell can't expand).
    defaultSymlinkPath = "${home}/.config/sops-nix/secrets";
    secrets = {
      juspay_api_key = { };
      notion_api_key = { };
      bitbucket_token = { };
      grafana_otlp_token = { };
    };
  };
}
