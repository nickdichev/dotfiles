{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
}:
let
  version = "0.1.23";
  sources = {
    aarch64-darwin = {
      target = "macos-aarch64";
      sha256 = "42627cb9328d181b80aaa82f64e4f404fd7df12f9f8c723269d7208d5ea76d09";
    };
    x86_64-darwin = {
      target = "macos-x86_64";
      sha256 = "e0fb56a1ed6209bfff082ad78344e2b5847fbe3122db55df355d5bbb4c2a8e33";
    };
    aarch64-linux = {
      target = "linux-aarch64";
      sha256 = "7ea2d4a3ed1d5b8b93331f72666aabf6e219dc73c1791a84ab4ff4a6ef93483d";
    };
    x86_64-linux = {
      target = "linux-x86_64";
      sha256 = "c2779a183d8dae5183e08a3492b7fcb24e95d5da26386428365a884a9c02066d";
    };
  };
  source = sources.${stdenv.hostPlatform.system};
in
stdenv.mkDerivation {
  pname = "herdr-core";
  inherit version;
  src = fetchurl {
    url = "https://releases.herdr.dev/core/${version}/herdr-core-${source.target}.tar.gz";
    inherit (source) sha256;
  };
  sourceRoot = ".";
  nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];
  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [ stdenv.cc.cc.lib ];
  dontBuild = true;
  dontStrip = true;
  dontPatchShebangs = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 herdr-core "$out/bin/herdr-core"
    ln -s herdr-core "$out/bin/hc"
    install -Dm644 LICENSE "$out/share/licenses/herdr-core/LICENSE"
    install -Dm644 THIRD-PARTY-NOTICES "$out/share/licenses/herdr-core/THIRD-PARTY-NOTICES"
    runHook postInstall
  '';
  meta = {
    description = "Persistent terminal and coding agent backend for Herdr";
    homepage = "https://github.com/herdrdev/herdr-core";
    license = lib.licenses.asl20;
    platforms = builtins.attrNames sources;
    mainProgram = "herdr-core";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
