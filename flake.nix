{
  description = "NixOS system configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agenix.url = "github:ryantm/agenix";

    emacs-overlay = {
      url = "github:nix-community/emacs-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # last known good for some reason
    nixpkgs-zotero.url = "github:NixOS/nixpkgs/8a2f738d9d1f1d986b5a4cd2fd2061a7127237d7";
    nixpkgs-flameshot.url = "github:NixOS/nixpkgs/8a2f738d9d1f1d986b5a4cd2fd2061a7127237d7";

    nixpkgs-clisp.url = "github:NixOS/nixpkgs/da320e5472f021b96a883f71fc525ca0e4815273";

    # pin only signal versions jake likes. recall, you must back up .config/Signal when changing this
    # this version includes: triple ratchet iirc
    # nix flake metadata --json github:NixOS/nixpkgs/nixos-unstable | jq -r .locked.rev
    nixpkgs-signal.url = "github:NixOS/nixpkgs/04906337b6d53e8bb0eaf0470ae9f070a4d4eb55";

    # ollama ahead of the main pin: 0.40.18 reads GGUF type Q2_0, which unsloth's dynamic
    # quants (e.g. qwen3.8-flash-next on thinker) use and 0.40.0 rejects. drop this once
    # nixpkgs catches up
    nixpkgs-ollama.url = "github:NixOS/nixpkgs/c555305170f8bdcc9d420912c04cdf3d6d61d08c";

    verus-flake.url = "github:JakeGinesin/verus-flake";
  };
  outputs = {
    self,
    nixpkgs,
    home-manager,
    agenix,
    emacs-overlay,
    nixpkgs-clisp,
    nixpkgs-signal,
    nixpkgs-ollama,
    verus-flake,
    nixpkgs-zotero,
    nixpkgs-flameshot,
  } @ inputs: let
    system = "x86_64-linux";

    # hostnames
    # hosts = ["thonkpad" "rq" "yoga" "server1" "server2" "server3" "store" "thinker"];

    hosts = builtins.attrNames (
      nixpkgs.lib.filterAttrs (_: t: t == "directory") (builtins.readDir ./hosts)
    );

    baseModule = {lib, ...}: {
      imports = [
        home-manager.nixosModules.default
        agenix.nixosModules.default
      ];
      system.configurationRevision = lib.mkIf (self ? rev) self.rev;
      nixpkgs.overlays = [
        emacs-overlay.overlay
        (final: _prev: {
          clisp = nixpkgs-clisp.legacyPackages.${system}.clisp;
          signal-desktop = nixpkgs-signal.legacyPackages.${system}.signal-desktop;
          zotero = nixpkgs-zotero.legacyPackages.${system}.zotero;
          flameshot = nixpkgs-flameshot.legacyPackages.${system}.flameshot;
          ollama-vulkan = nixpkgs-ollama.legacyPackages.${system}.ollama-vulkan;
          llama-cpp-vulkan = nixpkgs-ollama.legacyPackages.${system}.llama-cpp-vulkan;
        })
      ];
      environment.systemPackages = [
        agenix.packages.${system}.default
        # verus-flake.packages.default
        verus-flake.packages.${system}.default
      ];
    };

    mkHost = name: let
      rolePath = ./hosts/${name}/role.nix;
      role =
        if builtins.pathExists rolePath
        then import rolePath
        else "driver-main";
    in {
      inherit name;
      value = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit role;
          isServer = role == "server-master" || role == "server-worker";
        };
        modules = [baseModule ./hosts/${name}/configuration.nix];
      };
    };
  in {
    nixosConfigurations = builtins.listToAttrs (map mkHost hosts);
  };
}
