{ config, pkgs, lib, ... }:

{
  i18n.defaultLocale = "en_US.UTF-8";
  console.useXkbConfig = true;

  services.xserver = {
    enable = true;
    xkb.layout = "us";
    xkb.options = "ctrl:swapcaps";
  };

  services.desktopManager.plasma6.enable = true;
  services.displayManager.sddm.enable = true;
  services.libinput.enable = true;
  services.printing.enable = true;

  # KWallet & Desktop Portals
  security.pam.services.sddm.kwallet = {
    enable = true;
    forceRun = true;
  };
  services.dbus.packages = with pkgs.kdePackages; [ kwallet ];
  xdg.portal = {
    enable = true;
    extraPortals = with pkgs.kdePackages; [ kwallet ];
  };

  # Audio (PipeWire)
  security.rtkit.enable = true;
  services.pulseaudio.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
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

  environment.systemPackages = with pkgs; [
    kdiskmark
    networkmanagerapplet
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
    #libreoffice-qt
    gimp
    vlc
    audacity
    kitty
    gparted
  ];
}

