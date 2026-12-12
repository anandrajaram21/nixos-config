# Scope: Flake entry point | Wires hosts: mercury (nix-darwin), saturn (NixOS)
{
  description = "Modular multi-host Nix config with flakes and Home Manager";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    wp-fast = {
      url = "github:anandrajaram21/wp-fast";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      disko,
      sops-nix,
      nix-darwin,
      ...
    }@inputs:
    let
      homeManager = {
        home-manager.useGlobalPkgs = true;
        home-manager.useUserPackages = true;
        home-manager.backupFileExtension = "hm-backup";
      };
      common = [
        ./owner.nix
        homeManager
      ];
      mkNixos =
        name:
        nixpkgs.lib.nixosSystem {
          specialArgs = { inherit inputs; };
          modules = [
            disko.nixosModules.disko
            sops-nix.nixosModules.sops
            home-manager.nixosModules.home-manager
            ./hosts/${name}
          ]
          ++ common;
        };
      mkDarwin =
        name:
        nix-darwin.lib.darwinSystem {
          specialArgs = { inherit inputs; };
          modules = [
            sops-nix.darwinModules.sops
            home-manager.darwinModules.home-manager
            ./hosts/${name}
          ]
          ++ common;
        };
      forAllSystems = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-darwin"
      ];
    in
    {
      nixosConfigurations.saturn = mkNixos "saturn";
      darwinConfigurations.mercury = mkDarwin "mercury";

      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          jobhunt = pkgs.callPackage ./pkgs/jobhunt { };
        }
      );

      checks = nixpkgs.lib.foldlAttrs (
        acc: name: host:
        nixpkgs.lib.recursiveUpdate acc {
          ${host.config.nixpkgs.hostPlatform.system}.${name} = host.config.system.build.toplevel;
        }
      ) { } (self.nixosConfigurations // self.darwinConfigurations);

      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);
    };
}
