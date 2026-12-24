{
  lib,
  stdenvNoCC,
  fetchurl,
  writeShellScript,
}:
let
  version = "0.17.3";
  tag = "v${version}";

  # Backplane finds its install prefix from the path used to execute it.
  # Launch through the Home Manager links so the guard can write its locks.
  launcher =
    executable:
    writeShellScript "backplane-launch" ''
      set -euo pipefail
      export BACKPLANE_NO_UPDATE=1
      exec "$HOME/.local/share/backplane/${executable}" "$@"
    '';
in
stdenvNoCC.mkDerivation {
  pname = "backplane";
  inherit version;

  src = fetchurl {
    url = "https://github.com/BackplaneWorks/Backplane/releases/download/${tag}/backplane-${tag}-darwin-arm64-native.tar.gz";
    hash = "sha256-tpCqsBpnykih9ePzArlnEu2SkeRj7ZBuw0csVyhoJmU=";
  };

  # Keep the signed app, Chromium framework and helpers intact.
  dontUnpack = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    prefix="$out/share/backplane"
    build="$prefix/builds/${tag}"
    mkdir -p "$out/bin" "$out/Applications" "$build"
    tar -xzf "$src" -C "$build"
    mv "$build/Backplane.app" "$out/Applications/"
    echo "${tag}" > "$prefix/CURRENT"
    ln -s "builds/${tag}/backplane" "$prefix/backplane"

    # The macOS launcher also enters through builds/<tag>/backplane-gpui.
    mv "$build/backplane-gpui" "$build/backplane-gpui-unwrapped"
    ln -s ${launcher "backplane"} "$out/bin/backplane"
    ln -s ${launcher "builds/${tag}/backplane-gpui-unwrapped"} "$build/backplane-gpui"
    ln -s "$build/backplane-gpui" "$out/bin/backplane-app"
    runHook postInstall
  '';

  meta = {
    description = "Desktop app and local hub for electronics and mechanical design";
    homepage = "https://github.com/BackplaneWorks/Backplane";
    license = lib.licenses.mit;
    mainProgram = "backplane";
    platforms = [ "aarch64-darwin" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
