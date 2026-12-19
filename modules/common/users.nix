{ pkgs, ... }:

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

  users.users.etheisen = {
    description = "Erik Theisen";
    isNormalUser = true;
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
      tree
      rustup
    ];
    hashedPasswordFile = "/persist/passwords/etheisen";
    openssh.authorizedKeys.keys = [ ];
  };
}
