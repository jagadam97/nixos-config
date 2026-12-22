# Home configuration for user 'dinesh.reddy' on Mac
{
  config,
  pkgs,
  osConfig,
  lib,
  ...
}:

let
  # sops secrets: from nix-darwin when run as its module, else from the
  # sops-nix home-manager module (standalone.nix), else none.
  secrets = osConfig.sops.secrets or config.sops.secrets or { };

  # Pre-rendered shell hooks; regenerated whenever a tool's store path changes.
  shellInits = pkgs.runCommand "zsh-shell-inits" { } ''
    export HOME=$TMPDIR
    {
      ${pkgs.starship}/bin/starship init zsh --print-full-init
      ${pkgs.direnv}/bin/direnv hook zsh
      ${pkgs.zoxide}/bin/zoxide init zsh
    } > $out
  '';
in
{
  imports = [
    ./packages.nix
    ./gpg.nix
  ];

  home.username = "dinesh.reddy";
  home.homeDirectory = "/Users/dinesh.reddy";

  # Let Home Manager install and manage itself
  programs.home-manager.enable = true;

  home.stateVersion = "26.11";

  # Zsh configuration
  programs.zsh = {
    enable = true;
    enableCompletion = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    oh-my-zsh = {
      enable = true;
      plugins = [
        "git"
        "sudo"
        "docker"
        "kubectl"
        # no "direnv": programs.direnv already installs the hook; the plugin
        # added a second one that ran `direnv export` twice per prompt
      ];
      theme = "robbyrussell";
    };

    history = {
      size = 100000;
      save = 100000;
      ignoreDups = true;
      ignoreSpace = true;
      expireDuplicatesFirst = true;
      share = true;
      extended = true;
    };

    shellAliases = {
      # zoxide-backed cd so every jump trains the database
      cd = "z";
    };
    initContent = ''
      export PATH="/etc/profiles/per-user/dinesh.reddy/bin:$PATH"

      # oh-my-claudecode state (keep .omc out of repos)
      export OMC_STATE_DIR="$HOME/.claude/omc"

      # Claude Code OpenTelemetry → Grafana Cloud
      export CLAUDE_CODE_ENABLE_TELEMETRY=1
      export CLAUDE_CODE_ENHANCED_TELEMETRY_BETA=1
      export OTEL_METRICS_EXPORTER=otlp
      export OTEL_LOGS_EXPORTER=otlp
      export OTEL_TRACES_EXPORTER=otlp
      export OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf
      export OTEL_EXPORTER_OTLP_ENDPOINT=https://otlp-gateway-prod-ap-south-0.grafana.net/otlp
      export OTEL_EXPORTER_OTLP_METRICS_TEMPORALITY_PREFERENCE=cumulative

      # Load secrets from sops-nix.
      # $(<file) is a zsh builtin read: no process spawn. Every exec costs
      # ~0.25s here because SentinelOne scans each launch, so startup avoids them.
      ${lib.optionalString (secrets ? juspay_api_key) ''
        if [[ -r "${secrets.juspay_api_key.path}" ]]; then
          export JUSPAY_API_KEY="$(<"${secrets.juspay_api_key.path}")"
        fi
      ''}
      ${lib.optionalString (secrets ? notion_api_key) ''
        if [[ -r "${secrets.notion_api_key.path}" ]]; then
          export NOTION_API_KEY="$(<"${secrets.notion_api_key.path}")"
        fi
      ''}
      ${lib.optionalString (secrets ? bitbucket_token) ''
        if [[ -r "${secrets.bitbucket_token.path}" ]]; then
          export BITBUCKET_TOKEN="$(<"${secrets.bitbucket_token.path}")"
        fi
      ''}
      ${lib.optionalString (secrets ? grafana_otlp_token) ''
        if [[ -r "${secrets.grafana_otlp_token.path}" ]]; then
          # one base64 exec (print -rn is a builtin, no trailing newline, same
          # bytes as the old printf); newline stripped by expansion, not tr
          _otlp_auth="$(print -rn -- "542971:$(<"${secrets.grafana_otlp_token.path}")" | base64)"
          export OTEL_EXPORTER_OTLP_HEADERS="Authorization=Basic ''${_otlp_auth//$'\n'/}"
          unset _otlp_auth
        fi
      ''}

      # Homebrew env, static copy of `brew shellenv` (eval cost ~1.3s per shell)
      if [[ -d /opt/homebrew ]]; then
        export HOMEBREW_PREFIX="/opt/homebrew"
        export HOMEBREW_CELLAR="/opt/homebrew/Cellar"
        export HOMEBREW_REPOSITORY="/opt/homebrew/Homebrew"
        fpath[1,0]="/opt/homebrew/share/zsh/site-functions"
        path=(/opt/homebrew/bin /opt/homebrew/sbin $path)
        export INFOPATH="/opt/homebrew/share/info:''${INFOPATH:-}"
      fi

      # Aliases
      alias ll='eza -la'
      alias ls='eza'
      alias cat='bat --paging=never -p'
      alias grep='rg'
      alias find='fd'
      alias top='htop'

      jclaude() {
        local MODEL

        MODEL=$(curl -s \
          'https://grid.ai.juspay.net/models?return_wildcard_routes=false&include_model_access_groups=false&only_model_access_groups=false&include_metadata=false' \
          -H 'accept: application/json' \
          -H "Authorization: Bearer $JUSPAY_API_KEY" |
          jq -r '.data[].id' | fzf)

        [[ -z "$MODEL" ]] && return 1

        env \
          GEMINI_API_KEY="" \
          GOOGLE_CLOUD_PROJECT="" \
          GOOGLE_APPLICATION_CREDENTIALS="" \
          CLAUDE_CODE_USE_VERTEX="" \
          CLOUD_ML_REGION="" \
          GOOGLE_VERTEX_PROJECT="" \
          ANTHROPIC_VERTEX_PROJECT_ID="" \
          ANTHROPIC_BASE_URL="https://grid.ai.juspay.net/" \
          ANTHROPIC_AUTH_TOKEN="$JUSPAY_API_KEY" \
          ANTHROPIC_MODEL="$MODEL" \
          ANTHROPIC_SMALL_FAST_MODEL="$MODEL" \
          CLAUDE_CODE_SUBAGENT_MODEL="$MODEL" \
          DISABLE_INTERLEAVED_THINKING=true \
          API_TIMEOUT_MS=600000 \
          BASH_MAX_TIMEOUT_MS=300000 \
          CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS=1 \
          claude "$@"
      }

      # AWS SSO account switcher: fzf-pick any account/role the SSO login can
      # see, auto-write its profile to ~/.aws/config, export AWS_PROFILE.
      #   awsp       → pick
      #   awsp off   → clear
      awsp() {
        if [[ "$1" == off ]]; then
          unset AWS_PROFILE AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
          echo "AWS profile cleared"
          return
        fi

        local session cache token region accounts acct acct_name acct_id roles role profile i
        session=$AWS_SSO_SESSION
        [[ -z $session ]] && session=juspay
        cache="$HOME/.aws/sso/cache/$(printf '%s' "$session" | shasum | cut -d' ' -f1).json"

        # Reuse cached SSO token; log in only when missing/expired
        for i in 1 2; do
          token=$(jq -r '.accessToken // empty' "$cache" 2>/dev/null)
          region=$(jq -r '.region // empty' "$cache" 2>/dev/null)
          [[ -n $token ]] && accounts=$(aws sso list-accounts --access-token "$token" \
            --region "$region" --output json 2>/dev/null) && break
          accounts=""
          [[ $i == 1 ]] && { aws sso login --sso-session "$session" || return 1; }
        done
        [[ -z $accounts ]] && { echo "awsp: cannot list SSO accounts" >&2; return 1; }

        acct=$(jq -r '.accountList[] | "\(.accountName)\t\(.accountId)"' <<<"$accounts" |
          sort | fzf --prompt='account> ' --delimiter='\t') || return 1
        acct_name=$(cut -f1 <<<"$acct")
        acct_id=$(cut -f2 <<<"$acct")

        roles=$(aws sso list-account-roles --access-token "$token" --region "$region" \
          --account-id "$acct_id" --output json | jq -r '.roleList[].roleName' | sort)
        role=$(fzf --prompt='role> ' --select-1 <<<"$roles") || return 1

        profile=$(printf '%s' "$acct_name" | tr '[:upper:] ' '[:lower:]-' | tr -cd '[:alnum:]_-')
        [[ $(wc -l <<<"$roles") -gt 1 ]] && profile="$profile-$role"

        aws configure set sso_session "$session" --profile "$profile"
        aws configure set sso_account_id "$acct_id" --profile "$profile"
        aws configure set sso_role_name "$role" --profile "$profile"
        [[ -n $(aws configure get region --profile "$profile") ]] ||
          aws configure set region "$region" --profile "$profile"

        unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
        export AWS_PROFILE=$profile
        echo "AWS_PROFILE=$profile ($acct_name / $acct_id / $role)"
      }

      # starship/direnv/zoxide init scripts, generated at build time instead of
      # `eval "$(tool init zsh)"` per shell (3+ process spawns saved). Kept last
      # so zoxide's hooks come after compinit, as zoxide requires.
      source ${shellInits}

      # fastfetch banner: once per terminal window only. Skipped in nested
      # shells, tmux panes, editor/agent terminals and non-tty sessions.
      if [[ -o interactive && -t 1 && $SHLVL -le 1 && -z $TMUX \
            && -z $CLAUDECODE && $TERM_PROGRAM != vscode && $TERM != dumb ]]; then
        fastfetch
      fi
    '';
  };

  # Starship configuration
  programs.starship = {
    enable = true;
    enableZshIntegration = false; # sourced from shellInits
    settings = {
      format = "$directory$git_branch$git_state$git_status$nix_shell$character";
      right_format = "$aws$cmd_duration$time";
      character = {
        success_symbol = "[➜](bold green)";
        error_symbol = "[✗](bold red)";
      };
      directory = {
        truncation_length = 3;
        truncate_to_repo = false;
      };
      # Shown whenever a nix dev shell is active (direnv/nix-direnv sets IN_NIX_SHELL)
      nix_shell = {
        disabled = false;
        format = "[$symbol$state( \\($name\\))]($style) ";
        symbol = "❄️ ";
        style = "bold blue";
        impure_msg = "impure";
        pure_msg = "pure";
        unknown_msg = "nix";
        heuristic = true;
      };
    };
  };

  # zoxide - `z <dir>` jump, `zi` interactive pick
  programs.zoxide = {
    enable = true;
    enableZshIntegration = false; # sourced from shellInits
  };

  # direnv + nix-direnv - auto-load flake dev shells per directory
  programs.direnv = {
    enable = true;
    enableZshIntegration = false; # sourced from shellInits
    nix-direnv.enable = true;
    config.global = {
      # nix-direnv exports a lot; the per-cd env diff is pure noise
      hide_env_diff = true;
      # first flake eval in a repo legitimately takes a while
      warn_timeout = "30s";
    };
  };

  # Weekly direnv cache/gcroot pruning lives in hosts/macbook/admin.nix
  # (launchd daemon "direnv-prune", runs as this user)

  # Git configuration
  programs.git = {
    enable = true;
    settings = {
      user.name = "Dinesh Jagadam";
      user.email = "dinesh.reddy@juspay.in";
      init.defaultBranch = "main";
      core.editor = "nvim";
      pull.rebase = true;
    };
  };

  # Neovim config owned by chezmoi; install binary only + shell aliases
  home.shellAliases = {
    vi = "nvim";
    vim = "nvim";
  };

  # Fzf configuration
  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
    defaultOptions = [
      "--height 40%"
      "--layout=reverse"
      "--border"
    ];
  };

  # Bat configuration
  programs.bat = {
    enable = true;
    config = {
      theme = "Dracula";
    };
  };

  # Eza configuration
  programs.eza = {
    enable = true;
    enableZshIntegration = true;
    icons = "auto";
    git = true;
  };

  # Tmux configuration
  # fastfetch, trimmed for shell startup. Dropped modules measured on this Mac:
  # packages (~1.2s: walks every nix/brew store entry), shell (~0.25s: spawns
  # `zsh --version`) and terminal (~0.28s: spawns the terminal app for its
  # version). Remaining ~0.55s is fastfetch's own launch under SentinelOne.
  programs.fastfetch = {
    enable = true;
    settings = {
      modules = [
        "title"
        "separator"
        "os"
        "host"
        "kernel"
        "uptime"
        "display"
        "wm"
        "cpu"
        "gpu"
        "memory"
        "swap"
        "disk"
        "localip"
        "battery"
        "break"
        "colors"
      ];
    };
  };

  programs.tmux = {
    enable = true;
    mouse = true;
    baseIndex = 1;
    escapeTime = 0;
    keyMode = "vi";
    prefix = "C-a";
    terminal = "tmux-256color";
    historyLimit = 50000;

    plugins = with pkgs.tmuxPlugins; [
      sensible
      vim-tmux-navigator
      yank
      {
        plugin = resurrect;
        extraConfig = ''
          set -g @resurrect-strategy-nvim "session"
          set -g @resurrect-capture-pane-contents "on"
        '';
      }
      {
        plugin = continuum;
        extraConfig = ''
          set -g @continuum-restore "on"
          set -g @continuum-save-interval "10"
        '';
      }
      {
        plugin = minimal-tmux-status;
        extraConfig = ''
          set -g @minimal-tmux-justify "left"
          set -g @minimal-tmux-indicator-str "  TMUX  "
          set -g @minimal-tmux-bg "#698DDA" # Zellij blue
        '';
      }
    ];

    extraConfig = ''
      # Truecolor
      set -ga terminal-overrides ",*256col*:Tc"

      # Renumber windows when one closes
      set -g renumber-windows on

      # Add thin pane borders similar to Zellij frames
      set -g pane-border-style fg='#444444'
      set -g pane-active-border-style fg='#258AAA'

      # Splits open in current path, intuitive keys
      bind | split-window -h -c "#{pane_current_path}"
      bind - split-window -v -c "#{pane_current_path}"
      bind c new-window -c "#{pane_current_path}"

      # Vi-style copy mode selection
      bind -T copy-mode-vi v send-keys -X begin-selection
      bind -T copy-mode-vi y send-keys -X copy-selection-and-cancel

      # Quick config reload
      bind r source-file ~/.config/tmux/tmux.conf \; display "Config reloaded"

      # Resize panes with prefix + HJKL
      bind -r H resize-pane -L 5
      bind -r J resize-pane -D 5
      bind -r K resize-pane -U 5
      bind -r L resize-pane -R 5
    '';
  };
  # SSO session used by `awsp`. Appended rather than managed via home.file:
  # awsp writes profiles into ~/.aws/config, so it must stay a mutable file.
  home.activation.awsSsoSession = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if ! grep -qsF '[sso-session juspay]' "$HOME/.aws/config"; then
      run mkdir -p "$HOME/.aws"
      run tee -a "$HOME/.aws/config" > /dev/null <<'EOF'

    [sso-session juspay]
    sso_start_url = https://juspayin.awsapps.com/start
    sso_region = ap-south-1
    sso_registration_scopes = sso:account:access
    EOF
    fi
  '';

  # Environment variables
  home.sessionVariables = {
    EDITOR = "nvim";
    PAGER = "less";
    LESS = "-R";

  };
}
