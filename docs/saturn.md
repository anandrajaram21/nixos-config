[← README](../README.md)

# saturn

Headless home server: NixOS on an old gaming laptop, managed over SSH.

**Contents:** [Hardware](#hardware) · [Access](#access) · [Everyday use](#everyday-use) · [Services](#services) · [Storage](#storage) · [Installing](#installing) · [NVIDIA driver](#nvidia-driver) · [Known issues](#known-issues)

See also [Media setup](saturn-media-setup.md), [Monitoring](saturn-monitoring.md)
and [Secrets](secrets.md).

## Hardware

| Part | Details |
|---|---|
| CPU | Intel Core i7-8750H (UHD 630 iGPU) |
| GPU | NVIDIA GTX 1060 Mobile (Pascal); the HDMI port is wired to it |
| System disk | Intel NVMe 256 GB (`nvme0n1`), managed by disko |
| Data disk | NTFS HDD labelled `ScoobyDoo` (see [Storage](#storage)) |
| Boot | UEFI, systemd-boot |

The laptop's screen has been removed, and the BIOS and boot menu don't show
over HDMI. The Linux console shows up once the kernel has loaded, so nothing
that needs input at boot (BIOS settings, picking a boot entry) is possible.

## Access

- SSH: `ssh altf4@192.168.0.69`, keys only; root login is disabled.
- `sudo` asks for altf4's password.
- The login shell is fish.

## Everyday use

Run these on saturn from the clone in `~/nixos-config`. They build the host
named after the machine's hostname. `just` lists every command.

```bash
just switch     # apply config changes
just boot       # build now, use it from the next boot
just update     # update all inputs (then run just switch)
just rollback   # go back to the previous generation
just gc         # delete generations older than 30 days (also runs weekly)
```

Flakes only see files that git tracks, so `git add` new files before
rebuilding.

Before committing, format and check that every host still evaluates:

```bash
just fmt        # nix fmt
just check      # evaluates every host
just eval-all   # prints every host's drvPath
```

Each rebuild adds an entry to the boot menu (the last 10 are kept). The menu
can't be seen on saturn, so to go back, run `just rollback` over SSH,
or choose the entry for the next boot with
`sudo bootctl set-oneshot <entry>.conf`.

## Services

Each service in `modules/services/` is served at
`https://<name>.<domain>` (`<domain>` is `homeDomain` in `owner.nix`), and
only reachable over Tailscale:

```text
tailnet device → <name>.<domain> → saturn's Tailscale IP:443 → Caddy → 127.0.0.1:<port>
```

| Name | What it does |
|---|---|
| `jellyfin` | Plays the library; transcodes with NVENC on the GTX 1060 |
| `seerr` | Requests for movies and TV |
| `sonarr`, `radarr`, `lidarr` | TV, movies and music: find releases and import them into the library |
| `prowlarr` | Indexers for the three above (FlareSolverr on `localhost:8191` handles Cloudflare) |
| `bazarr` | Subtitles for Sonarr and Radarr |
| `qbittorrent` | Torrent client |
| `slskd` | Soulseek client. Soularr (no UI) uses it every 5 minutes to find albums Lidarr wants |
| `homepage` | Start page with a link and up/down status for each service, plus CPU, memory and disk |
| `beszel` | CPU, memory, disk, network, GPU and container history, with alerts |
| `scrutiny` | Disk health from SMART data |
| `cliproxy` | CLIProxyAPI: one API endpoint for several AI subscriptions (admin page at `/management.html`) |
| `omc` | Oh My CPA: console for CLIProxyAPI with request records, costs and insights |

OpenBot also runs on saturn, without an address of its own (see [OpenBot](#openbot)).

Nix only installs and runs the services. Each app's own settings (folders,
download clients, connections between apps, logins) are set in its web UI and
stored in `/var/lib/<app>` on saturn, so they only need setting again after a
reinstall. [Media setup](saturn-media-setup.md) and
[Monitoring](saturn-monitoring.md) go through them.

How the addresses work:

- DNS: a Cloudflare `A` record points `*.home` at saturn's Tailscale IP
  (`tailscale ip -4`, currently `100.95.91.64`), with proxying off (grey
  cloud). That address only works inside the tailnet.
- HTTPS: Caddy gets one wildcard certificate through a Cloudflare DNS
  challenge, using `cloudflare_api_token` from `secrets/saturn.yaml` (an "Edit
  zone DNS" token for this zone only). Nothing needs to be reachable from the
  internet, and public certificate logs don't list the service names. Unknown
  names get no response, and ports 80 and 443 are only open on `tailscale0`.
- To add a service, write a module in `modules/services/` that enables
  it and sets `homeProxy.routes.<name> = <port>;`, and import it from the
  host. The DNS record and certificate already cover the new name.

Some ports are also open outside Tailscale:

- Jellyfin listens on the LAN at `http://192.168.0.69:8096` (plain HTTP) for
  the TV. Add it on the TV by address; autodiscovery doesn't work.
- qBittorrent's peer port 6881 (TCP and UDP) and Soulseek's 50300. They're
  only reachable from the internet if the router forwards them to
  192.168.0.69.

To check that it works, from a tailnet device:
`dig +short jellyfin.<domain>` should return the Tailscale IP,
and `curl -I https://jellyfin.<domain>` should succeed with a
valid certificate. Certificate errors show up in `journalctl -u caddy`.

### Oh My CPA

[Oh My CPA](https://github.com/WizisCool/oh-my-cpa) is a web console for
CLIProxyAPI at `https://omc.<domain>`. Sign in with
`cliproxyapi_management_key`. `oh-my-cpa.nix` runs the prebuilt release
binary, turns on CLIProxyAPI's usage statistics and lets the console read its
`usage` stream, so it keeps a record of every request (tokens, latency, cost
from OpenRouter prices). Only one program can read that stream. Records that
arrive while the console is down are kept by CLIProxyAPI for up to an hour.

Its database is `/var/lib/oh-my-cpa/oh-my-cpa.db`, encrypted with the key in
`/var/lib/oh-my-cpa/master-key`, which the service creates on first start.
Back up both together: the database can't be read without that key. The
console's own updater is off; to upgrade, change `version` and `hash` in the
module. Settings made in the console (pricing, retention, routing) are stored
in its database.

Before Oh My CPA, a small collector stored usage in
`/var/lib/cliproxy-usage/usage.sqlite3`. It no longer runs; the file can be
deleted once its history isn't needed.

### OpenBot

[OpenBot](https://openbot.run) runs a team of coding agents (Claude Code,
Codex, Gemini, OpenCode and others) in one workspace. `openbot.nix` runs its
official container (`ghcr.io/openbot-hub/openbot`) as a self-hosted server.
It has no web UI and opens no port, so it has no `<name>.<domain>` address:
the desktop app, the phone app and `https://openbot.run/app` reach it through
the OpenBot account service. It's free for personal, noncommercial use
(PolyForm Noncommercial).

After the first switch, sign the server in to your OpenBot account. It asks
for your email and the code sent to it:

```sh
sudo podman exec -it openbot openbot login --name saturn
```

Then connect providers (Claude, Codex and others) from the app, in the
server's provider settings. `sudo podman exec openbot openbot status` shows
the version and sign-in, and `journalctl -u podman-openbot` the logs.

Everything (database, provider sign-ins, agent workspaces, and the keyring
that encrypts them) is in the podman volume `openbot-data`. Back it up as one
unit, with the container stopped. Agents run any command inside the container
without asking, and the container is the only boundary, so the module mounts
nothing else from the host.

OpenBot doesn't update itself in a container. To upgrade, change `version`
in `openbot.nix` and the `seccomp.json` hash for that tag. Never go back to an
older version: it can't open a database a newer one migrated.

mercury and uranus run the OpenBot Mac app (`modules/apps/openbot-mac.nix`),
signed in to the same account. Each runs its own agents on that Mac and lists
the others as extra servers; agents, conversations and provider sign-ins
aren't shared between them. Its updater is off because Nix installed it, so upgrade it
the same way (`version` and `hash`), and keep both on the same version so the
apps and servers match.

### T3 Code

The T3 Code server is installed and updated by T3's own installer, not by
Nix. `t3code-server.nix` only lets user services run at boot (lingering) and
merges the settings from `t3code-settings.nix` on every switch. Install it once,
as your user (never as root):

```sh
curl -fsSL https://t3.codes/install.sh | T3CODE_CHANNEL=nightly sh
t3 service install     # systemd user service, starts at boot
t3 connect link        # open the URL it prints on any device and enter the code
```

`t3 update` updates it, `t3 service status` shows its health and log path,
and `t3 connect status` shows whether T3 Connect is up.

Don't run `t3 service protect`: it writes to `/etc/systemd`, which is
read-only on NixOS. `t3code-server.nix` sets the same memory protection
instead (memory reserved for your user session, and the out-of-memory killer
picks agents before the T3 server, SSH or Tailscale). The `t3` command is in
`~/.local/bin`, and threads and settings are in `~/.t3/userdata`.

## Storage

> [!CAUTION]
> The `ScoobyDoo` disk (NTFS, UUID `6CA2C4DCA2C4AC40`, currently `sda2`) holds
> data that can't be replaced. Never format, partition, `wipefs` or
> `fsck -y` it, never add it to `disko.nix`, and never force-mount it. Don't
> make more of it writable, or mount other folders on it read-write, without
> the owner's approval.

The disk is mounted once, read-write with ntfs-3g, at `/srv/scoobydoo/disk`
inside a directory only root can open. It's then made available in two
places:

- `/mnt/data`: the whole disk, read-only.
- `/data`: only the disk's `data/` folder (the media), read-write.

Services only see `/data`, and they don't start until it's mounted, so a
missing disk can't fill up the SSD. Jellyfin gets `/data` read-only. Files on
the disk are owned by altf4 and the `media` group, which can write to them,
and every media service runs in that group.

```text
/data/
├── torrents/{movies,tv,music}     qBittorrent downloads
├── slskd/{downloads,incomplete}   Soulseek downloads
└── media/{movies,tv,music}        the library Jellyfin reads
```

Downloads and the library are on the same filesystem, so Sonarr, Radarr and
Lidarr import with hardlinks: it's instant and doesn't use extra space. This
is the layout from the
[TRaSH Guides](https://trash-guides.info/File-and-Folder-Structure/), so
their guides apply as written.

App databases, which hold every app's settings, are on the SSD in
`/var/lib/<app>`.

If Windows left the disk hibernated or not cleanly unmounted, ntfs-3g won't
mount it read-write, and `/mnt/data`, `/data` and the media services stay
down. Fix it from Windows (shut down fully, don't hibernate) instead of
forcing the mount.

## Installing

> [!CAUTION]
> Step 1 erases every disk listed in `hosts/saturn/disko.nix`. Only run it to
> reinstall. To mount an existing install without erasing it, use
> `--mode mount` instead of `destroy,format,mount`.

Boot the NixOS minimal ISO in UEFI mode, then:

```bash
# 0. Get this repo onto the installer (git clone, or scp from another machine)
cd nixos-config

# 1. Partition, format and mount the SSD at /mnt
sudo nix --extra-experimental-features "nix-command flakes" \
  run github:nix-community/disko -- --mode destroy,format,mount --flake .#saturn

# 2. Install the system and bootloader
sudo nixos-install --flake .#saturn --no-root-passwd

# 3. Set the user password (needed for sudo; SSH uses keys)
sudo nixos-enter --root /mnt -c 'passwd altf4'

# 4. Remove the USB stick and reboot
```

Use disko with `--flake` as shown. Without it, disko uses the installer's
channel and can take a very long time downloading dependencies.

After the first boot, over SSH:

1. Secrets: the new install has a new SSH host key, so sops can't decrypt
   anything yet. Update saturn's age key in `.sops.yaml` and re-encrypt (see
   [Secrets](secrets.md)), then rebuild.
2. Tailscale: run `sudo tailscale up` and open the link it prints.
3. GitHub CLI and coding agents: run `gh auth login`, then sign in to Claude
   Code, OpenCode, Grok Build (`grok`) and Antigravity CLI (`agy`).
4. Services: if saturn's Tailscale IP changed, update the `*.home` record in
   Cloudflare. Then follow [Media setup](saturn-media-setup.md).
5. T3 Code: install the server and start it as a service (see
   [T3 Code](#t3-code)).

## NVIDIA driver

`modules/hardware/nvidia.nix` replaces nouveau with the NVIDIA driver. After a
rebuild (which builds the kernel module), reboot and check it with
`nvidia-smi`.

The module defaults to the open kernel modules and the `stable` driver, which
work on Turing and newer GPUs. The GTX 1060 is older (Pascal), so
`hosts/saturn/default.nix` changes both: `hardware.nvidia.open = false`,
because the open modules need Turing or newer, and the `legacy_580` driver,
because 580 is the last driver series that supports Pascal. CUDA 13 also
dropped Pascal, so CUDA programs such as Ollama need a CUDA 12 build.

Unfree packages have to be listed by name in `allowedUnfreePackages`.
`nvidia.nix` lists the driver; add others (such as CUDA) there.

Jellyfin transcodes with NVENC on the GTX 1060 (turned on in its dashboard,
see [Media setup](saturn-media-setup.md)).

## Known issues

### nouveau hangs when the GPU wakes up

With nouveau, the GTX 1060 drives the console over HDMI. If the GPU powers
down (for example when the monitor switches to another input) and is later
woken up, nouveau deadlocks while holding the console lock. After that,
anything that uses a terminal hangs: the console, `sudo` on the console,
systemd units, and Nix builds.

- On the installed system, `boot.kernelParams = [ "nouveau.runpm=0" ]` keeps
  the GPU from powering down. It's only set when nouveau is in use, i.e. when
  `modules/hardware/nvidia.nix` isn't imported.
- On the installer, while the console still works, run
  `echo on | sudo tee /sys/bus/pci/devices/0000:01:00.0/power/control` before
  switching the monitor's input or running anything that scans PCI devices
  (like `lspci`).
- Once it's stuck, the hung processes can't be killed. Reboot with
  `echo b > /proc/sysrq-trigger`.

### Slow downloads from cache.nixos.org

Some cache.nixos.org servers are sometimes slow from this network. If an
install or rebuild gets stuck on `copying path ... from
'https://cache.nixos.org'`, restart it. Finished downloads are kept, and a new
connection usually goes to a faster server.
