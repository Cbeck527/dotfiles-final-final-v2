{ modulesPath, ... }:
let
  # Both NVMe second partitions belong to one Btrfs filesystem, created
  # with mkfs.btrfs -L nemo -d raid1 -m raid1.
  subvolume = name: {
    device = "/dev/disk/by-label/nemo";
    fsType = "btrfs";
    options = [
      "subvol=@${name}"
      "compress=zstd"
    ];
  };
  esp = label: {
    device = "/dev/disk/by-label/${label}";
    fsType = "vfat";
    options = [
      "umask=0077"
      "nofail"
    ];
  };
in
{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "ahci"
    # Linux 6.18 handles the AMD 600 series controller here. The 7.4
    # installer also detects xhci_pci_prom21, which 6.18 doesn't ship.
    "xhci_pci"
    "usb_storage"
    "usbhid"
    "sr_mod"
  ];
  boot.kernelModules = [ "kvm-amd" ];
  hardware.cpu.amd.updateMicrocode = true;

  fileSystems = {
    "/" = subvolume "root";
    "/nix" = subvolume "nix";
    "/home" = subvolume "home";
    "/var" = subvolume "var";
    "/boot" = esp "NEMO_EFI_A";
    "/boot2" = esp "NEMO_EFI_B";
  };
}
