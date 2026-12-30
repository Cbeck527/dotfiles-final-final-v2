# Evaluation and build fixture only. Never switch to this configuration.
# Use the runner revision locked by dotfiles. Pass --no-write-lock-file
# so this test flake never pins the local dotfiles checkout.
{
  inputs.dotfiles.url = "path:../..";

  outputs =
    { dotfiles, ... }:
    let
      inherit (dotfiles.inputs) microvm-github-runners;
      nemo = dotfiles.nixosConfigurations.nemo;
      inherit (nemo) pkgs;
      baseline = nemo.extendModules {
        modules = [
          { disabledModules = [ (dotfiles + "/hosts/nixos/nemo/github-runners.nix") ]; }
        ];
      };
      disabled = nemo.extendModules {
        modules = [ { services.microvm-github-runners.enable = false; } ];
      };
      pilot = nemo.extendModules {
        modules = [
          {
            # Use the host's actual scope and a dummy App. Exercise the
            # agenix path and rotation trigger without requiring ciphertext.
            age.secrets.nemo-github-runner-app.file = "/run/fixture/nemo-github-runner-app.age";
            services.microvm-github-runners = {
              enable = true;
              githubApp.id = "1";
            };
          }
        ];
      };
      host = pilot.config;
      cfg = host.services.microvm-github-runners;
      guest = cfg.guestConfig;
      publicCaches = c: { inherit (c.nix.settings) substituters trusted-public-keys; };
      daemonAccess = c: { inherit (c.nix.settings) allowed-users trusted-users; };
      unit = c: name: c.systemd.units."${name}.service".unit.drvPath;
      runnerTests = microvm-github-runners + "/nix/checks";
    in
    {
      checks.x86_64-linux = {
        pilot =
          assert !(baseline.config.services ? microvm-github-runners);
          assert
            disabled.config.system.build.toplevel.drvPath == baseline.config.system.build.toplevel.drvPath;
          assert builtins.all (n: unit host n == unit baseline.config n) [
            "sshd"
            "dhcpcd"
            "network-addresses-enp6s0"
          ];
          assert !host.networking.useNetworkd && !host.systemd.network.enable;
          assert host.networking.interfaces.enp6s0.useDHCP;
          assert daemonAccess host == daemonAccess baseline.config;
          assert publicCaches guest == publicCaches host && publicCaches host == publicCaches baseline.config;
          assert guest.nix.settings.trusted-users == [ "root" ];
          assert guest.nix.package == pkgs.lix && guest.nix.settings.require-sigs;
          assert !guest.security.sudo.enable && !guest.virtualisation.docker.enable;
          assert builtins.all (tool: builtins.elem tool guest.systemd.services.github-runner.path) (
            with pkgs;
            [
              binutils
              clang
              cmake
              diffutils
              gnumake
            ]
          );
          assert guest.microvm.shares == [ ] && guest.microvm.storeOnDisk && guest.microvm.registerClosure;
          assert !host.microvm.host.enable && !(host.systemd.services ? microvm-nix-daemon);
          assert host.age.secrets.nemo-github-runner-app.mode == "0400";
          assert cfg.githubApp.privateKeyFile == "/run/agenix/nemo-github-runner-app";
          assert
            host.systemd.services.microvm-scaleset.restartTriggers == [
              host.age.secrets.nemo-github-runner-app.file
            ];
          assert cfg.maxRunners == 1 && cfg.backend == "cloud-hypervisor";
          assert cfg.labels == [ "nemo-ci" ] && builtins.length cfg.urls == 1;
          pkgs.writeText "nemo-runner-guest" (toString cfg.guestManifest);
      };

      packages.x86_64-linux = {
        online = import (runnerTests + "/guest-boot/online.nix") {
          host = pilot;
          substitute = host.home-manager.users.chris.programs.my-prompt.package;
        };
        nested = import (runnerTests + "/controller-restart/nested.nix") {
          inherit pkgs;
          flake = microvm-github-runners;
        };
      };

      nixosConfigurations = {
        nemo = pilot;
        nemo-disabled = disabled;
      };
    };
}
