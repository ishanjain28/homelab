{ modulesPath, lib, ... }: {
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];
  boot.initrd.availableKernelModules = [
    "ata_piix"
    "uhci_hcd"
    "virtio_pci"
    "sr_mod"
    "virtio_blk"
  ];
  swapDevices = [
    {
      device = "/swapfile";
      size = 2048;
    }
  ];
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
