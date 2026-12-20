[← README](../README.md)

# Using this config yourself

How to fork this repo and make it set up your own machines. Most of the
config is shared modules, which work for anyone. The parts that belong to the
original owner are `owner.nix`, the secrets and the hosts.

**Contents:** [Before you start](#before-you-start) · [1. Fork and clone](#1-fork-and-clone) · [2. Edit owner.nix](#2-edit-ownernix) · [3. Make your keys and secrets](#3-make-your-keys-and-secrets) · [4. Set up your hosts](#4-set-up-your-hosts) · [5. Check and apply](#5-check-and-apply) · [Keeping up with this repo](#keeping-up-with-this-repo)

## Before you start

You need:

- A Mac (Apple Silicon) or a machine you can install NixOS on.
- A GitHub account, for the fork and the SSH key git signs commits with.
- Nix, to run the checks before applying anything. On a new Mac,
  `scripts/mac-setup.sh` installs it.

## 1. Fork and clone

Fork the repo on GitHub, then clone your fork over HTTPS. The SSH key comes
from the secrets you make in step 3, so SSH doesn't work yet.

## 2. Edit owner.nix

`owner.nix` holds everything about you that isn't tied to one machine. Every
host reads it.

| Field | Used for |
|---|---|
| `username` | The user account on every host, its home directory, its shell, who owns the secrets, and the user services run as |
| `fullName`, `email` | git's commit author |
| `sshSigningKey` | The public half of your GitHub SSH key (step 3), so git can verify your signed commits |
| `timeZone` | Every host's time zone, for example `Europe/London`. A host can set its own `time.timeZone` instead |
| `homeDomain` | The domain services are served under (`https://<name>.<homeDomain>`, through `caddy.nix` or `caddy-mac.nix`), such as CLIProxyAPI on uranus. Leave it out if you don't run any |

Set `username` to the account you log in with. On a Mac, nix-darwin manages
an existing account and doesn't create it.

## 3. Make your keys and secrets

The files in `secrets/` are encrypted for the original owner's keys, so you
can't read them. Replace them with your own. [Secrets](secrets.md) explains
how the keys work.

Make the keys outside the repo, so they can't be committed by accident.

1. Make a personal age key and keep a copy somewhere safe, such as a password
   manager:

   ```bash
   nix shell nixpkgs#age -c age-keygen -o ~/Downloads/keys.txt
   ```

   On a Mac, `mac-setup.sh` moves it from `~/Downloads/keys.txt` into place.
   On Linux, put it at `~/.config/sops/age/keys.txt` to edit secrets there.
2. Make an SSH key for GitHub, and add the `.pub` file to GitHub twice: as an
   authentication key and as a signing key. Put the `.pub` contents in
   `owner.sshSigningKey`.

   ```bash
   ssh-keygen -t ed25519 -f ~/Downloads/github -C you@example.com
   ```

3. In `.sops.yaml`, replace the keys with your age public key (the
   `# public key:` line in `keys.txt`). Remove the host keys for now; each
   NixOS host's key is added when it's installed.
4. Delete the old `secrets/*.yaml` and make your own:

   ```bash
   rm secrets/*.yaml
   nix shell nixpkgs#sops -c sops secrets/common.yaml
   ```

   `common.yaml` needs `github_ssh_key` (the private key from step 2, as a
   multi-line value), and `server_ssh_key`, the private key you SSH to your
   other hosts with (make one the same way; its `.pub` goes in each server's
   `authorizedKeys`). If you use CLIProxyAPI, it also needs
   `cliproxyapi_api_key` and `cliproxyapi_management_key`, and
   `cloudflare_api_token` for its domain (see
   [CLIProxyAPI](uranus.md#cliproxyapi)).
5. Delete `~/Downloads/github` and `github.pub` once they're in sops and
   GitHub.

Host-only secrets (such as a server's Cloudflare token) go in
`secrets/<host>.yaml`. The host's guide lists what it needs.

## 4. Set up your hosts

`mercury` and `uranus` (both Macs) are the original owner's machines. Use them as examples: copy one, rename it, and change what doesn't
fit. Delete the ones you don't use, from `hosts/` and from `flake.nix`.

A host is named after the machine's hostname. The `just` commands build the
host with the same name as the machine they run on.

### A Mac

1. Copy `hosts/mercury` to `hosts/<name>`, and set `networking.hostName` and
   `networking.computerName` to `<name>`.
2. In `flake.nix`, add `darwinConfigurations.<name> = mkDarwin "<name>";`.
3. Pick the apps: remove the imports you don't want from the host, and add
   any from `modules/apps/` and `modules/cli/`. Each switch uninstalls
   Homebrew packages the config doesn't list (see
   [mercury](mercury.md#installing-apps)).
4. Remove the original owner's settings: the 4-hour screen-lock password
   delay (`askForPasswordDelay`) and, in the Home Manager block, the `~/Life`
   folders. `cliproxy.url` points the coding agents at CLIProxyAPI, which
   uranus runs (`services/caddy-mac.nix` and `services/cliproxyapi-mac.nix`).
   To use it, import both on one Mac, set `homeProxy.domain` there, and set
   `cliproxy.url` on each Mac (see [CLIProxyAPI](uranus.md#cliproxyapi));
   otherwise remove `cliproxy.url`.
5. mercury's `system.stateVersion` and `home.stateVersion` are recent, so a
   new Mac can keep them. Don't change them after the first switch.
6. Look through `modules/mac/defaults.nix` (Dock, trackpad, keyboard, menu
   bar), `modules/cli/` (shell, git, editor, coding agents) and the app
   settings in `modules/apps/`. They hold the original owner's preferences;
   change them to yours.

### A NixOS server

No host runs NixOS right now, but the modules for one are kept:
`base/nixos.nix`, `base/server.nix`, `hardware/nvidia.nix`, and the services
in `modules/services/` (served through `caddy.nix` at
`https://<name>.<homeDomain>`). Follow [Adding a host](adding-a-host.md) to
write the host. The original owner's last server config, its install steps
and its service setup guides are in the git history, in the commit before
`hosts/saturn` was removed.

[Adding a host](adding-a-host.md) has the full checklist for new hosts.

## 5. Check and apply

Commit or `git add` your changes first; flakes only see tracked files. If
`just` isn't installed yet, start a shell with it using `nix shell nixpkgs#just`.
Then:

```bash
just fmt        # format
just check      # evaluate every host
just eval-all   # print every host's drvPath
```

To apply:

- A new Mac: run `./scripts/mac-setup.sh` (see
  [Setting up a new Mac](mercury.md#setting-up-a-new-mac)). After that, use
  `just switch`.
- A NixOS machine: install it as in step 4, then use `just switch` on it.

Then search for anything personal left over (user name, domain, tailnet name),
and change what you find:

```bash
grep -rn -e altf4 -e anandrajaram -e onca-minor --exclude-dir=.git .
```

Update the README and `docs/` to describe your machines. `AGENTS.md` is
generic, so it can stay as it is.

## Keeping up with this repo

To pull later changes from the original repo, add it as a remote and merge:

```bash
git remote add upstream https://github.com/anandrajaram21/nixos-config.git
git fetch upstream
git merge upstream/main
```

Conflicts are most likely in `owner.nix`, `hosts/`, `.sops.yaml` and
`secrets/`. Keep your version of those.
