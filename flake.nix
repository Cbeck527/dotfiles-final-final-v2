{
  description = "Chris Becker's nix configuration for his hosts!";

  nixConfig = {
    extra-substituters = [
      "https://nix-community.cachix.org"
      "https://cache.numtide.com"
      # TODO: re-enable once the Attic cache (cache-infra/) is back up; while it
      # is down, every Nix command warns that it "does not appear to be a binary
      # cache".
      # "https://nix.cmb.software/machines"
      "https://my-prompt.cachix.org"
    ];
    extra-trusted-public-keys = [
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      # TODO: re-enable with the nix.cmb.software substituter above
      # "machines:eauOgUdO2pwUeNnOb0m4RrWzi6wKFTnYm18PKoPbwYw="
      "my-prompt.cachix.org-1:aIzUDavhE5lzcsn6awg73yVAUnjMrAeqPATi3XrIZ0Q="
    ];
  };

  inputs = {
    # use unstable
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # Pinned for terraform 1.5.7 (last MPL-licensed version)
    nixpkgs-terraform-157.url = "github:nixos/nixpkgs/9204ded9bd5d64ccff9341c6f9eb4407ed6f1c01";

    nix-darwin = {
      url = "github:LnL7/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # homebrew: nix-homebrew installs Homebrew, at the brew release its own
    # lock pins (bumped together with nix-homebrew)
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";

    # better Rust
    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # LLM tooling
    llm-agents-nix.url = "github:numtide/llm-agents.nix";

    # https://github.com/Cbeck527/my-prompt
    my-prompt.url = "github:cbeck527/my-prompt";

    attic.url = "github:zhaofengli/attic";

    # age-encrypted secrets committed to this repo (see secrets/agenix-rules.nix)
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # System-level config (systemd units, /etc) for non-NixOS Linux hosts.
    # Follows our nixpkgs so k3s and the runner come from the same package set
    # as everything else. The cost: the profile bundles system-manager-engine,
    # which is then compiled locally once per nixpkgs bump. The CLI
    # (`nix run --inputs-from . system-manager -- switch ...`) uses the input's
    # own lock and comes from cache.numtide.com.
    system-manager = {
      url = "github:numtide/system-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rex.url = "https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz";

    # Private config for the work Mac only, imported by
    # hosts/darwin/mac-h99xrph3j9. Inputs are fetched lazily, so other hosts
    # evaluate without access to it.
    nix-config-private.url = "git+ssh://git@github.com/cbeck527/nix-config-private.git";
  };

  outputs =
    {
      self,
      fenix,
      nix-darwin,
      home-manager,
      nix-homebrew,
      ...
    }@inputs:
    let
      supportedSystems = [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
      forAllSystems = inputs.nixpkgs.lib.genAttrs supportedSystems;
      treefmtEval = forAllSystems (
        system:
        inputs.treefmt-nix.lib.evalModule inputs.nixpkgs.legacyPackages.${system} {
          projectRootFile = "flake.nix";
          programs.nixfmt.enable = true;
        }
      );

      # Every host gets every overlay; each one only adds or replaces attributes
      # it names, so an overlay a host never uses costs nothing.
      hostOverlays = [
        self.overlays.fenix
        self.overlays.terraform-157
        self.overlays.llm-agents
        self.overlays.backplane
        self.overlays.gitea-cli
        self.overlays.datadog-pup
        self.overlays.agenix
      ];

      # Standalone Home Manager configs import nixpkgs themselves, so they
      # can't see the system modules' nixpkgs.config (modules/darwin/defaults.nix,
      # modules/nixos/defaults.nix, modules/system-manager/defaults.nix). Every
      # host allows unfree packages.
      nixpkgsConfig = {
        allowUnfree = true;
        allowUnfreePredicate = (_: true);
      };

      mkDarwin =
        hostname:
        nix-darwin.lib.darwinSystem {
          system = "aarch64-darwin";
          specialArgs = { inherit inputs; };
          modules = [
            { nixpkgs.overlays = hostOverlays; }
            nix-homebrew.darwinModules.nix-homebrew
            # Home Manager is not loaded here: hosts that embed it import
            # home-manager.darwinModules.home-manager themselves, and the rest
            # run it standalone from homeConfigurations.
            # System-level agenix secrets (decrypted with the Mac's
            # /etc/ssh/ssh_host_ed25519_key into /run/agenix), for launchd
            # daemons that run outside the user session. Off because
            # everything so far is per-user and goes through the Home Manager
            # module in modules/home/base.nix. If enabled, add the host's key
            # to secrets/agenix-rules.nix and run `agenix -r` from secrets/.
            # inputs.agenix.darwinModules.default
            ./hosts/darwin/${hostname}/default.nix
          ];
        };
    in
    {
      overlays = {
        terraform-157 = _: prev: {
          terraform_1_5_7 =
            (import inputs.nixpkgs-terraform-157 {
              inherit (prev.stdenv.hostPlatform) system;
            }).terraform_1;
        };

        llm-agents =
          _: prev:
          let
            agentPkgs = inputs.llm-agents-nix.packages.${prev.stdenv.hostPlatform.system};
          in
          {
            inherit (agentPkgs)
              amp
              antigravity-cli
              claude-code
              codex
              omp
              pi
              ;
          };

        backplane = _: prev: {
          backplane = prev.callPackage ./packages/backplane.nix { };
        };

        gitea-cli = _: prev: {
          gitea-cli = prev.callPackage ./packages/gitea-cli.nix { };
        };

        datadog-pup = _: prev: {
          datadog-pup = prev.callPackage ./packages/datadog-pup.nix { };
        };

        fenix = fenix.overlays.default;

        # Exposes the `agenix` CLI as pkgs.agenix
        agenix = inputs.agenix.overlays.default;
      };

      # macOS configurations
      darwinConfigurations = {
        # Personal
        beckbook-pro = mkDarwin "beckbook-pro";
        dumbo = mkDarwin "dumbo";

        # work
        mac-h99xrph3j9 = mkDarwin "mac-h99xrph3j9";
      };

      # NixOS configurations
      nixosConfigurations = {
        # VPS
        sweetums = inputs.nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          specialArgs = { inherit inputs; };
          modules = [
            { nixpkgs.overlays = hostOverlays; }
            home-manager.nixosModules.home-manager
            ./hosts/nixos/sweetums/default.nix
          ];
        };
      };

      # Standalone Home Manager configurations. Keys follow what `nh home` looks
      # up on its own: `<user>@<hostname>`, then `<user>`.
      homeConfigurations = {
        # Dotfiles for the beckbook-pro nix-darwin host, switched without sudo
        "chris@beckbook-pro" = home-manager.lib.homeManagerConfiguration {
          pkgs = import inputs.nixpkgs {
            system = "aarch64-darwin";
            overlays = hostOverlays;
            config = nixpkgsConfig;
          };
          extraSpecialArgs = { inherit inputs; };
          modules = [
            ./hosts/darwin/beckbook-pro/home.nix
          ];
        };

        # Dotfiles for the dumbo nix-darwin host, switched without sudo
        "chris@dumbo" = home-manager.lib.homeManagerConfiguration {
          pkgs = import inputs.nixpkgs {
            system = "aarch64-darwin";
            overlays = hostOverlays;
            config = nixpkgsConfig;
          };
          extraSpecialArgs = { inherit inputs; };
          modules = [
            ./hosts/darwin/dumbo/home.nix
          ];
        };

        "chris@bambi" = home-manager.lib.homeManagerConfiguration {
          pkgs = import inputs.nixpkgs {
            system = "x86_64-linux";
            overlays = hostOverlays;
            config = nixpkgsConfig;
          };
          extraSpecialArgs = { inherit inputs; };
          modules = [
            ./hosts/linux/bambi/default.nix
          ];
        };

        "chris@figment" = home-manager.lib.homeManagerConfiguration {
          pkgs = import inputs.nixpkgs {
            system = "x86_64-linux";
            overlays = hostOverlays;
            config = nixpkgsConfig;
          };
          extraSpecialArgs = { inherit inputs; };
          modules = [
            ./hosts/linux/figment/default.nix
          ];
        };

        "chris@thumper" = home-manager.lib.homeManagerConfiguration {
          pkgs = import inputs.nixpkgs {
            system = "x86_64-linux";
            overlays = hostOverlays;
            config = nixpkgsConfig;
          };
          extraSpecialArgs = { inherit inputs; };
          modules = [
            ./hosts/linux/thumper/default.nix
          ];
        };

        # Shared config for every Coder workspace (hosts/linux/coder). Workspace
        # hostnames are throwaway, so it is keyed by username alone, which
        # `nh home` falls back to after `<user>@<hostname>`.
        christopher-becker = home-manager.lib.homeManagerConfiguration {
          pkgs = import inputs.nixpkgs {
            system = "x86_64-linux";
            overlays = hostOverlays;
            config = nixpkgsConfig;
          };
          extraSpecialArgs = { inherit inputs; };
          modules = [
            ./hosts/linux/coder/default.nix
          ];
        };
      };

      # System-level config for non-NixOS Linux hosts (system-manager). The same
      # host's user config stays in homeConfigurations.
      systemConfigs = {
        thumper = inputs.system-manager.lib.makeSystemConfig {
          # system-manager main still declares nixpkgs 26.11 while
          # nixpkgs-unstable is 27.05. Remove once it catches up: eval fails
          # with "meant to be used with nixpkgs ..." only while it is needed.
          allowUnsupportedNixpkgs = true;
          # Not `nixpkgs.overlays` in a module: system-manager types that option
          # `listOf anything`, whose merge forces each overlay's attribute
          # values, so any `prev.callPackage` overlay recurses infinitely.
          overlays = hostOverlays;
          modules = [
            ./hosts/system-manager/thumper/default.nix
          ];
        };
      };

      formatter = forAllSystems (system: treefmtEval.${system}.config.build.wrapper);

      checks = forAllSystems (system: {
        formatting = treefmtEval.${system}.config.build.check self;
      });
    };
}
