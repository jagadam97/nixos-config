# Homebrew packages for the MacBook, shared by:
#  - hosts/macbook/gui-apps.nix (nix-darwin `homebrew` module)
#  - home/users/dinesh.reddy/standalone.nix (~/.Brewfile, no-admin setup)
{
  brews = [
    # CLI tools that might not be in nixpkgs or you prefer from brew
    # Most CLI tools are migrated to Nix, add any remaining ones here
    "gitleaks"
  ];

  casks = [
    "android-studio"
    "bitwarden"
    "brave-browser"
    "claude-code"
    "font-fira-code"
    "font-powerline-symbols"
    "google-chrome"
    "herdr-app"
    "iterm2"
    "notion-calendar"
    "notion"
    "postman"
    "raycast"
    "rectangle"
    "slack"
    "spotify"
    "visual-studio-code"
    "vivaldi"
    "vlc"
    "zed"
  ];
}
