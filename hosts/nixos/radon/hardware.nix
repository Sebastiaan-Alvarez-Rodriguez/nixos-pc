{ lib, modulesPath, ... }: {
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [ "nvme" "xhci_pci" "ahci" "usbhid" "usb_storage" "sd_mod" ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-amd" ];
  boot.extraModulePackages = [ ];

  fileSystems."/" = {
    device = "/dev/disk/by-label/radon-main";
    fsType = "ext4";
  };

  boot.initrd.luks.devices."luks-f2d9c3a6-b926-46bd-bf78-a6322ae78eb2".device = "/dev/disk/by-uuid/f2d9c3a6-b926-46bd-bf78-a6322ae78eb2";

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/C6BC-B33C";
    fsType = "vfat";
    options = [ "fmask=0022" "dmask=0022" ];
  };

  swapDevices = [ ];

  my.hardware.firmware = {
    enable = true;
    cpu-flavor = "amd";
  };
  my.hardware.graphics.amd = {
    enable = true;
    enable-kernelmodule = true;
    enable-opencl = true;
    enable-rocm = true;
    enable-vaapi = false;
  };
  my.hardware.networking = {
    enable = true;
    ui.enable = true;
    hostname = "radon";
    block-trackers = true;
  };
  my.hardware.sound.pipewire.enable = true;
}
