{
  lib,
  stdenv,
  fetchurl,
  _7zz,
}:

let
  version = "4.0.2";

  # Hashes from the release assets' published sha256 digests.
  sources = {
    aarch64-darwin = {
      url = "https://github.com/audacity/audacity/releases/download/Audacity-${version}/audacity-macOS-${version}-arm64.dmg";
      hash = "sha256-/UYtpiBMv5dYtEx84cKdX+XKtPMbowjTPBJfGxcEAcM=";
    };
    x86_64-darwin = {
      url = "https://github.com/audacity/audacity/releases/download/Audacity-${version}/audacity-macOS-${version}-x86_64.dmg";
      hash = "sha256-S/JOn2jkrzHcR6ax0CpEp0tTe9uIKY07wUvlX7H+blg=";
    };
  };
in
stdenv.mkDerivation {
  pname = "audacity";
  inherit version;

  src = fetchurl sources.${stdenv.hostPlatform.system};

  sourceRoot = ".";

  nativeBuildInputs = [ _7zz ];

  # -snld20 keeps the bundle's framework symlinks, which 7zz otherwise drops
  # as "dangerous".
  unpackPhase = ''
    runHook preUnpack
    7zz x -y -snld20 $src 'Audacity-${version}/Audacity 4.app'
    runHook postUnpack
  '';

  dontStrip = true;
  dontPatchShebangs = true;
  # Preserve the upstream notarized bundle and its signature byte-for-byte.
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/Applications
    cp -R 'Audacity-${version}/Audacity 4.app' $out/Applications/
    runHook postInstall
  '';

  meta = {
    description = "Audio editor and recorder (Audacity 4, Qt interface)";
    homepage = "https://www.audacityteam.org";
    changelog = "https://github.com/audacity/audacity/releases/tag/Audacity-${version}";
    license = lib.licenses.gpl3Plus;
    platforms = builtins.attrNames sources;
    mainProgram = "Audacity 4";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
