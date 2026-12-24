{ pkgs, ... }:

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
  services.printing.enable = true;

  # Ensure KWallet auto-unlocks on SDDM login
  security.pam.services.sddm.kwallet = {
    enable = true;
    forceRun = true;
  };

  # Audio (PipeWire + WirePlumber with Raspberry Pi 5 vc4-hdmi IEC958 fix)
  security.rtkit.enable = true;
  services.pulseaudio.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;

    wireplumber.extraConfig."50-vc4-hdmi-fix" = {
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

  fonts = {
    packages = with pkgs.nerd-fonts; [
      jetbrains-mono
      fira-code
      symbols-only
    ];

    fontconfig.defaultFonts = {
      monospace = [ "JetBrainsMono Nerd Font" ];
    };
  };

  environment.systemPackages = with pkgs; [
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
    libreoffice-qt
    gimp
    vlc
    audacity
    gparted
  ];
}
