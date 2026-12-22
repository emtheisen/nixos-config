{
  lib,
  pkgs,
  hostSpec,
  ...
}:

let
  mkUser =
    name:
    {
      fullName ? name,
      shell ? pkgs.bash,
      extraGroups ? [ ],
      packages ? [ ],
      authorizedKeys ? [ ],
    }:
    {
      description = fullName;
      isNormalUser = true;
      inherit shell extraGroups packages;
      hashedPasswordFile = "/persist/passwords/${name}";
      openssh.authorizedKeys.keys = authorizedKeys;
    };

  extraUsers = lib.remove hostSpec.username (hostSpec.users or [ ]);
in
{
  security.polkit.enable = true;
  security.sudo = {
    enable = true;
    wheelNeedsPassword = true;
  };

  # Allow @wheel users to use POSIX.4 real-time scheduling & memory locking
  security.pam.loginLimits = [
    {
      domain = "@wheel";
      item = "rtprio";
      type = "-";
      value = "95";
    }
    {
      domain = "@wheel";
      item = "memlock";
      type = "-";
      value = "unlimited";
    }
  ];

  users.defaultUserShell = pkgs.bash;
  users.mutableUsers = false;

  users.users = {
    root.hashedPasswordFile = "/persist/passwords/root";

    ${hostSpec.username} = mkUser hostSpec.username {
      inherit (hostSpec) fullName;
      shell = pkgs.fish;
      extraGroups = [
        "wheel"
        "networkmanager"
        "video"
        "render"
        "dialout"
        "gpio"
        "spi"
        "i2c"
        "docker"
        "wireshark"
      ];
      packages = with pkgs; [
        fzf
        rustup
      ];
      authorizedKeys = [ ];
    };
  }
  // lib.genAttrs extraUsers (
    name:
    mkUser name {
      extraGroups = [
        "networkmanager"
        "video"
        "render"
      ];
    }
  );
}
