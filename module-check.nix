{ pkgs, inputs }:
let
  hm = inputs.home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      (import ./home-module.nix { inherit inputs; })
      {
        home = {
          username = "demo";
          homeDirectory = "/home/demo";
          stateVersion = "26.11";
        };
        programs.t3code = {
          enable = true;
          userSettings.enableProviderUpdateChecks = false;
          server = {
            enable = true;
            extraArgs = [ "--host" "127.0.0.1" "--port" "3773" ];
          };
          providers.codex.enable = true;
          providers.agy = {
            enable = true;
            browserLogin = true;
            package = inputs.agy-cli.packages.${pkgs.stdenv.hostPlatform.system}.antigravity-cli;
            profileIds = [ "antigravity" "antigravity-2" ];
          };
          direnv.enable = true;
          providers.codex.home = "~/.t3/codex-home";
        };
      }
    ];
  };
  wrapped = hm.config.programs.t3code.package;
  settings = hm.config.programs.t3code.userSettings.providerInstances;
  service = hm.config.systemd.user.services.t3code.Service.ExecStart;
in
assert settings.codex.config.binaryPath == pkgs.lib.getExe' pkgs.codex "codex";
assert settings."antigravity-2".driver == "antigravity";
assert pkgs.lib.hasPrefix "/nix/store/" settings."antigravity-2".config.binaryPath;
assert hm.config.programs.t3code.userSettings.enableProviderUpdateChecks == false;
assert builtins.any (pkgs.lib.hasInfix "/bin/t3 serve") service;
pkgs.runCommand "t3code-module-check" { } ''
  test -x ${wrapped}/bin/t3
  test -x ${wrapped}/bin/t3code-desktop
  test -x ${wrapped}/bin/t3-code
  test -x ${inputs.agy-cli.packages.${pkgs.stdenv.hostPlatform.system}.antigravity-cli}/bin/.agy-wrapped
  test -x ${settings.codex.config.binaryPath}
  test -x ${settings."antigravity-2".config.binaryPath}
  grep -q '/home/demo/.t3/codex-home' ${wrapped}/bin/t3
  grep -q DIRENV_CONFIG ${wrapped}/bin/t3
  grep -q 'x-scheme-handler/t3code' ${wrapped}/share/applications/t3code.desktop
  touch "$out"
''
