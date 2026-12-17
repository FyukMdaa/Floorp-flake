# home-manager module for Floorp, with optional Natsumi Browser theming.
# https://github.com/greeeen-dev/natsumi-browser
#
# Usage:
#
#   { pkgs, ... }: {
#     imports = [ floorp.homeModules.floorp ];
#     nixpkgs.overlays = [ floorp.overlays.default ];
#
#     programs.floorp-bin = {
#       enable = true;
#       natsumi = {
#         enable = true;
#         profiles = [ "abcd1234.default-release" ]; # find this under ~/.floorp
#         append.enable = true; # JS-powered features via fx-autoconfig
#       };
#     };
#   }
#
{ self }:
{ config, lib, pkgs, ... }:

let
  cfg = config.programs.floorp-bin;

  assets = import ../packages/natsumi-assets.nix { inherit pkgs; };
  natsumiSrc = assets.natsumi;
  fxAutoconfigSrc = assets.fxAutoconfig;
  natsumiAppendUtilsDir = assets.appendUtils;

  finalPackage =
    if cfg.natsumi.enable && cfg.natsumi.append.enable then
      assets.withFxAutoconfig cfg.package
    else
      cfg.package;

  mkProfileConfig = profile:
    let
      chromeDir = "${cfg.natsumi.browserDir}/${profile}/chrome";
    in
    lib.mkMerge [
      {
        "${chromeDir}/natsumi-config.css".source = "${natsumiSrc}/natsumi-config.css";
        "${chromeDir}/userChrome.css".source = "${natsumiSrc}/userChrome.css";
        "${chromeDir}/userContent.css".source = "${natsumiSrc}/userContent.css";
        "${chromeDir}/natsumi" = {
          source = "${natsumiSrc}/natsumi";
          recursive = true;
        };
      }
      (lib.mkIf cfg.natsumi.append.enable {
        "${chromeDir}/utils".source = natsumiAppendUtilsDir;
        "${chromeDir}/resources" = {
          source = "${fxAutoconfigSrc}/profile/chrome/resources";
          recursive = true;
        };
      })
    ];
in
{
  options.programs.floorp-bin = {
    enable = lib.mkEnableOption "Floorp browser";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.floorp-bin or (throw ''
        programs.floorp-bin.enable is set but pkgs.floorp-bin doesn't exist.
        Add `nixpkgs.overlays = [ floorp.overlays.default ];` (where `floorp`
        is this flake), or set programs.floorp-bin.package yourself.
      '');
      defaultText = lib.literalExpression "pkgs.floorp-bin (from this flake's overlay)";
      description = "The Floorp package to install.";
    };

    natsumi = {
      enable = lib.mkEnableOption "Natsumi Browser, a userChrome skin for Floorp";

      profiles = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [ "abcd1234.default-release" ];
        description = ''
          Profile directory names (relative to `browserDir`) to install
          Natsumi Browser into. Find yours under `browserDir` -- it's the
          folder that contains `prefs.js`.
        '';
      };

      browserDir = lib.mkOption {
        type = lib.types.str;
        default = "${config.home.homeDirectory}/.floorp";
        description = "Root directory containing Floorp's profiles.";
      };

      append.enable = lib.mkEnableOption ''
        Natsumi Append, which unlocks Natsumi's JS-powered features
        (Miniplayer, custom themes, Single Toolbar, ...) via fx-autoconfig.
        Wires up both the profile-side files and the Floorp package itself
        (via extraPrefsFiles) -- no separate package selection needed
      '';

      disableUpdater = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Sets `natsumi.updater.disabled` so Natsumi's built-in self-updater
          (only active when `append.enable` is set) doesn't try to download
          and overwrite `chrome/natsumi`, which is a read-only Nix store
          path. This flake's own update workflow (see natsumi-sources.json)
          is the intended way to get new Natsumi versions. Set to `false`,
          or override the `natsumi.updater.disabled` key in `settings`, to
          let the in-browser updater run anyway.
        '';
      };

      settings = lib.mkOption {
        type = with lib.types; attrsOf (attrsOf (oneOf [ bool int str ]));
        default = { };
        example = lib.literalExpression ''
          {
            "abcd1234.default-release" = {
              "natsumi.theme.type" = "gradient";
              "natsumi.theme.accent-color" = "sky-blue";
            };
          }
        '';
        description = ''
          Per-profile `about:config` preferences for Natsumi (the
          `natsumi.*` keys documented in Natsumi's README), written to each
          profile's `user.js`. Extra preferences are merged with the required theme defaults.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      home.packages = [ finalPackage ];
    }

    (lib.mkIf cfg.natsumi.enable {
      assertions = [{
        assertion = cfg.natsumi.profiles != [ ];
        message = "programs.floorp-bin.natsumi.enable is set but programs.floorp-bin.natsumi.profiles is empty; add the profile folder name(s) under ${cfg.natsumi.browserDir}.";
      }];

      home.file = lib.mkMerge (map mkProfileConfig cfg.natsumi.profiles);
    })

    (lib.mkIf cfg.natsumi.enable {
      home.file = lib.mkMerge (map
        (profile:
          let
            defaultPrefs = {
              "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
            } // lib.optionalAttrs cfg.natsumi.append.enable {
              "userChromeJS.persistent_domcontent_callback" = true;
            } // lib.optionalAttrs (cfg.natsumi.append.enable && cfg.natsumi.disableUpdater) {
              "natsumi.updater.disabled" = true;
            };
            userPrefs = cfg.natsumi.settings.${profile} or { };
            prefs = defaultPrefs // userPrefs;
          in
          lib.optionalAttrs (prefs != { }) {
            "${cfg.natsumi.browserDir}/${profile}/user.js".text =
              lib.concatStrings (lib.mapAttrsToList
                (name: value: ''user_pref(${builtins.toJSON name}, ${builtins.toJSON value});'' + "\n")
                prefs);
          })
        cfg.natsumi.profiles);
    })
  ]);
}
