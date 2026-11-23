# Host-specific configuration for the laptop "laptop".
# Shared system config lives in ../../common/configuration.nix and is
# composed in by mkHost in flake.nix.
{...}: {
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

  # The headphone jack is physically damaged: its jack-sense line is stuck
  # "plugged in", so the Realtek ALC245 auto-mutes the internal speaker and
  # routes audio to the (broken) jack — no sound in Linux. Re-tag the
  # headphone pin (0x21) as "not connected" (0x411111f0) and reconfigure the
  # codec so it keeps the speaker enabled. The codec is selected by its known
  # stock HP pin value (0x03211020) so this is robust to card renumbering.
  systemd.services.fix-alc245-speaker = {
    description = "Disable phantom headphone jack on ALC245 (broken jack)";
    wantedBy = ["multi-user.target"];
    after = ["sound.target"];
    # Reconfiguring the live HDA codec tears down ALSA devices.  Restarting
    # this oneshot during `nixos-rebuild switch` can crash WirePlumber and
    # briefly freeze the desktop session.  Run it once per boot, but keep an
    # already-active instance untouched across configuration switches.
    restartIfChanged = false;
    stopIfChanged = false;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      for cfg in /sys/class/sound/hwC*D*/init_pin_configs; do
        hw=$(dirname "$cfg")
        if grep -q '0x21 0x03211020' "$hw/init_pin_configs" 2>/dev/null; then
          echo "0x21 0x411111f0" > "$hw/user_pin_configs"
          echo 1 > "$hw/reconfig"
        fi
      done
    '';
  };
}
