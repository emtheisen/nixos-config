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

  allUsers = hostSpec.users or [ hostSpec.username ];
  adminUsers = hostSpec.adminUsers or [ hostSpec.username ];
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
  }
  // lib.genAttrs allUsers (
    name:
    let
      isPrimary = name == hostSpec.username;
      isAdmin = builtins.elem name adminUsers;
    in
    mkUser name {
      fullName = if isPrimary then hostSpec.fullName else name;
      shell = if isPrimary then pkgs.fish else pkgs.bash;
      extraGroups = [
        "networkmanager"
        "video"
        "render"
      ]
      ++ lib.optionals isAdmin [
        "wheel"
      ];
      packages = lib.optionals isPrimary [
        pkgs.fzf
      ];
      authorizedKeys = [ ];
    }
  );
}
