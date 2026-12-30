{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.microvm-github-runners;
in
{
  imports = [ inputs.microvm-github-runners.nixosModules.default ];

  # Cloud Hypervisor is launched directly. The host does not need generic
  # microvm.nix VMs, QEMU bridge helpers or memory deduplication.
  microvm.host.enable = false;
  services.microvm-github-runners.guestModules = [ ./public-caches.nix ];

  assertions = [
    {
      assertion = !cfg.enable || cfg.backend == "cloud-hypervisor";
      message = "Public jobs require the isolated Cloud Hypervisor backend.";
    }
  ];

  systemd.services = lib.mkIf cfg.enable {
    # agenix installs the root-owned key at activation. Refuse an empty key.
    microvm-scaleset.serviceConfig.ExecStartPre = lib.mkBefore [
      "${pkgs.coreutils}/bin/test -s ${cfg.githubApp.privateKeyFile}"
    ];
  };
}
