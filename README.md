# t3code-nix

T3 Code desktop and CLI for **x86_64-linux**, with optional Codex and Google Antigravity CLIs scoped to T3. No provider accounts, tokens, T3 user data, or network services are configured by the module.

```nix
# In your flake inputs:
t3code-nix = {
  url = "github:elijah629/t3code-nix";
  inputs.nixpkgs.follows = "nixpkgs";
  inputs.home-manager.follows = "home-manager";
};
```

```nix
# In a Home Manager configuration that receives inputs:
{ inputs, pkgs, ... }:
{
  imports = [ inputs.t3code-nix.homeModules.default ];

  programs.t3code = {
    enable = true;
    nix = {
      providers.codex.enable = true;
      providers.agy.enable = true;
      extraPackages = with pkgs; [ git openssh xdg-utils ripgrep jq ];
    };

    # Optional native Home Manager options. Leave unset to keep app-managed state.
    # userSettings.enableProviderUpdateChecks = false;
    # server.enable = true;
    # server.extraArgs = [ "--host" "127.0.0.1" "--port" "3773" ];
  };
}
```

For Home Manager integrated into NixOS, add the module under your Home Manager user's `imports`, not the top-level NixOS `imports`. To use packages without the module, run `nix run github:elijah629/t3code-nix` or `nix run github:elijah629/t3code-nix#cli -- --help`.

Requires a Home Manager version that includes its native `programs.t3code` module. This flake extends that module rather than replacing it; all native options remain available, including `userSettings`, `clientSettings`, `keybindings`, `themes`, and the user service with `server.extraArgs` and `server.environmentFile`. Do not run a desktop-owned backend and a headless backend on the same port and state simultaneously. The module does not manage settings or start a service unless the host opts in. Put no secrets in declarative settings.

| Option under `programs.t3code.nix` | Purpose |
| --- | --- |
| `desktop.enable`, `cli.enable` | Install either launcher or both (default: both). |
| `providers.codex.home` | Defaults to `~/.t3/codex-home`. Point to the existing state directory when migrating; `null` leaves it unset. |
| `providers.codex.package`, `providers.agy.package` | Override a provider package without installing it system-wide. |
| `providers.agy.browserLogin` | Opt into the bundled Antigravity package’s direct launcher for browser login. |
| `providers.agy.fileTokenStorage` | Explicitly opt in to Antigravity’s file-backed credential storage. |
| `extraPackages` | Expose tools on T3’s PATH only; includes Git, SSH, and xdg-utils by default. |
| `bindPaths` | Extra filesystem paths for the launchers’ FHS environment, opt in per host. |
| `useRuntimeDirForSockets` | Use a valid user-owned `XDG_RUNTIME_DIR` for temporary files, if present. |
| `environment` | Non-secret variable overrides. **Values go into the world-readable Nix store.** |

Sign in using T3 or the relevant provider CLI. Existing T3 profiles and session data remain local; this module does not copy or remove them. Remote pairing is configured in T3 itself.

CI checks the launchers, providers, and the Home Manager module. A scheduled workflow checks the latest stable T3 release and provider inputs, builds them, then opens or refreshes an update PR. A maintainer needs to allow GitHub Actions to create PRs in repository settings. Nothing is deployed automatically; after merging an update, consumers can run `nix flake update t3code-nix` in their own flake and review their normal rebuild.
