{
  description = "T3 Code for NixOS and Home Manager, with optional Codex and Antigravity runtimes";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    codex-cli = {
      url = "github:sadjow/codex-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agy-cli = {
      url = "github:Hy4ri/antigravity-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs = inputs@{ nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      t3 = import ./packages.nix { inherit pkgs; };
      providers = {
        codex = inputs.codex-cli.packages.${system}.codex;
        agy = inputs.agy-cli.packages.${system}.antigravity-cli;
      };
    in {
      packages.${system} = t3 // providers // { default = t3.desktop; };
      homeModules.default = import ./home-module.nix { inherit inputs; };
      checks.${system} = {
        inherit (t3) cli desktop;
        inherit (providers) codex agy;
        module = import ./module-check.nix { inherit pkgs inputs; };
      };
    };
}
