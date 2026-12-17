{ pkgs, inputs, ... }:

{
  imports = [
    ../shared/nix.nix
    # System-level secrets, decrypted with the host's SSH key into /run/agenix,
    # for system services. Secrets for the user's own tools go through Home
    # Manager and the user's key instead.
    inputs.agenix.nixosModules.default
  ];

  # package config
  nixpkgs.config.allowUnfree = true;

  # Enough to clone this repo on the host itself; Home Manager adds nh
  environment.systemPackages = with pkgs; [
    git
  ];

  nix = {
    settings = {
      # Appended to the NixOS default of [ "root" ]
      trusted-users = [ "@wheel" ];

      # GC keeps the build inputs and .drv files of live outputs, so dev shells
      # (direnv) don't have to rebuild or re-download after a collection
      keep-outputs = true;
      keep-derivations = true;
    };

    # The system is built from this flake, not from channels
    channel.enable = false;

    optimise.automatic = true;

    gc = {
      automatic = true;
      dates = "Sun 02:00";
      options = "--delete-older-than 30d";
    };
  };
}
