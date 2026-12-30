{
  config,
  lib,
  pkgs,
  hostSpec,
  ...
}:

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

        # RTC battery charging
        rtc_bbat_vchg = {
          enable = true;
          value = 3100000;
        };

        # PCIe Gen 3.0
        pciex1 = {
          enable = true;
          value = "on";
        };
        pciex1_gen = {
          enable = true;
          value = "3";
        };

        # Hardware buses (SPI0 & I2C1 on 40-pin header)
        spi = {
          enable = true;
          value = "on";
        };
        i2c_arm = {
          enable = true;
          value = "on";
        };
      };
    };
  };

  hardware.wirelessRegulatoryDatabase = true;
  boot.extraModprobeConfig = ''
    options cfg80211 ieee80211_regdom="US"
  '';

  # Disable buggy UAS / U1 power-state resets on Sabrent RTL9220 USB-NVMe enclosure (0bda:9220)
  boot.kernelParams = [
    "usb-storage.quirks=0bda:9220:u"
  ];

  # Hardware watchdog recovery if the kernel deadlocks
  systemd.settings.Manager = {
    RuntimeWatchdogSec = "60s";
    RebootWatchdogSec = "2min";
  };

  # Enable I2C (`i2c-dev` kernel module, `i2c` group/udev rules, and `i2c-tools`)
  hardware.i2c.enable = true;

  # Create `gpio` & `spi` groups for non-root hardware access
  users.groups.gpio = { };
  users.groups.spi = { };

  users.users = lib.genAttrs (hostSpec.devUsers or [ hostSpec.username ]) (_: {
    extraGroups = [
      "dialout"
      "gpio"
      "spi"
      "i2c"
    ];
  });

  # Hide internal GPT partitions & set permissions on GPIO / SPI character devices
  services.udev.extraRules = ''
    ENV{ID_PART_ENTRY_SCHEME}=="gpt", \
      ENV{ID_PART_ENTRY_FLAGS}=="0x1", \
      ENV{UDISKS_IGNORE}="1"

    SUBSYSTEM=="gpio", KERNEL=="gpiochip*", GROUP="gpio", MODE="0660"
    SUBSYSTEM=="spidev", KERNEL=="spidev*", GROUP="spi", MODE="0660"
    SUBSYSTEM=="misc", KERNEL=="vcio*", GROUP="video", MODE="0660"
  '';

  # Pi 5 V3D/VC4 Hardware Acceleration
  hardware.graphics.enable = true;

  # Raspberry Pi 5 BCM2712 vc4-hdmi IEC958 framing fix (active when PipeWire is enabled)
  services.pipewire.wireplumber.extraConfig."50-vc4-hdmi-fix" =
    lib.mkIf config.services.pipewire.enable
      {
        "monitor.alsa.rules" = [
          {
            matches = [
              { "node.name" = "~alsa_output.platform-107c70.*"; }
            ];
            actions.update-props = {
              "api.alsa.disable-iec958" = true;
              "audio.format" = "S16LE";
              "audio.rate" = 48000;
              "audio.channels" = 2;
            };
          }
        ];
      };

  # Raspberry Pi firmware tools (`vcgencmd`, `rpi-eeprom-config`) & RP1 GPIO CLI
  environment.systemPackages = with pkgs; [
    raspberrypi-eeprom
    libgpiod
  ];
}
