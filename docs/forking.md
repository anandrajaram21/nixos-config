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
| `homeDomain` | The domain saturn serves its services under (`https://<name>.<homeDomain>`), and that Macs reach CLIProxyAPI at. Leave it out if you don't run a server, and remove `cliproxy.url` from your Mac host |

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
   multi-line value). If you use CLIProxyAPI, it also needs
   `cliproxyapi_api_key`.
5. Delete `~/Downloads/github` and `github.pub` once they're in sops and
   GitHub.

Host-only secrets (such as saturn's Cloudflare token) go in
`secrets/<host>.yaml`. The host's guide lists what it needs.

## 4. Set up your hosts

`mercury` (a Mac) and `saturn` (a home server) are the original owner's
machines. Use them as examples: copy one, rename it, and change what doesn't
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
4. Remove the original owner's settings: `cliproxy.url`, the 4-hour
   screen-lock password delay (`askForPasswordDelay`), and in the Home
   Manager block, the `~/Life` folders and the `saturn` SSH alias.
5. mercury's `system.stateVersion` and `home.stateVersion` are recent, so a
   new Mac can keep them. Don't change them after the first switch.
6. Look through `modules/mac/defaults.nix` (Dock, trackpad, keyboard, menu
   bar), `modules/cli/` (shell, git, editor, coding agents) and the app
   settings in `modules/apps/`. They hold the original owner's preferences;
   change them to yours.

### A NixOS server

saturn's host file is tied to its hardware. Start from it, but expect to
change most of it.

1. Copy `hosts/saturn` to `hosts/<name>`, and set `networking.hostName`.
2. Replace `hardware-configuration.nix` with one made on your machine:
   `nixos-generate-config --no-filesystems --show-hardware-config > hardware-configuration.nix`.
   Set `system.stateVersion` and `home.stateVersion` to the NixOS release
   you install (for example `"26.11"`), and don't change them afterwards.
3. In `disko.nix`, set `device` to your system disk's
   `/dev/disk/by-id/...` path. disko erases this disk when you install.
4. Remove what's specific to saturn:
   - the NVIDIA overrides and the `hardware/nvidia.nix` import, unless you have an
     NVIDIA GPU (see [saturn](saturn.md#nvidia-driver))
   - the `ScoobyDoo` disk mounts. The media services expect their files at
     `media.dataDir` (`/data`); mount your own data disk there, or remove the
     media services.
   - the Beszel `KEY`, the Homepage disk widget, the SSH key in
     `openssh.authorizedKeys` (put your own there), the LAN interface name
     for Jellyfin and the CLIProxyAPI panel fork.
5. Set `homeDomain` in `owner.nix` to a domain you control on Cloudflare
   (the host passes it to `homeProxy.domain`), and follow
   [saturn's services section](saturn.md#services) for the DNS record and
   the `cloudflare_api_token` secret. Without a domain, remove `caddy.nix`
   and the services.
6. In `flake.nix`, add `nixosConfigurations.<name> = mkNixos "<name>";`.
7. Install it by following [saturn's install steps](saturn.md#installing)
   with your host's name. After the first boot, add the host's age key to
   `.sops.yaml` and re-encrypt (see
   [Adding a host's key](secrets.md#adding-a-hosts-key)).

[Adding a host](adding-a-host.md) has the full checklist for new hosts.

### Job hunt

saturn runs a weekly job-search digest (`modules/services/jobhunt.nix`).
It is personal: the career profile is `pkgs/jobhunt/profile.toml`, the
resume is a file on the server, and `secrets/jobhunt.yaml` holds the
Firecrawl key, the chat-model key, and the SMTP password. The committed
file is a placeholder. The digest is sent to `owner.email`.

After you copy saturn, either turn it off or replace it. To turn it off,
set `services.jobhunt.enable = false` and delete the three
`sops.secrets.firecrawl_api_key`, `deepseek_api_key`, and
`jobhunt_smtp_password` lines in the host file. Leaving those lines makes
the build expect `secrets/jobhunt.yaml`. To keep it, replace the profile,
put your own resume at `/var/lib/jobhunt/resume.tex`, and replace the
three values in `secrets/jobhunt.yaml` (re-encrypt it to your own age
keys).
The program refuses to email any address other than the one in
`services.jobhunt.smtp.to`.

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
