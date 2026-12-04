{
  nixosModulesPath,
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.k3s;
  configFile = "/run/k3s-config/config.yaml";
in
{
  # nixpkgs' NixOS k3s module (services.k3s), unchanged
  imports = [ "${nixosModulesPath}/services/cluster/rancher/default.nix" ];

  options.custom.k3s.configAgeFile = lib.mkOption {
    type = lib.types.nullOr lib.types.path;
    default = null;
    description = ''
      agenix file holding a k3s config.yaml, encrypted to the host's SSH key.
      For per-host settings that stay out of this public repo, such as
      node-ip. Decrypted at boot into ${configFile}, which k3s reads with
      --config.
    '';
  };

  config = lib.mkMerge [
    {
      # The module asks boot.zfs.enabled to decide whether ZFS tools go on
      # k3s's PATH. system-manager stubs `boot` as types.raw, which accepts
      # exactly one definition and is never applied to the host.
      boot.zfs.enabled = false;

      systemd.services.k3s = {
        # Debian enables AppArmor, and containerd loads its default profile with
        # apparmor_parser. Units here get a Nix-only PATH, without /usr/sbin.
        path = [ pkgs.apparmor-parser ];
        # Pod traffic needs the rules in /etc/nftables.conf
        after = [ "nftables.service" ];
      };
    }

    (lib.mkIf (cfg.configAgeFile != null) {
      services.k3s.configPath = configFile;

      # The dependency sits on k3s's side, in its own unit file
      systemd.services.k3s = {
        requires = [ "k3s-config.service" ];
        after = [ "k3s-config.service" ];
      };

      systemd.services.k3s-config = {
        description = "Decrypt k3s's config file with the SSH host key";
        serviceConfig = {
          Type = "oneshot";
          # Keeps the RuntimeDirectory, and the file, while k3s runs
          RemainAfterExit = true;
          RuntimeDirectory = "k3s-config";
          RuntimeDirectoryMode = "0700";
          UMask = "0077";
          ExecStart = lib.escapeShellArgs [
            (lib.getExe pkgs.age)
            "--decrypt"
            "--identity"
            "/etc/ssh/ssh_host_ed25519_key"
            "--output"
            configFile
            "${cfg.configAgeFile}"
          ];
        };
      };
    })
  ];
}
