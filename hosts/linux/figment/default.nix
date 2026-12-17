{
  pkgs,
  lib,
  config,
  ...
}:
let
  # Nix-built btop only searches the Nix store, so it never finds the host
  # NVIDIA driver's NVML. Expose just that one library rather than all of
  # /usr/lib, which would mix the host's glibc-linked libs into Nix binaries.
  hostNvml = pkgs.runCommand "host-nvml" { } ''
    mkdir -p $out/lib
    ln -s /usr/lib/x86_64-linux-gnu/libnvidia-ml.so.1 $out/lib/libnvidia-ml.so.1
    ln -s /usr/lib/x86_64-linux-gnu/libnvidia-ml.so.1 $out/lib/libnvidia-ml.so
  '';
  btopWithGpu = pkgs.symlinkJoin {
    name = "btop-with-host-nvml";
    paths = [ pkgs.btop ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/btop --prefix LD_LIBRARY_PATH : ${hostNvml}/lib
    '';
  };
in
{
  imports = [
    ../../../modules/shared/machine.nix
    ../../../modules/shared/nix.nix
    ../../../modules/home/base.nix
    ../../../modules/home/dev.nix
    ../../../packages/bash.nix
  ];

  machine.username = "chris";
  machine.home = "/home/chris";

  home = {
    username = config.machine.username;
    homeDirectory = config.machine.home;
    stateVersion = "25.05";

    packages = with pkgs; [
      aria2
      gitea-cli
      python313Packages.huggingface-hub
    ];
  };

  programs.btop = {
    enable = true;
    # hiPrio: base.nix also installs plain btop.
    package = lib.hiPrio btopWithGpu;
    settings = {
      shown_boxes = "cpu gpu0 mem net proc";
      show_gpu_info = "On";
      # Skip the Intel iGPU; only the RTX 5090 is interesting.
      shown_gpus = "nvidia";
    };
  };

  programs.atuin.settings.sync_address = "https://shellsync.cmb.software";
  # This host's user key is a recipient (secrets/agenix-rules.nix)
  age.secrets.atuin-key.enable = true;
  age.secrets.github-token.enable = true;

  # only true on darwin by default
  custom.git.githubCredentialHelper.enable = true;

  # Commits made on this host are unsigned
  custom.git.signing.enable = false;

  # Home Manager can't change the /etc/passwd login shell, and a nix-profile
  # fish there breaks logins if the profile is ever missing. Keep bash as the
  # login shell and exec fish for interactive sessions instead.
  custom.bash.fishHandoff.enable = true;
}
