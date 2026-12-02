{
  lib,
  stdenv,
  fetchurl,
  _7zz,
}:

let
  version = "2.5.3";
in
stdenv.mkDerivation {
  pname = "orcaslicer";
  inherit version;

  src = fetchurl {
    url = "https://github.com/OrcaSlicer/OrcaSlicer/releases/download/v${version}/OrcaSlicer_Mac_universal_V${version}.dmg";
    hash = "sha256-e8FimL9FL2xJfmOcfofX+RclwHWLqXgo+0goKhKa97w=";
  };

  sourceRoot = ".";

  nativeBuildInputs = [ _7zz ];

  dontStrip = true;
  dontPatchShebangs = true;

  # -snld: 2.5+ bundles a MacOS/python -> ../Resources/python symlink, which
  # 7zz otherwise drops as "dangerous".
  unpackPhase = ''
    7zz x -y -snld -x'!Applications' $src 'OrcaSlicer.app'
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/Applications
    cp -R OrcaSlicer.app $out/Applications/
    runHook postInstall
  '';

  meta = {
    description = "G-code generator for 3D printers";
    homepage = "https://github.com/OrcaSlicer/OrcaSlicer";
    license = lib.licenses.agpl3Only;
    platforms = lib.platforms.darwin;
    mainProgram = "OrcaSlicer";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
