{ inputs }:
{ config, lib, pkgs, ... }:
let
  cfg = config.programs.t3code;
  system = pkgs.stdenv.hostPlatform.system;
  t3 = import ./packages.nix { inherit pkgs; inherit (cfg) bindPaths; };
  agyBrowser = pkgs.writeShellScriptBin "agy" ''
    exec ${cfg.providers.agy.package}/bin/.agy-wrapped "$@"
  '';
  providerPath = lib.optional cfg.providers.codex.enable cfg.providers.codex.package
    ++ lib.optional cfg.providers.agy.enable (if cfg.providers.agy.browserLogin then agyBrowser else cfg.providers.agy.package);
  home = config.home.homeDirectory;
  quote = lib.escapeShellArg;
  extraEnv = lib.concatStringsSep " " (lib.mapAttrsToList (name: value: "--set ${quote name} ${quote value}") cfg.environment);
  wrapped = pkgs.symlinkJoin {
    name = "t3code";
    meta.mainProgram = if cfg.desktop.enable then "t3code-desktop" else "t3";
    paths = lib.optional cfg.cli.enable t3.cli ++ lib.optional cfg.desktop.enable t3.desktop;
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      if [ -L "$out/bin/t3-code" ]; then
        rm "$out/bin/t3-code"
        ln -s t3code-desktop "$out/bin/t3-code"
      fi
      for executable in t3 t3code-desktop; do
        [ -e "$out/bin/$executable" ] || continue
        wrapProgram "$out/bin/$executable" \
          --prefix PATH : ${quote (lib.makeBinPath (providerPath ++ cfg.extraPackages))} \
          --set-default SSL_CERT_FILE ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt \
          ${lib.optionalString cfg.useRuntimeDirForSockets "--run 'if [ -n \"$XDG_RUNTIME_DIR\" ] && [ -d \"$XDG_RUNTIME_DIR\" ] && [ -O \"$XDG_RUNTIME_DIR\" ]; then export TMPDIR=\"$XDG_RUNTIME_DIR\"; fi'"} \
          ${lib.optionalString (cfg.providers.codex.enable && cfg.providers.codex.home != null) "--set CODEX_HOME ${quote cfg.providers.codex.home}"} \
          ${lib.optionalString (cfg.providers.agy.enable && cfg.providers.agy.fileTokenStorage) "--set AGY_CLI_FORCE_FILE_TOKEN_STORAGE 1"} \
          ${extraEnv}
      done
    '';
  };
in {
  imports = map (path: lib.mkRenamedOptionModule
    ([ "programs" "t3code" "nix" ] ++ path)
    ([ "programs" "t3code" ] ++ path)
  ) [
    [ "desktop" "enable" ]
    [ "cli" "enable" ]
    [ "bindPaths" ]
    [ "extraPackages" ]
    [ "environment" ]
    [ "useRuntimeDirForSockets" ]
    [ "providers" "codex" "enable" ]
    [ "providers" "codex" "package" ]
    [ "providers" "codex" "home" ]
    [ "providers" "agy" "enable" ]
    [ "providers" "agy" "package" ]
    [ "providers" "agy" "browserLogin" ]
    [ "providers" "agy" "fileTokenStorage" ]
  ];
  options.programs.t3code = {
    desktop.enable = lib.mkOption { type = lib.types.bool; default = true; description = "Install the desktop app."; };
    cli.enable = lib.mkOption { type = lib.types.bool; default = true; description = "Install the t3 command."; };
    bindPaths = lib.mkOption { type = lib.types.listOf (lib.types.strMatching "/.*"); default = [ ]; description = "Additional existing absolute paths to bind into the T3 FHS environment."; };
    extraPackages = lib.mkOption { type = lib.types.listOf lib.types.package; default = with pkgs; [ git openssh xdg-utils ]; description = "Tools added to T3's PATH, not installed globally."; };
    environment = lib.mkOption { type = lib.types.attrsOf lib.types.str; default = { }; description = "Non-secret environment values for T3. These are written into the world-readable Nix store."; };
    useRuntimeDirForSockets = lib.mkOption { type = lib.types.bool; default = true; description = "Prefer the user's XDG runtime directory for sockets when available."; };
    providers.codex = {
      enable = lib.mkEnableOption "the T3-only Codex CLI";
      package = lib.mkOption { type = lib.types.package; default = inputs.codex-cli.packages.${system}.codex; description = "Codex CLI package to expose to T3."; };
      home = lib.mkOption { type = lib.types.nullOr lib.types.str; default = "${home}/.t3/codex-home"; description = "Codex state directory. Use an existing path to preserve a running setup, or null to leave CODEX_HOME unset by this module."; };
    };
    providers.agy = {
      enable = lib.mkEnableOption "the T3-only Antigravity CLI";
      package = lib.mkOption { type = lib.types.package; default = inputs.agy-cli.packages.${system}.antigravity-cli; description = "Antigravity CLI package to expose to T3."; };
      browserLogin = lib.mkOption { type = lib.types.bool; default = false; description = "Use the unwrapped binary of the bundled AGY package to allow browser login. For another package, leave this off unless it provides bin/.agy-wrapped."; };
      fileTokenStorage = lib.mkOption { type = lib.types.bool; default = false; description = "Opt into the Antigravity CLI's file-backed token storage. Token contents remain outside Nix."; };
    };
  };
  config = lib.mkIf config.programs.t3code.enable {
    assertions = [
      { assertion = system == "x86_64-linux"; message = "t3code-nix currently supports x86_64-linux only."; }
      { assertion = cfg.desktop.enable || cfg.cli.enable; message = "Enable at least one T3 launcher."; }
      { assertion = lib.all (name: builtins.match "[A-Za-z_][A-Za-z0-9_]*" name != null) (builtins.attrNames cfg.environment);
        message = "T3 environment variable names must be valid shell identifiers."; }
    ];
    programs.t3code.package = lib.mkDefault wrapped;
    xdg.mimeApps = lib.mkIf cfg.desktop.enable {
      associations.added."x-scheme-handler/t3code" = [ "t3code.desktop" ];
      defaultApplications."x-scheme-handler/t3code" = [ "t3code.desktop" ];
    };
  };
}
