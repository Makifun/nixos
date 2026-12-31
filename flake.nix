{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    bootvine.url = "git+https://github.com/Makifun/bootvine-mirror";
    bootvine.inputs.nixpkgs.follows = "nixpkgs";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    impermanence.url = "github:nix-community/impermanence";
    sops-nix.url = "github:Mic92/sops-nix";
    hermes-agent = {
      url = "github:NousResearch/hermes-agent";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      bootvine,
      disko,
      impermanence,
      sops-nix,
      hermes-agent,
      ...
    }:
    let
      system = "x86_64-linux";
      defaultModules = [
        bootvine.nixosModules.default
        disko.nixosModules.disko
        impermanence.nixosModules.impermanence
        sops-nix.nixosModules.sops
      ];
      baseFacts = {
        userName = "makifun";
        domainName = "makifun.se";
        timeZone = "Europe/Stockholm";
      };
      hosts = {
        # networks
        lan = "10.10.10.0/24";
        wireguard = "10.10.11.0/24";
        # infra
        makizen = "10.10.10.9";
        opnsense = "10.10.10.1";
        proxmox = "10.10.10.10";
        technitium = "10.10.10.3";
        # nixos
        ligma = "10.10.10.13";
        slopma = "10.10.10.14";
        playma = "10.10.10.15";
        # sugma
        sugma01 = "10.10.10.26";
        sugma02 = "10.10.10.27";
        sugma03 = "10.10.10.28";
        sugmaGW = "10.10.10.30";
        sugmaVIP = "10.10.10.29";
      };
      hermesPackage = import ./packages/hermes-agent.nix {
        inherit nixpkgs hermes-agent system;
      };
      mkSystem =
        modules:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {
            inherit baseFacts hosts hermesPackage;
          };
          modules = defaultModules ++ modules;
        };
    in
    {
      nixosConfigurations = {
        ligma = mkSystem [ ./hosts/ligma ];
        slopma = mkSystem [
          hermes-agent.nixosModules.default
          ./hosts/slopma
        ];
        playma = mkSystem [ ./hosts/playma ];
        minimaliso = nixpkgs.lib.nixosSystem {
          inherit system;
          modules = [
            (
              {
                pkgs,
                modulesPath,
                lib,
                ...
              }:
              {
                imports = [ (modulesPath + "/installer/cd-dvd/installation-cd-minimal.nix") ];
                image.baseName = lib.mkForce "nixos-minimal-${system}";
              }
            )
            ./common/users.nix
          ];
        };
      };
    };
}
