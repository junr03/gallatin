inputs@{
      self,
      nixpkgs,
      home-manager,
      opnix,
      ...
    }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; overlays = [ inputs.codex-cli-nix.overlays.default ]; };
      privateRoot = ../sensitive/electricpeak;
      private = import ../lib/private-family.nix { lib = nixpkgs.lib; } { family = "electricpeak"; root = privateRoot; };
      hasPrivate = private.available;
      settings = requirePrivate: if requirePrivate then import (privateRoot + "/settings.nix") else import ./examples/settings.nix;
      lib = pkgs.lib;
      familyPackages = import ./packages { inherit inputs pkgs; };
      makeNixosConfiguration = requirePrivateSystemConfiguration:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {
            inherit self requirePrivateSystemConfiguration;
            electricpeakSettings = settings requirePrivateSystemConfiguration;
            electricpeakServices = inputs.electricpeak-services;
            gallatin = self.outPath;
          };
          modules = [
            ./configuration.nix
            familyPackages.opnixModule
            {
              _module.args.electricpeakOpnix = familyPackages.opnix;
              nixpkgs.overlays = [ inputs.codex-cli-nix.overlays.default ];
            }
            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.extraSpecialArgs.electricpeakSettings = settings requirePrivateSystemConfiguration;
              home-manager.users = {
                ${(settings requirePrivateSystemConfiguration).username} = {
                  imports = [
                    ./users/person/default.nix
                    inputs.rex.homeManagerModules.default
                    ../shared/skills
                    ../shared/codex/home-manager.nix
                    ../shared/neovim/home-manager.nix
                    ../shared/zsh/home-manager.nix
                  ];
                  gallatin.codex.enable = true;
                  gallatin.skills.enable = true;
                  gallatin.neovim.enable = true;
                  gallatin.zsh.enable = true;
                };
                github-actions = ./users/github-actions/default.nix;
              };

            }
          ];
        };
    in
    {
      nixosConfigurations = {
        # Keep a public configuration for evaluation and documentation. It is
        # never a valid production deployment target.
        electricpeak-public = makeNixosConfiguration false;
      } // nixpkgs.lib.optionalAttrs (hasPrivate) {
        electricpeak = makeNixosConfiguration true;
      };

      packages.${system} = {
        electricpeak-opnix = familyPackages.opnix;
        electricpeak-rawbackup-status-collector = familyPackages.rawbackup-status-collector;
        inherit (familyPackages) electricpeak-status-collector;
      };

      lib = {
        servicesSource = inputs.electricpeak-services.outPath;
        servicesRevision = inputs.electricpeak-services.rev;
      };

      checks.${system} = {
        electricpeak-mcp-compose = pkgs.runCommand "electricpeak-mcp-compose" {
          nativeBuildInputs = [ pkgs.compose2nix ];
        } ''
          bash ${./containers/source}/mcp/test.sh --offline
          touch "$out"
        '';
        electricpeak-postgres-mcp = import ./modules/postgres-mcp/tests.nix {
          inherit lib pkgs;
          configuration = self.nixosConfigurations.electricpeak-public;
        };
        electricpeak-rawbackup-status-collector = familyPackages.rawbackup-status-collector;
        # Build the actual host integration, including configured workflow packages.
        electricpeak-public = (self.nixosConfigurations.electricpeak-public.extendModules {
          modules = [{
            # Exercise every custom service even though the sanitized host leaves
            # optional workflows disabled. This check is never activated.
            imports = [ ./containers/source/mcp ];
            services.substackDigest.enable = true;
            services.opendashboards.enable = true;
            services.photoWorkflow = {
              enable = true;
              external.enable = true;
              internxt.enable = true;
            };
          }];
        }).config.system.build.toplevel;
      };
    }
