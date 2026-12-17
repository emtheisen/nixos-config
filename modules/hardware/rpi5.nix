{ pkgs, ... }:

{
  hardware.raspberry-pi.config = {
    all = {
      options = {
        enable_uart = {
          enable = true;
          value = true;
        };
        uart_2ndstage = {
          enable = true;
          value = true;
        };
      };

      base-dt-params = {
        # Stage 0: Gentle cooling at 50°C
        fan_temp0 = {
          enable = true;
          value = 50000;
        };
        fan_temp0_hyst = {
          enable = true;
          value = 5000;
        };
        fan_temp0_speed = {
          enable = true;
          value = 75;
        };

        # Stage 1: Medium cooling at 60°C
        fan_temp1 = {
          enable = true;
          value = 60000;
        };
        fan_temp1_hyst = {
          enable = true;
          value = 5000;
        };
        fan_temp1_speed = {
          enable = true;
          value = 125;
        };

        # Stage 2: High cooling at 67.5°C
        fan_temp2 = {
          enable = true;
          value = 67500;
        };
        fan_temp2_hyst = {
          enable = true;
          value = 5000;
        };
        fan_temp2_speed = {
          enable = true;
          value = 175;
        };

        # Stage 3: Full speed at 75°C
        fan_temp3 = {
          enable = true;
          value = 75000;
        };
        fan_temp3_hyst = {
          enable = true;
          value = 5000;
        };
        fan_temp3_speed = {
          enable = true;
          value = 250;
        };

        # RTC battery charging & PCIe Gen 3.0
        rtc_bbat_vchg = {
          enable = true;
          value = 3100000;
        };
        pciex1 = {
          enable = true;
          value = "on";
        };
        pciex1_gen = {
          enable = true;
          value = "3";
        };
      };
    };
  };

  hardware.wirelessRegulatoryDatabase = true;
  boot.extraModprobeConfig = ''
    options cfg80211 ieee80211_regdom="US"
  '';

  # Create `gpio` group & allow non-root access to /dev/gpiochip*
  users.groups.gpio = { };

  # Hide internal GPT partitions & set permissions on GPIO character devices
  services.udev.extraRules = ''
    ENV{ID_PART_ENTRY_SCHEME}=="gpt", \
      ENV{ID_PART_ENTRY_FLAGS}=="0x1", \
      ENV{UDISKS_IGNORE}="1"

    SUBSYSTEM=="gpio", KERNEL=="gpiochip*", GROUP="gpio", MODE="0660"
  '';

  # Pi 5 V3D/VC4 Hardware Acceleration
  hardware.graphics.enable = true;

  # Modern Linux GPIO CLI utilities & C library (RP1 compatible)
  environment.systemPackages = with pkgs; [
    libgpiod
  ];
}
