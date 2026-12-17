{
  pkgs,
  config,
  inputs,
  ...
}:
let
  # Public keys allowed to log in over SSH
  sshKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINGIwjJ4f/Ipv019+XD1WPkbDt/ArshotElsNN6OuR70"
    "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQC1Z5TAqmq1BeJwutTbFqEcYhIY087GnY1U06fESzGobkjnbYfsaSkg4WixK/O4WUCBSVcHmg05Hida9vbx475yt+fHr5Azwmhpl8i5rEhb1ZIguoCUdDJQq7AQU5wvyy0hTzn8yZU/ARO9ttVVgFvw9wwh0Mx4AnhQ62BicFqIWlTHaSL7OgPYqL9WFPv9xnejLLE8X+2AYvLTO66lqHpUG+Y3/RGCkjdytdAkPSyagN32MA3jZnOyoi2yuAyAgn5IUZ5yYsrAhxcs+tOOiObdvbh6ghCqaHH+wK00zGIYFA8ypu7n8NBPxxrbb6RYIWfOx6/Rl5+6VcDLPpG0xALA9W09LSEMO9Pj1aNVgGgX/9u5Aaq3KQCRNNPX4mkc7ofC4aULlBG5vN9dIMvTqDGi5+UjZtHFhds/RGFsVg6MX8dQvGH9GRoWVqS8IzKHEIZnRxSZ9qbOkv2+rnRRvveFXdgN81hPfZDVNBz/pRzZBQvOaGoH4uiEhOBGUyRGRwk="
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBzCOy0HrMg1yJzQRUwii9C617wbpHJM2GcmejvL0Oos"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBAFk/aMKAU0lLI2O/gb8bxJxE6pOVGp5mDBWmt8kmyt"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKSwonGyarOw1ZTyNaawO6twMZydc8ZwP/2w6yTPxRRR"
  ];
in
{
  imports = [
    ./hardware-configuration.nix
    ./wireguard.nix
    ../../../modules/shared/machine.nix
    ../../../modules/nixos/defaults.nix
    ../../../modules/nixos/user.nix
  ];

  machine.username = "chris";
  machine.home = "/home/chris";

  networking.hostName = "sweetums";
  networking.domain = "";

  boot.tmp.cleanOnBoot = true;

  services.openssh.enable = true;
  users.users.root.openssh.authorizedKeys.keys = sshKeys;
  users.users.${config.machine.username} = {
    openssh.authorizedKeys.keys = sshKeys;
    # The personal Rex server is a systemd user service, which stops when the
    # last session logs out unless the user lingers
    linger = true;
  };

  # Beszel agent, monitored by the hub on the home LAN over wg0. KEY, TOKEN,
  # HUB_URL, and LISTEN (sweetums' wg0 address, port 45876) come from the agenix
  # EnvironmentFile, which systemd reads as root before dropping to the agent's
  # DynamicUser, so the secret stays root-owned. The agent binds to the wg0
  # address, so it starts after the tunnel.
  age.secrets.beszel-agent-env.file = ../../../secrets/sweetums-beszel-agent.age;
  services.beszel.agent = {
    enable = true;
    environmentFile = config.age.secrets.beszel-agent-env.path;
  };
  systemd.services.beszel-agent = {
    after = [ "wireguard-wg0.service" ];
    wants = [ "wireguard-wg0.service" ];
  };
  # Must match the port in the secret's LISTEN
  networking.firewall.interfaces.wg0.allowedTCPPorts = [ 45876 ];

  # The primary user has no password, so sudo can't prompt for one
  security.sudo.wheelNeedsPassword = false;

  # Builds on this host don't see the flake's nixConfig, so caches for inputs
  # built here have to be configured system-wide
  nix.settings = {
    substituters = [ "https://my-prompt.cachix.org" ];
    trusted-public-keys = [ "my-prompt.cachix.org-1:aIzUDavhE5lzcsn6awg73yVAUnjMrAeqPATi3XrIZ0Q=" ];
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "hm-backup";
    extraSpecialArgs = { inherit inputs; };
  };

  # attic push token, decrypted with the host key into /run/agenix. The Home
  # Manager copy (modules/home/base.nix) stays disabled: this host's user key
  # isn't one of attic-token.age's recipients
  age.secrets.attic-token = {
    file = ../../../secrets/attic-token.age;
    owner = config.machine.username;
  };

  home-manager.users.${config.machine.username} = {
    imports = [
      ../../../modules/home/base.nix
      inputs.rex.homeManagerModules.default
    ];

    programs.rex.enable = true;
    services.rex.enable = true;

    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;
    };

    # `config` here is the NixOS config, so this is the system secret's path
    programs.attic-client.settings.servers.cmb-software.token-file =
      config.age.secrets.attic-token.path;

    home.stateVersion = "26.05";

    home.packages = with pkgs; [
      statix
      gitea-cli
    ];

    programs.atuin.settings.sync_address = "https://shellsync.cmb.software";
    # This host's user key is a recipient (secrets/agenix-rules.nix)
    age.secrets.atuin-key.enable = true;
    age.secrets.github-token.enable = true;

    # Headless server: no gh credential helper, and no jj/delta/LFS
    custom.git.githubCredentialHelper.enable = false;
    custom.git.extras.enable = false;

    programs.bash.enable = true;
  };

  # The installer image shipped "23.11"; raised to the installed release before
  # any stateful service existed. Read the NixOS release notes before changing.
  system.stateVersion = "26.05";
}
