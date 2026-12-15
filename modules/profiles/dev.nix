{ config, pkgs, lib, ... }:

{
  virtualisation.docker.enable = true;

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
    nodejs_latest
    postgresql
    docker
    docker-compose
    ripgrep
    fd
    fastfetch
    nmap
    wireshark
    nixd
    nixfmt
  ];
}

