{ config, lib, pkgs, ... }:

{
  # Nix Build Tuning, Store Optimization & Automatic Garbage Collection
  nix = {
    settings = {
      extra-substituters = [
        "https://nixos-raspberrypi.cachix.org"
      ];
      extra-trusted-public-keys = [
        "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
      ];
      experimental-features = [ "nix-command" "flakes" ];
      auto-optimise-store = true;
      max-jobs = 2; # Prevents heavy derivations from exhausting RAM
      cores = 4;    # Change to 4 if you have an 8GB or 16GB Pi 5
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
  };
 
  # Enable bluetooth
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      Policy = {
        AutoEnable = true;
      };
    };
  };

  # ZRAM + NVMe Swapfile Tiering
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
    priority = 100;
  };
  swapDevices = [
    {
      device = "/.swapvol/swapfile";
      size = 16384; 
      priority = 3; 
    }
    {
      device = "/dev/vg/swap";
      priority = 2;
    }
  ];
  boot.resumeDevice = "/dev/vg/swap";  # "hibernation" swap

  networking = {
    useNetworkd = false;
    useDHCP = false;
    networkmanager = {
      enable = true;
      wifi.backend = "iwd";
    };
    wireless.enable = false;
    wireless.iwd = {
      enable = true;
      settings = {
        Network = {
          EnableIPv6 = true;
          RoutePriorityOffset = 300;
        };
        Settings.AutoConnect = true;
      };
    };
  };

  # Turn off systemd-networkd so it doesn't conflict with NetworkManager
  systemd.network.enable = false;

  # Internationalisation properties
  i18n.defaultLocale = "en_US.UTF-8";
  console.useXkbConfig = true; 

  # Autoscrub the btrfs filesystem
  services.btrfs.autoScrub = {
    enable = true;
    interval = "weekly";
    fileSystems = [ "/" ];
  };

  # Enable the X11 windowing system
  services.xserver = {
    enable = true;
    xkb.layout = "us";
    xkb.options = "ctrl:swapcaps";
  };

  # Desktop Environment & Display Manager
  services.desktopManager.plasma6.enable = true;
  services.displayManager.sddm.enable = true;

  # Force SDDM to properly register and auto-unlock KWallet on login
  security.pam.services.sddm.kwallet = {
    enable = true;
    forceRun = true; 
  };

  # Link Plasma 6's KWallet into the system-wide D-Bus service registry
  services.dbus.packages = with pkgs.kdePackages; [ kwallet ];

  # Explicitly register the desktop portals for Plasma 6
  xdg.portal = {
    enable = true;
    extraPortals = with pkgs.kdePackages; [ kwallet ];
  };

  # System-wide mpv hardware HEVC decoding on Wayland
  environment.etc."mpv/mpv.conf".text = ''
    vo=gpu-next
    gpu-context=wayland
    hwdec=auto-safe
  '';

  # Enable CUPS to print documents
  services.printing.enable = true;

  # Enable RealtimeKit for low-latency audio scheduling
  security.rtkit.enable = true;

  # Disable standalone PulseAudio when using PipeWire's pulse emulation
  services.pulseaudio.enable = false;

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # Hardware Graphics & Video Acceleration (V3D + V4L2/VA-API bridge)
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      mesa
      libva-vdpau-driver
      libvdpau-va-gl
    ];
  };

  # Enable touchpad support
  services.libinput.enable = true;

  # OpenSSH Configurations
  services.openssh = {
    enable = true;
    settings = {
      X11Forwarding = true;
      PasswordAuthentication = false; 
    };
    openFirewall = true;
  };

  # User Account Definition
  users.users.etheisen = {
    description = "Erik Theisen";
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" "video" "render" "dialout" "docker" ];
    packages = with pkgs; [
      fzf
      tree
      rustup
    ];
    openssh.authorizedKeys.keys = [ ];
  };

  # List packages installed in system profile
  environment.systemPackages = with pkgs; [
    kdiskmark
    cryptsetup            
    lvm2_vdo              
    timeshift
    networkmanagerapplet  
    cachix                
    keepassxc		  
    nextcloud-client      
    haruna                
    pavucontrol           
    pamixer               
    alsa-utils            
    e2fsprogs             
    (mpv.override { scripts = [ mpvScripts.mpris ]; })
    pciutils              
    mesa-demos            
    vulkan-tools
    btop                  
    wl-clipboard          
    file
    vim
    neovim
    helix
    curl
    wget
    git
    libreoffice
    gimp
    vlc
    audacity
    gcc
    gdb
    kitty
    parted
    gparted
    fastfetch
    rsync
    nmap
    wireshark
    postgresql
    duplicity
    kdePackages.discover
    ripgrep
    fd
    nodejs_latest
    zed-editor
    vscode
    docker
    docker-compose
    nixd
    nixfmt
    nix-ld
  ];

  # Dynamic Linker for unpatched binaries
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      libsecret
      glib
    ];
  };

  # Unfree Package Configurations
  nixpkgs.config.allowUnfree = true;

  # Firefox Configurations
  programs.firefox = {
    enable = true;
    preferences = {
      "media.ffmpeg.vaapi.enabled" = true;
      "gfx.webrender.all" = true;
    };
    package = pkgs.firefox-bin;
  };

  # GnuPG Agent Support
  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };

  # Docker daemon integration
  virtualisation.docker.enable = true;

  # System state compatibility release label
  system.stateVersion = "26.05";
}

