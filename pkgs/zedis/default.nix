{
  lib,
  stdenv,
  fetchurl,
  _7zz,
  autoPatchelfHook,
  libxcb,
  libxkbcommon,
  libGL,
  vulkan-loader,
  wayland,
}:

let
  version = "0.18.0";

  sources = {
    aarch64-darwin = {
      file = "Zedis-aarch64.dmg";
      hash = "sha256-AhuKY6RD5T5bQV3yMoVypVHWnxFVrf10bM98J4BlYHA=";
    };
    x86_64-darwin = {
      file = "Zedis-x86_64.dmg";
      hash = "sha256-YlkOjMK/Qat5Ix2sj3sjt2Mdw2km0/pG/8H+t6qJfOU=";
    };
    aarch64-linux = {
      file = "zedis-linux-aarch64.tar.gz";
      hash = "sha256-ntWZSYaXp8cEb2iEdxLDwo/TJTmDND/Nm3PZDNezSss=";
    };
    x86_64-linux = {
      file = "zedis-linux-x86_64.tar.gz";
      hash = "sha256-8dW6Sbzp2a6bUn8flM1FIBWAi4XcmJ/XDAZvoH5Nn84=";
    };
  };

  source = sources.${stdenv.hostPlatform.system};
in
stdenv.mkDerivation {
  pname = "zedis";
  inherit version;

  src = fetchurl {
    url = "https://github.com/vicanso/zedis/releases/download/v${version}/${source.file}";
    inherit (source) hash;
  };

  sourceRoot = ".";

  nativeBuildInputs =
    lib.optionals stdenv.hostPlatform.isDarwin [ _7zz ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    stdenv.cc.cc.lib
    libxcb
    libxkbcommon
  ];

  # GPUI dlopens its graphics and Wayland libraries at runtime.
  runtimeDependencies = lib.optionals stdenv.hostPlatform.isLinux [
    libGL
    vulkan-loader
    wayland
  ];

  dontStrip = true;
  dontPatchShebangs = true;

  unpackPhase =
    lib.optionalString stdenv.hostPlatform.isDarwin ''
      7zz x -x'!*/Applications' -x'!*/.background' -x'!*/.DS_Store' -x'!*/.VolumeIcon.icns' -x'!*/.fseventsd' $src
    ''
    + lib.optionalString stdenv.hostPlatform.isLinux ''
      tar xzf $src
    '';

  # The DMG ships a notarized Developer ID build, so keep its signature intact.
  installPhase = ''
    runHook preInstall
  ''
  + lib.optionalString stdenv.hostPlatform.isDarwin ''
    mkdir -p $out/Applications
    cp -R */Zedis.app $out/Applications/
  ''
  + lib.optionalString stdenv.hostPlatform.isLinux ''
    install -Dm755 zedis $out/bin/zedis
  ''
  + ''
    runHook postInstall
  '';

  meta = {
    description = "Fast, native Redis GUI built with GPUI";
    homepage = "https://github.com/vicanso/zedis";
    license = lib.licenses.asl20;
    platforms = builtins.attrNames sources;
    mainProgram = if stdenv.hostPlatform.isDarwin then "Zedis" else "zedis";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
