# Evaluation and generated-file integration tests against real Home Manager.
{
  floorp ? builtins.getFlake (toString ../.),
  homeManager ? builtins.getFlake "github:nix-community/home-manager/e101d9a9c6366e12006d2e540d8491b6396fe568",
}:
let
  pkgs = floorp.inputs.nixpkgs.legacyPackages.x86_64-linux;
  lib = pkgs.lib;
  mkHome = module: homeManager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      floorp.homeModules.floorp
      {
        home.username = "tester";
        home.homeDirectory = "/home/tester";
        home.stateVersion = "26.05";
        nixpkgs.overlays = [ floorp.overlays.default ];
      }
      module
    ];
  };
  # Fixture for the Home Manager add-on package layout (not a runnable add-on).
  addon = pkgs.runCommand "test-addon" { passthru.addonId = "test@example.invalid"; } ''
    mkdir -p "$out/share/mozilla/extensions/{ec8030f7-c20a-464f-9b0e-13a3a9e97384}"
    touch "$out/share/mozilla/extensions/{ec8030f7-c20a-464f-9b0e-13a3a9e97384}/test@example.invalid.xpi"
  '';
  managed = (mkHome {
    programs.floorp = {
      enable = true;
      profiles = {
        personal = {
          id = 0;
          path = "existing.default";
          natsumi = { enable = true; append.enable = true; };
          settings = {
            "browser.startup.homepage" = "about:blank";
            "natsumi.theme.type" = "gradient";
          };
          userChrome = "/* custom chrome */";
          extensions = {
            packages = [ addon ];
            settings."test@example.invalid" = {
              force = true;
              settings.example = true;
            };
          };
        };
        work = {
          id = 1;
          natsumi.enable = true;
        };
        plain.id = 2;
      };
    };
  }).config;
  legacy = (mkHome {
    programs.floorp-bin = {
      enable = true;
      natsumi = {
        enable = true;
        profiles = [ "old.default" ];
        append.enable = true;
      };
    };
  }).config;
  plain = (mkHome {
    programs.floorp = { enable = true; profiles.default.id = 0; };
  }).config;
  invalid = (mkHome {
    programs.floorp = {
      enable = true;
      profiles.default.natsumi.append.enable = true;
    };
  }).config;
  conflicts = (mkHome {
    programs.floorp.enable = true;
    programs.floorp-bin.enable = true;
  }).config;
  valid = config: lib.all (a: a.assertion) config.assertions;
  # Home Manager throws on failed assertions before exposing config.
  rejects = config: !(builtins.tryEval (builtins.deepSeq config.assertions true)).success;
in
assert valid managed;
assert valid legacy;
assert valid plain;
assert rejects invalid;
assert rejects conflicts;
pkgs.runCommand "floorp-home-manager-tests" { } ''
  set -eu
  managed=${managed.home-files}/.floorp
  legacy=${legacy.home-files}/.floorp
  plain=${plain.home-files}/.floorp
  grep -F 'Path=existing.default' "$managed/profiles.ini"
  grep -F 'Path=work' "$managed/profiles.ini"
  grep -F 'Path=plain' "$managed/profiles.ini"
  grep -F 'user_pref("browser.startup.homepage", "about:blank");' "$managed/existing.default/user.js"
  grep -F 'user_pref("natsumi.theme.type", "gradient");' "$managed/existing.default/user.js"
  grep -F 'user_pref("natsumi.updater.disabled", true);' "$managed/existing.default/user.js"
  grep -F 'user_pref("userChromeJS.persistent_domcontent_callback", true);' "$managed/existing.default/user.js"
  grep -F 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);' "$managed/work/user.js"
  grep -F '@import "natsumi/natsumi.css";' "$managed/existing.default/chrome/userChrome.css"
  grep -F '/* custom chrome */' "$managed/existing.default/chrome/userChrome.css"
  test -f "$managed/existing.default/chrome/natsumi/natsumi.css"
  test -f "$managed/work/chrome/natsumi/natsumi.css"
  grep -F 'content userscripts ../natsumi/scripts/' "$managed/existing.default/chrome/utils/chrome.manifest"
  test ! -e "$managed/work/chrome/utils"
  test ! -e "$managed/plain/chrome/natsumi"
  test -f "$managed/existing.default/extensions/test@example.invalid.xpi"
  test -f "$managed/existing.default/browser-extension-data/test@example.invalid/storage.js"
  test -f "$legacy/old.default/chrome/natsumi/natsumi.css"
  grep -F 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);' "$legacy/old.default/user.js"
  test ! -e "$legacy/profiles.ini"
  test ! -e "$plain/default/chrome/natsumi"
  grep -F 'general.config.sandbox_enabled", false' ${managed.programs.floorp.finalPackage}/lib/floorp-bin-*/defaults/pref/autoconfig.js
  grep -F 'chrome://userchromejs/content/boot.sys.mjs' ${managed.programs.floorp.finalPackage}/lib/floorp-bin-*/mozilla.cfg
  if grep -Fq 'general.config.sandbox_enabled", false' ${plain.programs.floorp.finalPackage}/lib/floorp-bin-*/defaults/pref/autoconfig.js; then
    echo "fx-autoconfig unexpectedly active for a plain configuration" >&2
    exit 1
  fi
  mkdir -p "$out"
''
