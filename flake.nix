{
  description = "Erik's Modular NixOS system configuration for Raspberry Pi 5 boards";

  nixConfig = {
    extra-substituters = [ "https://nixos-raspberrypi.cachix.org" ];
    extra-trusted-public-keys = [ "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI=" ];
    connect-timeout = 5;
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixos-raspberrypi.url = "github:nvmd/nixos-raspberrypi/main";
    nixos-images = {
      url = "github:nvmd/nixos-images/sdimage-installer";
      inputs.nixos-stable.follows = "nixpkgs";
      inputs.nixos-unstable.follows = "nixpkgs";
    };
    flake-compat.url = "github:NixOS/flake-compat";
  };

  outputs = { self, nixpkgs, nixos-raspberrypi, ... }@inputs:
    let
      allSystems = nixpkgs.lib.systems.flakeExposed;
      forSystems = systems: f: nixpkgs.lib.genAttrs systems (system: f system);       
    in {
      devShells = forSystems allSystems (system: let
        pkgs = nixpkgs.legacyPackages.${system};
      in {
        default = pkgs.mkShell {
          nativeBuildInputs = with pkgs; [
            nixd
            nixpkgs-fmt
            nix-output-monitor
            gh
          ];
        };
      });

      nixosConfigurations = {
        capybara = nixos-raspberrypi.lib.nixosSystemFull {
          specialArgs = inputs;
          modules = [
            ./hosts/capybara
          ];
        };
      };
    };
}

