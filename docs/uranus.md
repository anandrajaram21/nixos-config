# uranus

M1 MacBook Pro, nix-darwin, run headless with the lid closed. Runs T3
Code, Xcode and the iOS Simulator for remote iOS builds, and CLIProxyAPI for
both Macs. Reached over Tailscale.

## Setup

Follow [mercury's setup](mercury.md#new-mac-setup) with
`./scripts/mac-setup.sh uranus`, then:

- Antigravity's sign-in in T3 opens a browser on uranus: use Screen Sharing,
  or copy
  `~/.t3/userdata/providers/antigravity/*/antigravity-acp/antigravity-oauth-token`
  from mercury.
- Pick Helium as the default browser in System Settings (no Velja here).
- Run `cua-driver permissions grant` from Screen Sharing, not SSH, so you can
  answer its prompts.
- Set up Xcode:

  ```bash
  sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
  sudo xcodebuild -license accept
  sudo xcodebuild -runFirstLaunch
  xcodebuild -downloadPlatform iOS
  ```

  Then sign in under Xcode → Settings → Accounts.
- Allow full disk access for Remote Login (System Settings → General →
  Sharing → Remote Login (i)), or `darwin-rebuild switch` fails over SSH.

## Access

```bash
ssh uranus
open vnc://uranus   # for sign-ins and permission prompts
```

If Remote Management is on (System Settings → General → Sharing), it
decides who can use Screen Sharing. Activation grants the owner full access,
but macOS only lets you turn Remote Management on or off by hand.

Vorssaint keeps it awake with the lid closed. Auto-login is off, so after a
reboot nothing runs until someone logs in (Screen Sharing over the LAN;
Tailscale is down until then).

## CLIProxyAPI

Served at `https://cliproxy.<homeDomain>` over Tailscale only: Caddy
(`caddy-mac.nix`) on 443 with a Cloudflare DNS wildcard cert, proxying to
CLIProxyAPI (`cliproxyapi-mac.nix`) on `127.0.0.1:8317`. A Cloudflare `A`
record for `*.home` points at uranus's Tailscale IP, unproxied.

Sign in accounts on uranus:

```bash
cliproxyapi -config ~/.cli-proxy-api/config.yaml -claude-login
cliproxyapi -config ~/.cli-proxy-api/config.yaml -codex-device-login
```

The config is regenerated on every start, so change settings in Nix.
Logs are in `~/Library/Logs/`. Restart with
`sudo launchctl kickstart -k system/org.nixos.cliproxyapi` (or
`org.nixos.caddy`).

## Oh My CPA

Console at `https://omc.<homeDomain>`, signed in with the management key.

> [!CAUTION]
> `~/.oh-my-cpa/oh-my-cpa.db` is encrypted with `~/.oh-my-cpa/master-key`.
> Back them up together. Never downgrade: an older version can't open a
> migrated database.
