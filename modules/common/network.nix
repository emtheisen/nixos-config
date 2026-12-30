{
  config,
  pkgs,
  lib,
  hostSpec,
  ...
}:

let
  usersWithKeys = lib.attrNames (
    lib.filterAttrs (
      _: u: u.isNormalUser && (u.openssh.authorizedKeys.keys or [ ]) != [ ]
    ) config.users.users
  );
in
{
  networking = {
    networkmanager = {
      enable = true;
      wifi.backend = "iwd";
    };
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

  # mDNS / DNS-SD discovery for networked printers (AirPrint / IPP Everywhere) & .local hosts
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings.Policy.AutoEnable = true;
  };

  services.openssh = {
    enable = true;
    openFirewall = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      X11Forwarding = false;
      AllowUsers = lib.unique ((hostSpec.sshUsers or [ ]) ++ usersWithKeys);
    };
  };

  environment.systemPackages = with pkgs; [
    uucp
    iproute2
    inetutils
    (lib.hiPrio net-tools)
    mtr
    tcpdump
    dnsutils
    ethtool
    nmap
  ];
}
