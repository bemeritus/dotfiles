# Host-specific configuration for the laptop "laptop".
# Shared system config lives in ../../common/configuration.nix and is
# composed in by mkHost in flake.nix.
{
  config,
  pkgs,
  ...
}: {
  imports = [
    # Result of the hardware scan for THIS laptop.
    # Generate it on the laptop and overwrite the placeholder:
    #   sudo nixos-generate-config --show-hardware-config \
    #     > hosts/laptop/hardware-configuration.nix
    ./hardware-configuration.nix
  ];

  networking.hostName = "laptop";

  # Bootloader. This laptop dual-boots Windows, so use GRUB with
  # os-prober (same as hosts/bemeritus and the machine's current setup) —
  # os-prober detects the Windows install and keeps it in the boot menu.
  boot.loader = {
    systemd-boot.enable = false;
    efi.canTouchEfiVariables = true;
    grub = {
      enable = true;
      devices = ["nodev"];
      efiSupport = true;
      useOSProber = true;
    };
  };

  boot.kernelParams = [
    "i915.modeset=1"
    "boot.shell_on_fail"
  ];

  # HP Victus 15-fa0xxx: Intel Alder Lake iGPU (00:02.0) + NVIDIA
  # GTX 1650 Mobile (01:00.0). PRIME offload: the desktop runs on Intel,
  # the NVIDIA card powers off when idle and is used only on request:
  #   nvidia-offload <program>        (Steam: nvidia-offload %command%)
  services.xserver.videoDrivers = ["modesetting" "nvidia"];
  hardware.nvidia = {
    modesetting.enable = true;
    open = true; # Turing (GTX 16xx) is supported by the open kernel module
    package = config.boot.kernelPackages.nvidiaPackages.stable;
    nvidiaSettings = true;
    powerManagement.enable = true;
    powerManagement.finegrained = true;
    prime = {
      offload.enable = true;
      offload.enableOffloadCmd = true;
      intelBusId = "PCI:0:2:0";
      nvidiaBusId = "PCI:1:0:0";
    };
  };

  # Expose the NVIDIA GPU to containers via CDI:
  #   docker run --rm --device nvidia.com/gpu=all ubuntu nvidia-smi
  hardware.nvidia-container-toolkit.enable = true;

  # VA-API video decoding on the Intel iGPU (browsers, mpv).
  hardware.graphics.extraPackages = with pkgs; [
    intel-media-driver
    libva-vdpau-driver
    vulkan-loader
  ];

  # The MediaTek MT7922 Bluetooth (USB 13d3:3567) firmware crashed into a
  # reset loop on 2026-11-24. USB autosuspend is the usual trigger on this chip.
  boot.extraModprobeConfig = ''
    options btusb enable_autosuspend=0
  '';

  # Laptop niceties.
  services.libinput.enable = true; # touchpad
  # GNOME already pulls in power-profiles-daemon for battery management.
  # Do NOT also enable services.tlp — the two conflict.

  # A broken plug is stuck in the 3.5 mm jack, so the ALC245 codec always
  # reports headphones as connected. Disable its hardware auto-mute to keep
  # the built-in speakers usable. Remove this service after repairing the jack.
  systemd.services.disable-headphone-auto-mute = {
    description = "Keep speakers enabled despite the stuck headphone jack";
    wantedBy = ["multi-user.target"];
    after = ["sound.target"];
    wants = ["sound.target"];
    serviceConfig = {
      Type = "oneshot";
      Restart = "on-failure";
      RestartSec = 2;
    };
    script = ''
      # sound.target can be reached before the SOF card is registered. Wait for
      # ALSA to expose it instead of failing permanently during early boot.
      for attempt in $(seq 1 30); do
        if ${pkgs.alsa-utils}/bin/amixer -c sofhdadsp info >/dev/null 2>&1; then
          break
        fi
        sleep 1
      done

      ${pkgs.alsa-utils}/bin/amixer -c sofhdadsp set 'Auto-Mute Mode' Disabled
      ${pkgs.alsa-utils}/bin/amixer -c sofhdadsp set Speaker unmute
    '';
  };

  # Start the service above the moment the SOF card has finished creating its
  # mixer controls, instead of guessing from sound.target. At boot the
  # service used to run ~2 s before the card existed ("Invalid card number
  # 'sofhdadsp'") and Auto-Mute stayed enabled, silencing the speakers.
  services.udev.extraRules = ''
    ACTION=="change", SUBSYSTEM=="sound", KERNEL=="card*", ATTR{id}=="sofhdadsp", ENV{SOUND_INITIALIZED}=="1", TAG+="systemd", ENV{SYSTEMD_WANTS}+="disable-headphone-auto-mute.service"
  '';

  # Do not reconfigure the ALC245 codec through /sys/.../reconfig here.
  # On this laptop that operation blocks in the kernel and crashes
  # WirePlumber during activation.  Any jack override needs to be applied
  # through a boot-time firmware/kernel quirk instead.
}
