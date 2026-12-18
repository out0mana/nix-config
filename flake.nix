{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixvim.url = "github:nix-community/nixvim/nixos-26.05";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    pi = {
      url = "github:earendil-works/pi/stable";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      home-manager,
      nixpkgs,
      ...
    }:
    {
      nixosConfigurations = {
        nix-server = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs;
            user = {
              name = "p001";
              uid = 1000;
            };
          };
          modules = [ ./nix-server/configuration.nix ];
        };
      };
    };
}
