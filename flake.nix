{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = {
    self,
    nixpkgs,
  }: let
    systems = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];

    forAllSystems = nixpkgs.lib.genAttrs systems;
    pkgsFor = forAllSystems (system: nixpkgs.legacyPackages.${system});
  in {
    overlays.default = final: prev: let
      sourceInfo =
        builtins.fromJSON (builtins.readFile ./sources.json);

      natsumiAssets = import ./packages/natsumi-assets.nix { pkgs = final; };
    in {
      floorp-bin-unwrapped = final.callPackage ./packages/floorp-bin-unwrapped.nix {
        inherit sourceInfo;
      };

      floorp-bin = final.wrapFirefox final.floorp-bin-unwrapped {
        pname = "floorp-bin";
        extraPolicies.DisableAppUpdate = true;
      };

      fx-autoconfig-source = natsumiAssets.fxAutoconfig;
      floorp-bin-natsumi = natsumiAssets.withFxAutoconfig final.floorp-bin;
    };

    packages = forAllSystems (system: let
      pkgs = pkgsFor.${system}.extend self.overlays.default;
    in {
      default = pkgs.floorp-bin;
      floorp-bin-natsumi = pkgs.floorp-bin-natsumi;
    });

    devShells = forAllSystems (system: {
      default = pkgsFor.${system}.mkShell {
        buildInputs = [(pkgsFor.${system}.extend self.overlays.default).floorp-bin];
      };
    });

    homeModules = {
      legacy = import ./modules/floorp.nix {inherit self;};
      floorp = {
        imports = [ self.homeModules.legacy ./modules/profiles.nix ];
      };
      default = self.homeModules.floorp;
    };
  };
}
