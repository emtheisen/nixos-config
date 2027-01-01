{
  config,
  lib,
  pkgs,
  nixpkgs-channel,
  hostSpec,
  ...
}:

let
  channelPkgs = import nixpkgs-channel {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };

  adminUsers = hostSpec.adminUsers or [ hostSpec.username ];
in
{
  # Locale & console keymap
  i18n.defaultLocale = "en_US.UTF-8";
  console.useXkbConfig = true;

  # Display manager & KDE Plasma 6 (Wayland)
  services.xserver = {
    enable = true;
    xkb.layout = "us";
  };

  services.desktopManager.plasma6.enable = true;
  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
  };

  # Auto-unlock KWallet on SDDM login
  security.pam.services.sddm.kwallet = {
    enable = true;
    forceRun = true;
  };

  # Run Electron/Chromium apps natively on Wayland
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    ELECTRON_OZONE_PLATFORM_HINT = "auto";
  };

  # Network printing (CUPS + native IPP Everywhere / AirPrint)
  services.printing = {
    enable = true;
    browsed.enable = false;
  };

  # Allow admin users to add/configure printers and manage CUPS queues without sudo
  users.users = lib.mkIf config.services.printing.enable (
    lib.genAttrs adminUsers (_: {
      extraGroups = [ "lpadmin" ];
    })
  );

  # Audio (PipeWire + WirePlumber)
  security.rtkit.enable = true;
  services.pulseaudio.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  # Hardware-accelerated Wayland video playback for mpv
  environment.etc."mpv/mpv.conf".text = ''
    vo=gpu-next
    gpu-context=wayland
    hwdec=auto-safe
  '';

  # Browsers & mail
  programs.firefox = {
    enable = true;
    package = pkgs.firefox-bin;
    preferences = {
      "media.ffmpeg.vaapi.enabled" = true;
      "gfx.webrender.all" = true;
    };
  };

  programs.thunderbird = {
    enable = true;
    package = channelPkgs.thunderbird;
    preferences = {
      "mail.openpgp.allow_external_gnupg" = true;
    };
  };

  # System fonts & Nerd Fonts (prebuilt binaries to avoid source builds)
  fonts = {
    packages =
      (with pkgs; [
        iosevka-bin
        (iosevka-bin.override { variant = "Aile"; })
        (iosevka-bin.override { variant = "Etoile"; })
        (iosevka-bin.override { variant = "Slab"; })
        (iosevka-bin.override { variant = "Curly"; })
        (iosevka-bin.override { variant = "CurlySlab"; })
      ])
      ++ (with pkgs.nerd-fonts; [
        fira-code
        iosevka
        iosevka-term
        iosevka-term-slab
        jetbrains-mono
        symbols-only
      ]);

    fontconfig.defaultFonts = {
      monospace = [ "JetBrainsMono Nerd Font" ];
    };
  };

  # Desktop applications & Wayland/graphics utilities
  environment.systemPackages =
    (with pkgs; [
      alsa-utils
      audacity
      gimp
      gparted
      haruna
      kdiskmark
      keepassxc
      mesa-demos
      (mpv.override { scripts = [ mpvScripts.mpris ]; })
      nextcloud-client
      pamixer
      pavucontrol
      popsicle
      vlc
      vulkan-tools
      wl-clipboard
    ])
    ++ (with channelPkgs; [
      element-desktop
      iamb
      libreoffice-qt
    ]);
}
