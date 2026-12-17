# Extend Home Manager's built-in Floorp module instead of duplicating Firefox
# profile creation, preferences, extensions, search and container management.
{ config, lib, pkgs, ... }:
let
  cfg = config.programs.floorp;
  assets = import ../packages/natsumi-assets.nix { inherit pkgs; };
  themedProfiles = lib.filterAttrs (_: profile: profile.natsumi.enable) cfg.profiles;
  appendEnabled = lib.any (profile: profile.natsumi.append.enable) (lib.attrValues themedProfiles);

  profileFiles = profile:
    let
      chrome = "${cfg.profilesPath}/${profile.path}/chrome";
    in
    {
      "${chrome}/natsumi-config.css".source = "${assets.natsumi}/natsumi-config.css";
      "${chrome}/natsumi" = {
        source = "${assets.natsumi}/natsumi";
        recursive = true;
      };
    }
    // lib.optionalAttrs profile.natsumi.append.enable {
      "${chrome}/utils".source = assets.appendUtils;
      "${chrome}/resources" = {
        source = "${assets.fxAutoconfig}/profile/chrome/resources";
        recursive = true;
      };
    };
in
{
  options.programs.floorp.profiles = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule ({ config, ... }: {
      # Extend the existing options without creating competing home.file entries.
      # Preserve CSS supplied as a path as well as CSS supplied as a string.
      options.userChrome = lib.mkOption {
        apply = value: if config.natsumi.enable then
          ''@import "natsumi/natsumi.css";'' + "\n" +
          (if builtins.isPath value then builtins.readFile value else value)
        else value;
      };
      options.userContent = lib.mkOption {
        apply = value: if config.natsumi.enable then
          ''@import "natsumi/natsumi-pages.css";'' + "\n" +
          (if builtins.isPath value then builtins.readFile value else value)
        else value;
      };
      options.natsumi = {
        enable = lib.mkEnableOption "Natsumi Browser for this Floorp profile";
        append.enable = lib.mkEnableOption "Natsumi Append JavaScript features for this profile";
        disableUpdater = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Disable Natsumi's in-browser updater for the Nix-managed theme.";
        };
      };

      config = lib.mkIf config.natsumi.enable {
        settings = lib.mkMerge [
          { "toolkit.legacyUserProfileCustomizations.stylesheets" = lib.mkDefault true; }
          (lib.mkIf config.natsumi.append.enable {
            "userChromeJS.persistent_domcontent_callback" = lib.mkDefault true;
            "natsumi.updater.disabled" = lib.mkDefault config.natsumi.disableUpdater;
          })
        ];
      };
    }));
  };

  # Apply the wrapper to the selected base package, including explicit
  # programs.floorp.package overrides. Upstream Home Manager then adds policies.
  options.programs.floorp.package = lib.mkOption {
    apply = package:
      if (cfg.enable or false) && appendEnabled && package != null
      then assets.withFxAutoconfig package
      else package;
  };

  config = lib.mkIf (cfg.enable or false) {
    assertions = [
      {
        assertion = !config.programs.floorp-bin.enable;
        message = "Enable either programs.floorp (Home Manager profiles) or programs.floorp-bin (legacy), not both.";
      }
      {
        assertion = lib.all (profile: !profile.natsumi.append.enable || profile.natsumi.enable)
          (lib.attrValues cfg.profiles);
        message = "Floorp profile natsumi.append.enable requires natsumi.enable.";
      }
      {
        assertion = !appendEnabled || cfg.package != null;
        message = "Natsumi Append requires a wrapped Floorp package with fx-autoconfig.";
      }
      {
        assertion = let paths = map (profile: profile.path) (lib.attrValues cfg.profiles);
          in lib.length paths == lib.length (lib.unique paths);
        message = "Managed Floorp profiles must have distinct paths.";
      }
    ];

    home.file = lib.mkMerge (map profileFiles (lib.attrValues themedProfiles));
  };
}
