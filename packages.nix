{ pkgs, bindPaths ? [ ] }:
let
  release = builtins.fromJSON (builtins.readFile ./release.json);
  inherit (release) version;
  extraBwrapArgs = pkgs.lib.concatMap (p: [ "--bind-try" p p ]) bindPaths;
  desktopArgs = {
    pname = "t3code-desktop";
    inherit version;
    src = pkgs.fetchurl { inherit (release.desktop) url hash; };
  };
  extracted = pkgs.appimageTools.extract desktopArgs;
  cliFiles = pkgs.stdenvNoCC.mkDerivation {
    pname = "t3code-cli-files";
    inherit version;
    src = pkgs.fetchurl { inherit (release.cli) url hash; };
    dontFixup = true;
    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -r . "$out/"
      test -x "$out/t3"
      runHook postInstall
    '';
  };
in {
  desktop = pkgs.appimageTools.wrapType2 (desktopArgs // {
    inherit extraBwrapArgs;
    extraPkgs = pkgs: [ pkgs.libsecret pkgs.openssl ];
    extraInstallCommands = ''
      install -Dm644 ${extracted}/t3code.desktop "$out/share/applications/t3code.desktop"
      substituteInPlace "$out/share/applications/t3code.desktop" \
        --replace-fail "Exec=AppRun %U" "Exec=t3code-desktop %U"
      install -Dm644 ${extracted}/t3code.png "$out/share/icons/hicolor/512x512/apps/t3code.png"
      ln -s t3code-desktop "$out/bin/t3-code"
    '';
  });
  cli = pkgs.buildFHSEnv {
    name = "t3";
    inherit extraBwrapArgs;
    runScript = "${cliFiles}/t3";
    targetPkgs = p: [ p.stdenv.cc.cc.lib p.openssl p.zlib ];
  };
}
