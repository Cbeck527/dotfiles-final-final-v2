{ config, lib, ... }:

let
  cfg = config.services.microvm-github-runners;
in
{
  imports = [ ../../../modules/nixos/github-runner-microvms.nix ];

  # Let the preflight fixture evaluate the same host with the service off.
  services.microvm-github-runners = {
    enable = lib.mkDefault true;
    backend = "cloud-hypervisor";
    name = "nemo-ci";
    labels = [ "nemo-ci" ];
    urls = [ "https://github.com/Cbeck527/esp32-ooler-proxy" ];
    # The pilot's host-tests job builds with Clang and CMake. Its firmware
    # job stays on GitHub-hosted runners, where it can use Docker and sudo.
    guestModules = [
      ({ pkgs, ... }: {
        microvm-github-runner.packages = with pkgs; [
          binutils
          clang
          cmake
          diffutils
          gnumake
        ];
      })
    ];
    network = {
      bridge = "microbr";
      subnet = "10.231.0";
      externalInterface = "enp6s0";
    };
    maxRunners = 1;
    memReservePercent = 15;
    diskReservePercent = 20;
    cloudHypervisor = {
      vcpu = 4;
      bootMemMiB = 4096;
      maxMemMiB = 16384;
      diskGiB = 64;
      maxRuntimeSec = 4500;
    };
    githubApp = {
      # nemo-microvm-github-runners. The controller looks up the installation.
      id = lib.mkDefault "6460243";
      privateKeyFile = config.age.secrets.nemo-github-runner-app.path;
    };
  };

  age.secrets = lib.mkIf cfg.enable {
    nemo-github-runner-app = {
      file = lib.mkDefault ../../../secrets/nemo-github-runner-app.age;
      mode = "0400";
    };
  };

  # A rotation changes the ciphertext but leaves the runtime path alone.
  systemd.services = lib.mkIf cfg.enable {
    microvm-scaleset.restartTriggers = [ config.age.secrets.nemo-github-runner-app.file ];
  };
}
