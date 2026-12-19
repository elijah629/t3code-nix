{ inputs }:
{ config, lib, pkgs, ... }:
let
  cfg = config.programs.t3code;
  system = pkgs.stdenv.hostPlatform.system;
  t3 = import ./packages.nix { inherit pkgs; inherit (cfg) bindPaths; };
  agyBrowser = pkgs.writeShellScriptBin "agy" ''
    exec ${cfg.providers.agy.package}/bin/.agy-wrapped "$@"
  '';
  agyPackage = if cfg.providers.agy.browserLogin then agyBrowser else cfg.providers.agy.package;
  codexIds = lib.optionals cfg.providers.codex.enable cfg.providers.codex.profileIds;
  agyIds = lib.optionals cfg.providers.agy.enable cfg.providers.agy.profileIds;
  # The native Home Manager module recursively merges these fields into the local
  # settings file. No account state, usage access, or secrets are copied to Nix.
  instances =
    lib.genAttrs codexIds (_: {
      driver = "codex";
      config.binaryPath = lib.getExe' cfg.providers.codex.package "codex";
    })
    // lib.genAttrs agyIds (_: {
      driver = "antigravity";
      config.binaryPath = lib.getExe' agyPackage "agy";
    });
  direnvConfig = pkgs.writeTextDir "direnvrc" ''
    source "${pkgs.nix-direnv}/share/nix-direnv/direnvrc"
    ${lib.optionalString (!cfg.direnv.allowFallback) "nix_direnv_disallow_fallback"}
  '';
  toolPackages = cfg.extraPackages ++ lib.optional cfg.direnv.enable pkgs.direnv;
  home = config.home.homeDirectory;
  codexHome = if lib.hasPrefix "~/" cfg.providers.codex.home then
    "${home}/${lib.removePrefix "~/" cfg.providers.codex.home}" else cfg.providers.codex.home;
  profileIdsType = lib.types.listOf (lib.types.strMatching "[a-zA-Z][a-zA-Z0-9_-]{0,63}");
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
          --prefix PATH : ${quote (lib.makeBinPath toolPackages)} \
          --set-default SSL_CERT_FILE ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt \
          ${lib.optionalString cfg.useRuntimeDirForSockets "--run 'if [ -n \"$XDG_RUNTIME_DIR\" ] && [ -d \"$XDG_RUNTIME_DIR\" ] && [ -O \"$XDG_RUNTIME_DIR\" ]; then export TMPDIR=\"$XDG_RUNTIME_DIR\"; fi'"} \
          ${lib.optionalString (cfg.providers.codex.enable && cfg.providers.codex.home != null) "--set CODEX_HOME ${quote codexHome}"} \
          ${lib.optionalString (cfg.providers.agy.enable && cfg.providers.agy.fileTokenStorage) "--set AGY_CLI_FORCE_FILE_TOKEN_STORAGE 1"} \
          ${lib.optionalString cfg.direnv.enable "--set-default DIRENV_CONFIG ${quote (toString direnvConfig)}"} \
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
    direnv = {
      enable = lib.mkEnableOption "T3-only nix-direnv support";
      allowFallback = lib.mkOption { type = lib.types.bool; default = false; description = "Allow nix-direnv to reuse an older environment when its reload fails."; };
    };
    providers.codex = {
      enable = lib.mkEnableOption "the T3-only Codex CLI";
      package = lib.mkOption { type = lib.types.package; default = pkgs.codex; description = "Codex CLI package to expose to T3."; };
      profileIds = lib.mkOption { type = profileIdsType; default = [ "codex" ]; description = "T3 provider profile IDs that use this exact Codex binary. Existing profile state is preserved."; };
      home = lib.mkOption { type = lib.types.nullOr lib.types.str; default = "${home}/.t3/codex-home"; description = "Codex state directory. Use an existing path to preserve a running setup, or null to leave CODEX_HOME unset by this module."; };
    };
    providers.agy = {
      enable = lib.mkEnableOption "the T3-only Antigravity CLI";
      package = lib.mkOption { type = lib.types.package; default = pkgs.antigravity-cli; description = "Antigravity CLI package to expose to T3."; };
      profileIds = lib.mkOption { type = profileIdsType; default = [ "antigravity" ]; description = "T3 provider profile IDs that use this exact Antigravity binary. Existing profile state is preserved."; };
      browserLogin = lib.mkOption { type = lib.types.bool; default = false; description = "Use the unwrapped binary of the bundled AGY package to allow browser login. For another package, leave this off unless it provides bin/.agy-wrapped."; };
      fileTokenStorage = lib.mkOption { type = lib.types.bool; default = false; description = "Opt into the Antigravity CLI's file-backed token storage. Token contents remain outside Nix."; };
    };
  };
  config = lib.mkIf config.programs.t3code.enable {
    assertions = [
      { assertion = lib.intersectLists codexIds agyIds == [ ]; message = "Codex and Antigravity profile IDs must be distinct."; }
      { assertion = system == "x86_64-linux"; message = "t3code-nix currently supports x86_64-linux only."; }
      { assertion = cfg.desktop.enable || cfg.cli.enable; message = "Enable at least one T3 launcher."; }
      { assertion = lib.all (name: builtins.match "[A-Za-z_][A-Za-z0-9_]*" name != null) (builtins.attrNames cfg.environment);
        message = "T3 environment variable names must be valid shell identifiers."; }
    ];
    programs.t3code.package = lib.mkDefault wrapped;
    programs.t3code.userSettings = lib.mkIf (instances != { }) { providerInstances = instances; };
    xdg.mimeApps = lib.mkIf cfg.desktop.enable {
      associations.added."x-scheme-handler/t3code" = [ "t3code.desktop" ];
      defaultApplications."x-scheme-handler/t3code" = [ "t3code.desktop" ];
    };
  };
}
