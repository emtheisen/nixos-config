{ config, pkgs, lib, ... }:

{
  security.polkit.enable = true;
  security.sudo = {
    enable = true;
    wheelNeedsPassword = true;
  };

  users.users.etheisen = {
    description = "Erik Theisen";
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "networkmanager"
      "video"
      "render"
      "dialout"
      "docker"
      "wireshark"
    ];
    packages = with pkgs; [
      fzf
      tree
      rustup
    ];
    openssh.authorizedKeys.keys = [ ];
  };

  # Optional: Uncomment only if you still need the bootstrap user
  # users.users.nixos = {
  #   isNormalUser = true;
  #   extraGroups = [ "wheel" "networkmanager" "video" "render" ];
  # };
}
