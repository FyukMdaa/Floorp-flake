# Shared sources and wrapper for both Home Manager APIs and standalone packages.
{ pkgs }:
let
  pins = builtins.fromJSON (builtins.readFile ../natsumi-sources.json);
  unpack = pname: version: pin:
    pkgs.stdenvNoCC.mkDerivation {
      inherit pname version;
      src = pkgs.fetchurl { inherit (pin) url sha256; };
      dontConfigure = true;
      dontBuild = true;
      installPhase = ''
        runHook preInstall
        mkdir -p "$out"
        cp -r . "$out/"
        runHook postInstall
      '';
    };
  natsumi = unpack "natsumi-browser-source" pins.natsumi.version pins.natsumi;
  fxAutoconfig = unpack "fx-autoconfig-source" pins.fx-autoconfig.rev pins.fx-autoconfig;
  appendUtils = pkgs.runCommand "natsumi-append-utils" { } ''
    mkdir -p "$out"
    cp -r ${fxAutoconfig}/profile/chrome/utils/. "$out/"
    chmod -R u+w "$out"
    cat > "$out/chrome.manifest" <<'MANIFEST'
    content userchromejs ./
    content userscripts ../natsumi/scripts/
    skin userstyles classic/1.0 ../CSS/
    content userchrome ../resources/
    content natsumi ../natsumi/
    content natsumi-icons ../natsumi/icons/
    MANIFEST
  '';
in
{
  inherit natsumi fxAutoconfig appendUtils;

  # wrapFirefox appends extraPrefsFiles to mozilla.cfg. fx-autoconfig also
  # needs the privileged AutoConfig sandbox disabled in release builds.
  withFxAutoconfig = package: package.override (old: {
    extraPrefsFiles = pkgs.lib.unique ((old.extraPrefsFiles or [ ]) ++ [
      "${fxAutoconfig}/program/config.js"
    ]);
    extraAutoConfig = (old.extraAutoConfig or "") + "\n" + ''
      pref("general.config.sandbox_enabled", false);
    '';
  });
}
