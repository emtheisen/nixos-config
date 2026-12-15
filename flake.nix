{
  description = "Erik's Modular NixOS system configuration for Raspberry Pi 5 boards";

  inputs = {
    nixos-raspberrypi = {
      url = "github:nvmd/nixos-raspberrypi/main";
    };
  };

  outputs = { self, nixos-raspberrypi, ... }@inputs:
    let
      nixpkgs = nixos-raspberrypi.inputs.nixpkgs;
      allSystems = nixpkgs.lib.systems.flakeExposed;
      forSystems = systems: f: nixpkgs.lib.genAttrs systems (system: f system);
    in {
      devShells = forSystems allSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in {
          default = pkgs.mkShell {
            nativeBuildInputs = with pkgs; [
              nix-output-monitor
            ];
          };
        });

      nixosConfigurations = {
        capybara = nixos-raspberrypi.lib.nixosSystemFull {
          specialArgs = inputs // { inherit nixpkgs; };
          modules = [
            ./hosts/capybara
          ];
        };
      };
    };
}
