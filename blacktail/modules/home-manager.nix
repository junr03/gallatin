{
  config,
  hostProfile,
  hostProfileLineage,
  lib,
  pkgs,
  rex,
  ...
}:
let
  user = hostProfile.username;
  userHome = "/Users/${user}";
  # Shared configuration files and profile-supplied public keys.
  userFiles = import ./files.nix {
    inherit
      config
      hostProfile
      lib
      user
      ;
  };
in
{
  users.users.${user} = {
    name = user;
    home = userHome;
    isHidden = false;
    shell = pkgs.zsh;
  };

  # Nix system packages from packages.nix are wired in host.nix.
  # Homebrew selections are wired here and installed during Darwin activation.
  homebrew = {
    enable = true;
    # Homebrew casks selected for this profile.
    casks = import ./casks.nix {
      inherit lib;
      profiles = hostProfileLineage;
    };
    # Homebrew formulae selected for this profile.
    brews = import ./brews.nix {
      inherit lib;
      profiles = hostProfileLineage;
    };
    # Shared Mac App Store applications.
    masApps = import ./mas-apps.nix;
    # Use the taps declared by nix-homebrew; trust the custom cask sources.
    taps = map (
      tap:
      if
        builtins.elem tap [
          "junr03/homebrew-blacktail"
          "saffsanity/homebrew-sill"
        ]
      then
        {
          name = tap;
          trusted = true;
        }
      else
        tap
    ) (builtins.attrNames config.nix-homebrew.taps);

    # Reconcile Homebrew installations with the declared selections.
    onActivation = {
      autoUpdate = false;
      cleanup = "uninstall";
      # Forward batched install progress to Gallatin's private log and status line.
      extraFlags = [ "--verbose" ];
      upgrade = true;
    };

  };

  home-manager = {
    backupFileExtension = hostProfile.homeManager.backupFileExtension;
    extraSpecialArgs = {
      inherit rex;
      rexExecutable = "${config.homebrew.prefix}/bin/rex";
    };
    useGlobalPkgs = true;
    # Install declared npm packages in the user's prefix during Home Manager activation.
    sharedModules = [
      (
        {
          config,
          lib,
          pkgs,
          ...
        }:
        let
          packages = config.blacktail.npm.packages;
        in
        {
          options.blacktail.npm.packages = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "npm package specs to install globally during Home Manager activation.";
          };

          config = {
            home.sessionPath = [ "$HOME/.npm-packages/bin" ];
            home.activation.installNpmPackages = lib.mkIf (packages != [ ]) (
              lib.hm.dag.entryAfter [ "writeBoundary" ] ''
                run ${pkgs.coreutils}/bin/env PATH="${pkgs.nodejs}/bin:$PATH" \
                  ${pkgs.nodejs}/bin/npm install --global --prefix "$HOME/.npm-packages" \
                  -- ${lib.escapeShellArgs packages}
              ''
            );
          };
        }
      )
    ];
    users.${user} =
      {
        pkgs,
        config,
        lib,
        rex,
        ...
      }:
      {
        imports = [
          # Shared editor configuration from Gallatin.
          ../../shared/neovim/home-manager.nix
          # Shared shell prompt configuration from Gallatin.
          ../../shared/zsh/home-manager.nix
          ../../shared/gh/home-manager.nix
          ../../shared/git/home-manager.nix
          ../../shared/ssh/home-manager.nix
          ../../shared/tmux/home-manager.nix
          # Rex cask configuration.
          rex.homeManagerModules.default
          ./rex/home-manager.nix
          # Link Gallatin's shared skills and any additional Blacktail skill sources.
          ../../shared/skills
          # Install Gallatin's shared Codex configuration and supporting files.
          ../../shared/codex/home-manager.nix
        ];

        gallatin.codex.enable = true;
        gallatin.skills.enable = true;
        gallatin.neovim.enable = true;
        gallatin.zsh.enable = true;
        gallatin.git.enable = true;
        gallatin.ssh.enable = true;
        gallatin.tmux.enable = true;

        # Feed profile-selected npm specs into the activation installer above.
        blacktail.npm.packages = import ./npm.nix {
          inherit lib;
          profiles = hostProfileLineage;
        };

        # Home Manager's generated manpage uses nixosOptionsDoc, which emits
        # a Nix 2.34 string-context warning while creating options.json.
        manual.manpages.enable = false;

        home = {
          # Install the shared files selected by files.nix.
          file = userFiles;
          # Expose user-installed tools; the npm installer adds its own bin directory.
          sessionPath = [
            "$HOME/.pnpm-packages/bin"
            "$HOME/.pnpm-packages"
            "$HOME/bin"
            "$HOME/.local/bin"
            "$HOME/.local/share/bin"
          ];
          sessionVariables = {
            ALTERNATE_EDITOR = "";
            HISTIGNORE = "pwd:ls:cd";
          };
          stateVersion = "23.11";
        };
        programs = {
          gh = {
            gitCredentialHelper.enable = false;
          };
          zsh = {
            enable = true;
            autocd = false;
            cdpath = [ "~/.local/share/src" ];
            shellAliases = {
              # Use difftastic for diffing
              diff = "difft";

              # Use ghostscript for PDF compression
              compress-pdf = ''
                compress_pdf() {
                  if [ $# -ne 2 ]; then
                    echo "Usage: compress-pdf <input.pdf> <output.pdf>"
                    return 1
                  fi
                  gs -sDEVICE=pdfwrite -dCompatibilityLevel=1.4 -dPDFSETTINGS=/ebook -dNOPAUSE -dQUIET -dBATCH -sOutputFile="$2" "$1"
                }; compress_pdf
              '';
            }
            // (hostProfile.shellAliases or { });
            initContent = lib.mkBefore ''
              # nix shortcuts
              shell() {
                if (( $# != 1 )); then
                  echo "Usage: shell <package>"
                  return 1
                fi

                nix shell "nixpkgs#$1"
              }

              # Copy missing files with per-file progress, preserving existing destinations.
              copy_files() {
                if (( $# != 2 )); then
                  echo "Usage: copy_files <src> <dst>"
                  return 1
                fi

                rsync --archive --verbose --progress --ignore-existing -- "$1" "$2"
              }

              # pnpm is a javascript package manager
              alias pn=pnpm
              alias px=pnpx

              # Always color ls and group directories
              alias ls='ls --color=auto'

              # Path to iCloud Drive
              alias icloud='cd $HOME/Library/Mobile\ Documents/com~apple~CloudDocs'
            '';
          };
          git = {
            enable = true;
            ignores = [ "*.swp" ];
            lfs = {
              enable = true;
            };
            signing = {
              key = "${userHome}/.ssh/${hostProfile.git.signingKey}.pub";
              format = "ssh";
              signer = hostProfile.git.signer;
              signByDefault = true;
            };
            settings = {
              user = {
                name = hostProfile.git.name;
                email = hostProfile.git.email;
              };
              core = {
                editor = "nvim";
                autocrlf = "input";
              };
              rebase.autoStash = true;
            };
          };
          ssh = {
            enable = true;
            enableDefaultConfig = false;

            settings = {
              "*" = {
                IdentityAgent = ''"${userHome}/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"'';
                HashKnownHosts = true;
              };
            }
            // lib.mapAttrs' (
              _: identity:
              lib.nameValuePair identity.host (
                {
                  IdentitiesOnly = true;
                  IdentityFile = "${userHome}/.ssh/${identity.identityFile}";
                }
                // lib.optionalAttrs (identity ? hostName) { HostName = identity.hostName; }
                // lib.optionalAttrs (identity ? user) { User = identity.user; }
              )
            ) hostProfile.ssh;
          };
          tmux = {
            enable = true;
            plugins = with pkgs.tmuxPlugins; [
              vim-tmux-navigator
              sensible
              yank
              prefix-highlight
              {
                plugin = power-theme;
                extraConfig = ''
                  set -g @tmux_power_theme 'gold'
                '';
              }
              {
                plugin = resurrect; # Used by tmux-continuum

                # Use XDG data directory
                # https://github.com/tmux-plugins/tmux-resurrect/issues/348
                extraConfig = ''
                  set -g @resurrect-dir '$HOME/.cache/tmux/resurrect'
                  set -g @resurrect-capture-pane-contents 'on'
                  set -g @resurrect-pane-contents-area 'visible'
                '';
              }
              {
                plugin = continuum;
                extraConfig = ''
                  set -g @continuum-restore 'on'
                  set -g @continuum-save-interval '5' # minutes
                '';
              }
            ];
            terminal = "screen-256color";
            prefix = "C-x";
            escapeTime = 10;
            historyLimit = 50000;
            extraConfig = ''
              # Remove Vim mode delays
              set -g focus-events on

              # -----------------------------------------------------------------------------
              # Key bindings
              # -----------------------------------------------------------------------------

              # Unbind default keys
              unbind C-b
              unbind '"'
              unbind %

              # Split panes, vertical or horizontal
              bind-key x split-window -v
              bind-key v split-window -h

              # Move around panes with vim-like bindings (h,j,k,l)
              bind-key -n M-k select-pane -U
              bind-key -n M-h select-pane -L
              bind-key -n M-j select-pane -D
              bind-key -n M-l select-pane -R

              bind-key -T copy-mode-vi 'C-h' select-pane -L
              bind-key -T copy-mode-vi 'C-j' select-pane -D
              bind-key -T copy-mode-vi 'C-k' select-pane -U
              bind-key -T copy-mode-vi 'C-l' select-pane -R
              bind-key -T copy-mode-vi 'C-\\' select-pane -l
            '';
          };
        };

      };
  };
}
