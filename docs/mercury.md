# mercury

M4 MacBook Air, nix-darwin.

## New Mac setup

1. Sign in to the App Store (`mas` can't).
2. Clone over HTTPS and run `./scripts/mac-setup.sh [host]`. It installs
   Homebrew and Nix, waits for `keys.txt` (the age key) in `~/Downloads`,
   and runs the first switch. Safe to re-run.
3. Sign in: 1Password, Tailscale, `gh auth login`, Claude Code, OpenCode,
   `agy`, T3 Code (and T3 Connect), OpenBot, and the other apps as they ask.
   `claude-work auth login` for the work profile.
4. In T3 Code:
   - Sign in to Antigravity from Settings → Providers, even if `agy` is
     signed in; T3's usage limits need its own token.
   - Paste the CLIProxy management key under Settings → Usage limits:
     `sops -d --extract '["cliproxyapi_management_key"]' secrets/common.yaml | pbcopy`
   - Set server exposure to network-accessible if other devices need it.
5. In Velja, pick Helium as the browser.
6. `wpf setup --autostart` for local WordPress sites.
7. [browse](https://opencode.ai/browse) is installed by hand:
   `curl -fsSL https://opencode.ai/browse/install | bash`.
8. Run `cua-driver permissions grant` and turn on Accessibility and Screen
   Recording for CuaDriver.

## App settings

T3 Code, Hex, Tinycast and Vorssaint settings live in `modules/apps/` and
are written on every switch. Run `just sync` (or `just sync <app>`) to pull
in changes made in the app. Quit Hex before switching.

T3's MCP servers are set next to what they run (`wpf.nix`,
`cua-driver-mac.nix`, `t3code-settings.nix`, the host file) and `just sync` skips them. A switch only
adds or updates them: to remove one, delete it in T3 too. OAuth sign-ins such
as Cloudflare's are done in T3 on each Mac.

Not managed:

- Tinycast: turn on Settings → Backup → Settings File and Import once.
- InputLock: pick the mic and turn on Launch at Login.
- Spaceman: grant Accessibility in its setup tour, then Arrange & start.
  Don't run another window manager alongside it.

## Apps

- GUI apps are Homebrew casks or App Store apps in their own module.
- Homebrew and App Store apps not in the config are removed (or fail the
  switch) on every switch; add them to a module instead of installing by
  hand.
- OpenBot is built by Nix (no cask). Upgrade by changing `version` and
  `hash` in `openbot-mac.nix`; keep both Macs on the same version.
  Gemini in it uses the Nix `agy`; sign in under Server settings → Providers.
- An app that moves from `/Applications/Nix Apps` to a cask needs its
  privacy permissions granted again
  (`tccutil reset All <bundle id>` if a stale entry lingers).
