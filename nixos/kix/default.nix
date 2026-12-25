# Configuration for my main home desktop, Kix
{
  inputs,
  outputs,
  lib,
  config,
  pkgs,
  ...
}: {
  imports = [
    # Various hardware tweaks
    inputs.hardware.nixosModules.common-cpu-intel
    inputs.hardware.nixosModules.common-pc-ssd

    # Import the generated hardware configuration
    # Filesystem, initd, etc.
    ./hardware.nix
  ];

  services.displayManager.sddm = {
    wayland.enable = true;
  };

  # Setup NVIDIA drivers
  services.xserver.videoDrivers = ["nvidia"];
  hardware.nvidia = {
    modesetting.enable = true;
    open = true;
  };

  # Custom boot settings
  boot = {
    # Enable IOMMU for libvirt and isolate the gpu we'll pass through
    kernelParams = [
      "intel_iommu=on"
      "iommu=pt"
      "pci=routeirq" # Force IRQ rerouting
    ];

    # VFIO kernel modules
    initrd.kernelModules = [
      "vfio_pci"
      "vfio"
      "vfio_iommu_type1"
    ];

    # /dev/sg* for the FireWire film scanner; nothing autoloads sg
    kernelModules = ["sg"];

    # These must be baked into the initrd image, kernel params pick them up too late because nvidia
    # Add Quadro and its audio. The FireWire card (film scanner) is left to Linux;
    # use scanner-to-windows.sh to hand it to the VM.
    extraModprobeConfig = ''
      softdep nvidia pre: vfio-pci
      options vfio_iommu_type1 allow_unsafe_interrupts=1
      options vfio-pci ids=10de:1c31,10de:10f1
    '';
  };

  # allow 8081 for local web dev
  networking.firewall = {
    allowedTCPPorts = [8081];
  };

  # Virtualization
  virtualisation = {
    spiceUSBRedirection.enable = true;
    libvirtd = {
      enable = true;
      qemu = {
        package = pkgs.qemu_kvm;
        runAsRoot = true;
        swtpm.enable = true;
        vhostUserPackages = [pkgs.virtiofsd];
      };
    };
  };
  programs.virt-manager.enable = true;

  # QMK keyboard firmware tools
  hardware.keyboard.qmk.enable = true;
  services.udev.packages = with pkgs; [via];

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.05"; # Did you read the comment?
}
