{
  config,
  inputs,
  pkgs,
  ...
}:
{
  imports = [
    ./hardware-configuration.nix
    ../../../modules/shared/machine.nix
    ../../../modules/nixos/defaults.nix
    ../../../modules/nixos/public-caches.nix
    ../../../modules/nixos/user.nix
    ./github-runners.nix
  ];

  machine.username = "chris";
  machine.home = "/home/chris";

  # OVH provides the public IPv4 address and default route on this NIC.
  networking = {
    hostName = "nemo";
    useDHCP = false;
    interfaces.enp6s0.useDHCP = true;
  };

  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };
  users.users.${config.machine.username} = {
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINGIwjJ4f/Ipv019+XD1WPkbDt/ArshotElsNN6OuR70 chris@beckbook-pro"
    ];
    # Start the personal Rex server at boot and keep sessions alive after logout.
    linger = true;
  };
  security.sudo.wheelNeedsPassword = false;

  # Keep the firmware fallback path bootable on either NVMe, even after an
  # OVH firmware reset. Limit the kernels copied to each 1 GiB ESP.
  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    efiInstallAsRemovable = true;
    configurationLimit = 8;
    mirroredBoots = [
      {
        path = "/boot";
        devices = [ "nodev" ];
      }
      {
        path = "/boot2";
        devices = [ "nodev" ];
      }
    ];
  };

  # All four subvolumes share one mirror, so scrub it just once.
  services.btrfs.autoScrub = {
    enable = true;
    fileSystems = [ "/" ];
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "hm-backup";
    extraSpecialArgs = { inherit inputs; };

    users.${config.machine.username} = {
      imports = [
        ../../../modules/home/base.nix
        ../../../packages/llms
        inputs.rex.homeManagerModules.default
      ];

      # Codex uses bwrap for its Linux sandbox.
      home.packages = [ pkgs.bubblewrap ];

      programs.rex.enable = true;
      services.rex.enable = true;

      # Let Rex add its xterm-256color fallback for outbound SSH.
      programs.ssh = {
        enable = true;
        enableDefaultConfig = false;
      };

      programs.bash.enable = true;
      programs.atuin.settings.sync_address = "https://shellsync.cmb.software";
      custom.git.extras.enable = false;
      custom.git.signing.enable = false;
      home.stateVersion = "26.11";
    };
  };

  system.stateVersion = "26.11";
}
