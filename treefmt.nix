_:

{
  projectRootFile = "flake.nix";

  programs = {
    deadnix = {
      enable = true;
      priority = 1;
    };
    statix = {
      enable = true;
      priority = 2;
    };
    nixfmt = {
      enable = true;
      priority = 3;
    };
    mdformat.enable = true;
  };

  settings.global.excludes = [
    "flake.lock"
  ];
}
