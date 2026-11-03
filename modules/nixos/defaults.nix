{ pkgs, inputs, ... }:

{
  imports = [
    ../shared/nix.nix
    # System-level secrets, decrypted with the host's SSH key into /run/agenix.
    # Use these (with `owner`) on servers: the user there has no private key of
    # their own, so Home Manager secrets can't decrypt.
    inputs.agenix.nixosModules.default
  ];

  # package config
  nixpkgs.config.allowUnfree = true;

  # Enough to clone this repo and run `just switch` on the host itself
  environment.systemPackages = with pkgs; [
    git
    just
  ];

  nix = {
    settings = {
      # Appended to the NixOS default of [ "root" ]
      trusted-users = [ "@wheel" ];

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
