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

      natsumiSources =
        builtins.fromJSON (builtins.readFile ./natsumi-sources.json);
    in {
      floorp-bin-unwrapped = final.callPackage ./packages/floorp-bin-unwrapped.nix {
        inherit sourceInfo;
      };

      floorp-bin = final.wrapFirefox final.floorp-bin-unwrapped {
        pname = "floorp-bin";
      };

      # fx-autoconfig source, used to load Natsumi Append's JS features into
      # Floorp itself (see modules/floorp.nix for the profile side).
      fx-autoconfig-source = final.stdenvNoCC.mkDerivation {
        pname = "fx-autoconfig-source";
        version = natsumiSources.fx-autoconfig.rev;
        src = final.fetchurl {
          url = natsumiSources.fx-autoconfig.url;
          sha256 = natsumiSources.fx-autoconfig.sha256;
        };
        dontBuild = true;
        installPhase = ''
          mkdir -p "$out"
          cp -r . "$out/"
        '';
      };

      # Floorp, pre-wired to load fx-autoconfig so Natsumi Append's JS-powered
      # features (Miniplayer, custom themes, Single Toolbar, ...) work.
      # Standalone convenience package (e.g. `nix run .#floorp-bin-natsumi`);
      # the home-manager module computes this same override itself, so you
      # don't need to reference this directly when using
      # `programs.floorp.natsumi.append.enable = true`.
      floorp-bin-natsumi = final.floorp-bin.override (old: {
        extraPrefsFiles = (old.extraPrefsFiles or []) ++ ["${final.fx-autoconfig-source}/program/config.js"];
      });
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
      floorp = import ./modules/floorp.nix {inherit self;};
      default = self.homeModules.floorp;
    };
  };
}
