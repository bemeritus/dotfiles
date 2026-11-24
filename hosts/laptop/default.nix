# Host-specific configuration for the laptop "laptop".
# Shared system config lives in ../../common/configuration.nix and is
# composed in by mkHost in flake.nix.
{pkgs, ...}: {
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

  # Assumes an Intel GPU like the desktop. If this laptop has AMD, drop
  # the i915 line (and set the right videoDrivers in common if needed).
  boot.kernelParams = [
    "i915.modeset=1"
    "boot.shell_on_fail"
  ];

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
