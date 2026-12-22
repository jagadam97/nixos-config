# GPG commit signing and SSH through gpg-agent.
#
# Keys follow the kees repo layout: certify-only primary (offline, in
# Bitwarden), with [S]/[E]/[A] subkeys on this machine.
#   work:     dinesh.reddy@juspay.in   B564…CE3C  (default)
#   personal: dineshjagadam@gmail.com  35B9…BF7B  (repos with a GitHub remote)
#
# Not services.gpg-agent: on darwin it moves the sockets to /private/var/run
# and its zsh hook spawns gpgconf + gpg-connect-agent in every shell, which
# SentinelOne makes slow here. This needs no per-shell process at all.
{
  config,
  pkgs,
  lib,
  ...
}:

let
  home = config.home.homeDirectory;
  gnupg = pkgs.gnupg;

  work = {
    email = "dinesh.reddy@juspay.in";
    # Primary fingerprint: gpg picks the [S] subkey itself.
    key = "B56400347E7A584EF6055B652AB7A161227ECE3C";
    authKeygrip = "D374ABC870600C3C9D3A75F095A5E7D41014AB87"; # [A] D938C72A750AC078
  };
  personal = {
    email = "dineshjagadam@gmail.com";
    key = "35B99C905D3DBE3C1EC306FB463DF11079CBBF7B";
    authKeygrip = "0295F0B8B159BB7DAF30534ACB81FFCAFC382CE3"; # [A] E34F075B4F1F8757
  };
in
{
  # --- Git signing ----------------------------------------------------------

  programs.git.settings = {
    user.signingKey = work.key;
    commit.gpgSign = true;
    tag.gpgSign = true;
    gpg.program = "${gnupg}/bin/gpg";
  };

  # Any repo with a GitHub remote commits and signs as the personal identity.
  # `**` only spans directories right after a `/`, hence `:*/**` for scp-style.
  programs.git.includes =
    map
      (url: {
        condition = "hasconfig:remote.*.url:${url}";
        contents.user = {
          email = personal.email;
          signingKey = personal.key;
        };
      })
      [
        "git@github.com:*/**"
        "ssh://git@github.com/**"
        "https://github.com/**"
      ];

  # --- SSH via gpg-agent ----------------------------------------------------

  home.file.".gnupg/gpg-agent.conf".text = ''
    enable-ssh-support
  '';

  # [A] subkeys gpg-agent offers to ssh.
  home.file.".gnupg/sshcontrol".text = ''
    ${work.authKeygrip}
    ${personal.authKeygrip}
  '';

  # Static path (what `gpgconf --list-dirs agent-ssh-socket` prints), so no
  # spawn per shell. ~/.ssh/id_* files still work if the agent is down.
  home.sessionVariables.SSH_AUTH_SOCK = "${home}/.gnupg/S.gpg-agent.ssh";
  programs.zsh.initContent = "export GPG_TTY=$TTY";

  # ssh doesn't start gpg-agent on its own, so start it at login.
  launchd.agents.gpg-agent = {
    enable = true;
    config = {
      ProgramArguments = [
        "${gnupg}/bin/gpgconf"
        "--launch"
        "gpg-agent"
      ];
      RunAtLoad = true;
    };
  };
}
