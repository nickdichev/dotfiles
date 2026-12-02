{
  lib,
  stdenv,
  fetchurl,
  undmg,
}:

let
  version = "1.5.3";

  sources = {
    aarch64-darwin = {
      url = "https://github.com/rustdesk/rustdesk/releases/download/${version}/rustdesk-${version}-aarch64.dmg";
      hash = "sha256-5tMPoWM9dyxIk1kHwgjKTlVahW+yA4rzqqh6MnwpNgs=";
    };
    x86_64-darwin = {
      url = "https://github.com/rustdesk/rustdesk/releases/download/${version}/rustdesk-${version}-x86_64.dmg";
      hash = "sha256-dNBuay4nOhKOjTYxPjDUfbIGP0U6QjXtTZ5c39+b5Tg=";
    };
  };

  src = fetchurl sources.${stdenv.hostPlatform.system};
in
stdenv.mkDerivation {
  pname = "rustdesk";
  inherit version;
  inherit src;

  sourceRoot = ".";

  nativeBuildInputs = [ undmg ];

  dontStrip = true;
  dontPatchShebangs = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/Applications
    cp -r RustDesk.app $out/Applications/
    runHook postInstall
  '';

  meta = {
    description = "Virtual / remote desktop infrastructure for everyone";
    homepage = "https://rustdesk.com";
    license = lib.licenses.agpl3Only;
    platforms = builtins.attrNames sources;
    mainProgram = "RustDesk";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
