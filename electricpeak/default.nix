inputs@{
      self,
      nixpkgs,
      home-manager,
      opnix,
      ...
    }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      privateRoot = ../sensitive/electricpeak;
      hasPrivate = builtins.pathExists (privateRoot + "/settings.nix");
      settings = requirePrivate: if requirePrivate then import (privateRoot + "/settings.nix") else import ./examples/settings.nix;
      lib = pkgs.lib;
      # Upstream constructs a private package set inside its module. Supply the
      # patched binary there without building a Linux source tree during evaluation.
      upstreamModule = builtins.readFile (opnix + "/nix/module.nix");
      upstreamPackage = "import ./package.nix {pkgs = final;}";
      opnixModule = assert lib.hasInfix upstreamPackage upstreamModule;
        import (builtins.toFile "electricpeak-opnix-module.nix" (builtins.replaceStrings
          [ upstreamPackage ] [ "config._module.args.electricpeakOpnix" ] upstreamModule));
      opnixPackage = (import (opnix + "/nix/package.nix") { inherit pkgs; }).overrideAttrs (old: {
        patches = (old.patches or []) ++ [ ./modules/onepassword-secrets/opnix-client-lifetime.patch ];
        checkPhase = ''
          runHook preCheck
          go test ./...
          runHook postCheck
        '';
      });
      servicePackages =
        inputs.electricpeak-services.lib.mkRawbackupPackages { inherit pkgs; }
        // inputs.electricpeak-services.lib.mkStatusPackages { inherit pkgs; };
      zerotierPkgs = import inputs."nixpkgs-zerotier" {
        inherit system;
        config.allowUnfreePredicate = pkg:
          builtins.elem (lib.getName pkg) [
            "zerotierone"
          ];
      };
      makeNixosConfiguration = requirePrivateSystemConfiguration:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {
            inherit self zerotierPkgs requirePrivateSystemConfiguration;
            electricpeakSettings = settings requirePrivateSystemConfiguration;
            electricpeakServices = inputs.electricpeak-services;
            gallatin = self.outPath;
          };
          modules = [
            ./configuration.nix
            opnixModule
            { _module.args.electricpeakOpnix = opnixPackage; }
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
                    ../shared/neovim/home-manager.nix
                    ../shared/zsh/home-manager.nix
                  ];
                  gallatin.skills.enable = true;
                  gallatin.neovim.enable = true;
                  gallatin.zsh.enable = true;
                };
                github-actions = ./users/github-actions/default.nix;
              };

              # Optionally, use home-manager.extraSpecialArgs to pass
              # arguments to home.nix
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
        codex = inputs.codex-cli-nix.packages.${system}.default;
        opnix = opnixPackage;
        inherit (servicePackages) rawbackup-status-collector electricpeak-status-collector;
      };

      lib = {
        servicesSource = inputs.electricpeak-services.outPath;
        servicesRevision = inputs.electricpeak-services.rev;
      };

      checks.${system} = {
        postgres-mcp = import ./modules/postgres-mcp/tests.nix {
          inherit lib pkgs;
          configuration = self.nixosConfigurations.electricpeak-public;
        };
        rawbackup-status-collector = servicePackages.rawbackup-status-collector;
        # Build the actual host integration, including configured workflow packages.
        electricpeak-public = (self.nixosConfigurations.electricpeak-public.extendModules {
          modules = [{
            # Exercise every custom service even though the sanitized host leaves
            # optional workflows disabled. This check is never activated.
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
      devShells.${system} = {
        public = pkgs.mkShell {
          packages = with pkgs; [
            actionlint
            gitleaks
            python3
            shellcheck
          ];
        };
      };
    }
