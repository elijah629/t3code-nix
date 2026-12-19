{ pkgs, inputs }:
let
  evaluated = pkgs.lib.evalModules {
    specialArgs = { inherit pkgs; };
    modules = [
      (import ./home-module.nix { inherit inputs; })
      ({ lib, ... }: {
        options = {
          home.homeDirectory = lib.mkOption { type = lib.types.str; };
          home.packages = lib.mkOption { type = lib.types.listOf lib.types.package; };
          xdg.mimeApps = lib.mkOption { type = lib.types.attrs; };
          assertions = lib.mkOption { type = lib.types.listOf lib.types.attrs; default = [ ]; };
        };
        config = {
          home.homeDirectory = "/home/demo";
          programs.t3code = {
            enable = true;
            providers.codex.enable = true;
            providers.agy = { enable = true; browserLogin = true; };
          };
        };
      })
    ];
  };
  wrapped = builtins.head evaluated.config.home.packages;
in
assert builtins.all (v: v.assertion) evaluated.config.assertions;
pkgs.runCommand "t3code-module-check" { } ''
  test -x ${wrapped}/bin/t3
  test -x ${wrapped}/bin/t3code-desktop
  test -x ${wrapped}/bin/t3-code
  test -x ${inputs.agy-cli.packages.${pkgs.stdenv.hostPlatform.system}.antigravity-cli}/bin/.agy-wrapped
  grep -q CODEX_HOME ${wrapped}/bin/t3
  grep -q 'x-scheme-handler/t3code' ${wrapped}/share/applications/t3code.desktop
  touch "$out"
''
