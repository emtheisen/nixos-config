{
  pkgs,
  lib,
  nixpkgs-channel,
  ...
}:

let
  channelPkgs = import nixpkgs-channel {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };

  jupyterPython = pkgs.python3.withPackages (
    ps: with ps; [
      ps.jupyterlab
      ipykernel
      ipywidgets
      bash-kernel
      lupa
      numpy
      scipy
      matplotlib
      pandas
      sympy
    ]
  );

  webapp = import ./webapp.nix { inherit pkgs lib; };
  kernels = import ./kernels.nix {
    inherit
      pkgs
      lib
      channelPkgs
      jupyterPython
      ;
  };
  jupyterlab = import ./jupyterlab.nix {
    inherit pkgs jupyterPython;
    inherit (webapp) mkWebapp;
  };
  livebook = import ./livebook.nix {
    inherit pkgs lib;
    inherit (webapp) mkWebapp;
  };
in
{
  environment.sessionVariables = {
    JUPYTER_PATH = "/run/current-system/sw/share/jupyter";
    LIVEBOOK_OPEN = "true";
  };

  environment.systemPackages =
    kernels.packages
    ++ jupyterlab.packages
    ++ livebook.packages
    ++ [
      pkgs.kdotool
      pkgs.libnotify
      webapp.openNewBrowserWindow
    ];
}
