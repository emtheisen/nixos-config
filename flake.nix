{
  description = "Erik's Modular NixOS system configuration for Raspberry Pi 5 boards";

  inputs = {
    nixos-raspberrypi = {
      url = "github:nvmd/nixos-raspberrypi/main";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixos-raspberrypi/nixpkgs";
    };
    impermanence = {
      url = "github:nix-community/impermanence";
      inputs.nixpkgs.follows = "";
      inputs.home-manager.follows = "";
    };
  };

  outputs =
    {
      self,
      nixos-raspberrypi,
      treefmt-nix,
      ...
    }@inputs:
    let
      nixpkgs = nixos-raspberrypi.inputs.nixpkgs;
      allSystems = nixpkgs.lib.systems.flakeExposed;
      forSystems = systems: f: nixpkgs.lib.genAttrs systems f;

      treefmtEval = forSystems allSystems (
        system: treefmt-nix.lib.evalModule nixpkgs.legacyPackages.${system} ./treefmt.nix
      );

      mkRpiHost =
        {
          hostName,
          hostPath,
          hostSpec,
        }:
        nixos-raspberrypi.lib.nixosSystemFull {
          specialArgs = inputs // {
            inherit nixpkgs hostSpec;
          };
          modules = [
            { networking.hostName = hostName; }
            hostPath
          ];
        };
    in
    {
      formatter = forSystems allSystems (system: treefmtEval.${system}.config.build.wrapper);

      checks = forSystems allSystems (system: {
        formatting = treefmtEval.${system}.config.build.check self;
      });

      devShells = forSystems allSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            nativeBuildInputs = with pkgs; [
              nix-output-monitor
            ];
          };
        }
      );

      nixosConfigurations = {
        capybara = mkRpiHost {
          hostName = "capybara";
          hostPath = ./hosts/capybara;
          hostSpec = {
            username = "etheisen";
            fullName = "Erik Theisen";
            users = [
              "etheisen"
            ];
            sshUsers = [ "etheisen" ];
            flakeDir = "/home/etheisen/Projects/nixos/nixos-config";
            timeZone = "America/New_York";
            luksUuid = "6f46999f-1de7-4a70-863e-2b3a1ac2d323";
            swapDevice = "/dev/vg/swap";
          };
        };
      };
    };
}
