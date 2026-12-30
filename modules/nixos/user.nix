{ pkgs, config, ... }:
let
  inherit (config.machine) username home;
  fishFunctions = config.home-manager.users.${username}.programs.fish.functions;
in
{
  # Primary user account. No password is set: login is SSH keys only, so give
  # the host either passwordless sudo for wheel or a hashedPassword.
  users.users.${username} = {
    isNormalUser = true;
    inherit home;
    description = "Chris Becker";
    extraGroups = [ "wheel" ];
    shell = pkgs.fish;
  };

  programs.fish = {
    # Installs fish system-wide and registers it in /etc/shells
    enable = true;

    # Fish defines aliases as functions at startup, which prevents autoloading
    # Home Manager functions with the same names.
    shellAliases = builtins.mapAttrs (_: _: null) fishFunctions;
  };
}
