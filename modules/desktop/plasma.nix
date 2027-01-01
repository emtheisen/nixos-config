{ pkgs, nixpkgs-channel, ... }:

let
  channelPkgs = import nixpkgs-channel {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };
in
{
  i18n.defaultLocale = "en_US.UTF-8";
  console.useXkbConfig = true;

  services.xserver = {
    enable = true;
    xkb.layout = "us";
  };

  # Enables Plasma 6, libinput, XDG portals, and plasma-nm automatically
  services.desktopManager.plasma6.enable = true;
  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
  };

  # Network printing (CUPS + native IPP Everywhere / AirPrint)
  services.printing = {
    enable = true;
    browsed.enable = false;
  };

  # Run Electron/Chromium apps natively on Wayland
  # Allow Plasma to read file URLs (temperature for example)
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    ELECTRON_OZONE_PLATFORM_HINT = "auto";
    QML_XHR_ALLOW_FILE_READ = "1";
  };

  # Ensure KWallet auto-unlocks on SDDM login
  security.pam.services.sddm.kwallet = {
    enable = true;
    forceRun = true;
  };

  # Audio (PipeWire)
  security.rtkit.enable = true;
  services.pulseaudio.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  environment.etc."mpv/mpv.conf".text = ''
    vo=gpu-next
    gpu-context=wayland
    hwdec=auto-safe
  '';

  programs.firefox = {
    enable = true;
    preferences = {
      "media.ffmpeg.vaapi.enabled" = true;
      "gfx.webrender.all" = true;
    };
    package = pkgs.firefox-bin;
  };

  programs.thunderbird = {
    enable = true;
    package = channelPkgs.thunderbird;
    preferences = {
      "mail.openpgp.allow_external_gnupg" = true;
    };
  };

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
        iosevka
        iosevka-term
        iosevka-term-slab
        jetbrains-mono
        fira-code
        symbols-only
      ]);

    fontconfig.defaultFonts = {
      monospace = [ "JetBrainsMono Nerd Font" ];
    };
  };

  environment.systemPackages =
    (with pkgs; [
      kdiskmark
      keepassxc
      nextcloud-client
      haruna
      pavucontrol
      pamixer
      alsa-utils
      (mpv.override { scripts = [ mpvScripts.mpris ]; })
      mesa-demos
      vulkan-tools
      wl-clipboard
      gimp
      vlc
      audacity
      gparted
      popsicle
    ])
    ++ [
      channelPkgs.libreoffice-qt
      channelPkgs.element-desktop
      channelPkgs.iamb
    ];
}
