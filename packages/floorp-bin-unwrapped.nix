{
  lib,
  stdenv,
  fetchurl,
  wrapGAppsHook3,
  autoPatchelfHook,
  alsa-lib,
  curl,
  dbus-glib,
  gtk3,
  libxtst,
  libva,
  pciutils,
  pipewire,
  adwaita-icon-theme,
  patchelfUnstable,
  undmg,
  writeText,
  sourceInfo,
}: let
  inherit (sourceInfo) version sources;

  inherit (stdenv.hostPlatform) isDarwin system;

  binaryName = "floorp";
  libName = "floorp-bin-${version}";

  policiesJson = writeText "floorp-policies.json" (
    builtins.toJSON {
      policies.DisableAppUpdate = true;
    }
  );
in
  stdenv.mkDerivation {
    pname = "floorp-bin-unwrapped";
    inherit version;

    src = fetchurl (
      sources.${system}
      or (throw "Unsupported system: ${system}")
    );

    sourceRoot = lib.optional isDarwin ".";

    nativeBuildInputs =
      [wrapGAppsHook3]
      ++ lib.optionals (!isDarwin) [
        autoPatchelfHook
        patchelfUnstable
      ]
      ++ lib.optionals isDarwin [
        undmg
      ];

    buildInputs = lib.optionals (!isDarwin) [
      gtk3
      adwaita-icon-theme
      alsa-lib
      dbus-glib
      libxtst
    ];

    runtimeDependencies =
      [
        curl
        pciutils
      ]
      ++ lib.optionals (!isDarwin) [
        libva.out
      ];

    appendRunpaths = lib.optionals (!isDarwin) [
      "${pipewire}/lib"
    ];

    patchelfFlags = [
      "--no-clobber-old-sections"
    ];

    dontFixup = isDarwin;

    installPhase =
      ''
        runHook preInstall
      ''
      + (
        if isDarwin
        then ''
          rm -f \
            Floorp.app/Contents/Resources/updater.ini \
            Floorp.app/Contents/Library/LaunchServices/org.mozilla.updater

          rm -rf Floorp.app/Contents/MacOS/updater.app

          mkdir -p "$out/Applications"
          mv Floorp.app "$out/Applications/"
        ''
        else ''
          rm -f updater icons/updater.png \
            updater.ini update-settings.ini

          mkdir -p "$out/lib" "$out/bin"

          cp -r . "$out/lib/${libName}"

          ln -s \
            "$out/lib/${libName}/floorp" \
            "$out/bin/${binaryName}"

          mkdir -p "$out/lib/${libName}/distribution"

          ln -s \
            ${policiesJson} \
            "$out/lib/${libName}/distribution/policies.json"
        ''
      )
      + ''
        runHook postInstall
      '';

    passthru = {
      inherit binaryName libName gtk3;

      applicationName = "Floorp";
      withFFmpeg = true;
      withGSSAPI = true;
    };

    meta = {
      description = "Privacy-oriented Firefox fork";
      homepage = "https://floorp.app/";
      changelog = "https://blog.floorp.app/en/release/${version}/";

      license = with lib.licenses; [
        mpl20
        mit
      ];

      platforms = builtins.attrNames sources;

      mainProgram = binaryName;

      sourceProvenance = with lib.sourceTypes; [
        binaryNativeCode
      ];
    };
  }
