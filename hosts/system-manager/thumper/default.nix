{ ... }:
{
  imports = [
    ../../../modules/system-manager/defaults.nix
  ];

  nixpkgs.hostPlatform = "x86_64-linux";
}
