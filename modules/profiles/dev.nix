{ config, pkgs, lib, ... }:

{
  virtualisation.docker.enable = true;

  programs.wireshark = {
    enable = true;
    package = pkgs.wireshark;
  };

  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };

  environment.systemPackages = with pkgs; [
    neovim
    helix
    zed-editor
    vscode
    gcc
    gdb
    nodejs
    postgresql
    ripgrep
    fd
    fastfetch
    nmap
    nixd
    nixfmt
  ];
}
