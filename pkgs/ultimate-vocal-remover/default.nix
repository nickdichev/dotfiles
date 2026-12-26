{
  lib,
  stdenv,
  fetchurl,
  _7zz,
}:

let
  version = "6.0.3";
  tag = lib.replaceStrings [ "." ] [ "_" ] version;

  # Hashes from the release's SHA256SUMS.txt.
  sources = {
    aarch64-darwin = {
      url = "https://github.com/Anjok07/ultimatevocalremovergui/releases/download/v${version}/Ultimate_Vocal_Remover_v${tag}_MacOS_arm64.dmg";
      hash = "sha256-Gde24U1WgRPK8aL1hizBNWIUW54M34qZGDPiXUL/xhE=";
    };
    x86_64-darwin = {
      url = "https://github.com/Anjok07/ultimatevocalremovergui/releases/download/v${version}/Ultimate_Vocal_Remover_v${tag}_MacOS_x86_64.dmg";
      hash = "sha256-iQ+aNekSS67vFuaQ+NWJKoUpE1RAkDKthk5yIl2Cs6U=";
    };
  };
in
stdenv.mkDerivation {
  pname = "ultimate-vocal-remover";
  inherit version;

  src = fetchurl sources.${stdenv.hostPlatform.system};

  sourceRoot = ".";

  nativeBuildInputs = [ _7zz ];

  # APFS image, which undmg can't read. -snld20 keeps the bundle's internal
  # symlinks (Resources/*.dylib -> PIL/.dylibs/..., links through links),
  # which 7zz otherwise drops as "dangerous"; plain -snld isn't enough.
  unpackPhase = ''
    runHook preUnpack
    7zz x -y -snld20 $src 'Ultimate Vocal Remover 6.app'
    runHook postUnpack
  '';

  dontStrip = true;
  dontPatchShebangs = true;
  # Preserve the upstream PyInstaller bundle and its signature byte-for-byte.
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/Applications
    cp -R 'Ultimate Vocal Remover 6.app' $out/Applications/
    runHook postInstall
  '';

  meta = {
    description = "GUI for separating vocals and instruments from audio with deep neural networks";
    homepage = "https://github.com/Anjok07/ultimatevocalremovergui";
    changelog = "https://github.com/Anjok07/ultimatevocalremovergui/releases/tag/v${version}";
    license = lib.licenses.mit;
    platforms = builtins.attrNames sources;
    mainProgram = "Ultimate Vocal Remover 6";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
