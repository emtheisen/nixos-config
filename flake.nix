{
  description = "Erik's Modular NixOS system configuration for Raspberry Pi and UEFI systems";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

    nixos-raspberrypi = {
      url = "github:nvmd/nixos-raspberrypi/main";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    impermanence = {
      url = "github:nix-community/impermanence";
      inputs.nixpkgs.follows = "";
      inputs.home-manager.follows = "";
    };
    wolfram-rpi = {
      url = "path:/persist/wolfram";
    };
  };

  nixConfig = {
    extra-substituters = [
      "https://nixos-raspberrypi.cachix.org"
    ];
    extra-trusted-public-keys = [
      "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
    ];
  };

  outputs =
    {
      self,
      nixpkgs,
      nixos-raspberrypi,
      treefmt-nix,
      wolfram-rpi,
      ...
    }@inputs:
    let
      allSystems = nixpkgs.lib.systems.flakeExposed;
      forSystems = systems: f: nixpkgs.lib.genAttrs systems f;

      treefmtEval = forSystems allSystems (
        system: treefmt-nix.lib.evalModule nixpkgs.legacyPackages.${system} ./treefmt.nix
      );

      mkHost =
        {
          hostPath,
          hostSpec,
          extraModules ? [ ],
        }:
        let
          isRpi = hostSpec.isRaspberryPi or true;
          hostNixpkgs = if isRpi then nixos-raspberrypi.inputs.nixpkgs else nixpkgs;
          builder = if isRpi then nixos-raspberrypi.lib.nixosSystemFull else hostNixpkgs.lib.nixosSystem;
        in
        builder {
          specialArgs = inputs // {
            nixpkgs = hostNixpkgs;
            inherit hostSpec;
          };
          modules = [
            { networking.hostName = hostSpec.hostName; }
            hostPath
          ]
          ++ extraModules;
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
              disko
              nixos-anywhere
            ];
          };
        }
      );

      nixosConfigurations = {
        capybara = mkHost {
          hostPath = ./hosts/capybara;
          extraModules = [
            wolfram-rpi.nixosModules.default
          ];
          hostSpec = {
            hostName = "capybara";
            isRaspberryPi = true;
            hasFirmwarePartition = true;
            username = "etheisen";
            fullName = "Erik Theisen";
            users = [ "etheisen" ];
            adminUsers = [ "etheisen" ];
            devUsers = [ "etheisen" ];
            sshUsers = [ "etheisen" ];
            flakeDir = "/home/etheisen/Projects/nixos/nixos-config";
            timeZone = "America/New_York";
            diskDevice = "/dev/nvme0n1";
            luksName = "luksroot";
            vgName = "vg";
            luksUuid = "6f46999f-1de7-4a70-863e-2b3a1ac2d323";
            firmwareUuid = "6E90-CBE7";
            espUuid = "6F7D-1CDC";
            swapSize = "16G";
            pageSize = 16384;
          };
        };

        capybara-usb = mkHost {
          hostPath = ./hosts/capybara;
          extraModules = [
            wolfram-rpi.nixosModules.default
          ];
          hostSpec = {
            hostName = "capybara-usb";
            isRaspberryPi = true;
            hasFirmwarePartition = true;
            username = "etheisen";
            fullName = "Erik Theisen";
            users = [ "etheisen" ];
            sshUsers = [ "etheisen" ];
            flakeDir = "/home/etheisen/Projects/nixos/nixos-config";
            timeZone = "America/New_York";
            diskDevice = "/dev/sda";
            swapSize = "8G";
            pageSize = 16384;
          };
        };

        # Example non-Raspberry Pi 5 UEFI host (x86_64 or aarch64 PC/NUC):
        # desktop = mkHost {
        #   hostPath = ./hosts/desktop;
        #   hostSpec = {
        #     hostName = "desktop";
        #     isRaspberryPi = false;
        #     hasFirmwarePartition = false;
        #     username = "etheisen";
        #     fullName = "Erik Theisen";
        #     users = [ "etheisen" ];
        #     sshUsers = [ "etheisen" ];
        #     flakeDir = "/home/etheisen/Projects/nixos/nixos-config";
        #     timeZone = "America/New_York";
        #     diskDevice = "/dev/nvme0n1";
        #     swapSize = "16G";
        #     pageSize = 4096;
        #   };
        # };
      };
    };
}
