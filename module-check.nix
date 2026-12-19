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
          providers.agy = { enable = true; browserLogin = true; };
        };
      }
    ];
  };
  wrapped = hm.config.programs.t3code.package;
  service = hm.config.systemd.user.services.t3code.Service.ExecStart;
in
assert hm.config.programs.t3code.providers.codex.enable;
assert hm.config.programs.t3code.userSettings.enableProviderUpdateChecks == false;
assert builtins.any (pkgs.lib.hasInfix "/bin/t3 serve") service;
pkgs.runCommand "t3code-module-check" { } ''
  test -x ${wrapped}/bin/t3
  test -x ${wrapped}/bin/t3code-desktop
  test -x ${wrapped}/bin/t3-code
  test -x ${inputs.agy-cli.packages.${pkgs.stdenv.hostPlatform.system}.antigravity-cli}/bin/.agy-wrapped
  grep -q CODEX_HOME ${wrapped}/bin/t3
  grep -q 'x-scheme-handler/t3code' ${wrapped}/share/applications/t3code.desktop
  touch "$out"
''
