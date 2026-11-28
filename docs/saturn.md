[← README](../README.md)

# 🪐 saturn

The headless home server: NixOS on an old gaming laptop, managed over SSH.

**Contents:** [Hardware](#hardware) · [Everyday use](#everyday-use) ·
[Services](#services) · [Storage](#storage) · [Fresh install](#fresh-install) ·
[NVIDIA driver](#nvidia-driver) · [Known issues](#known-issues)

**Related:** [🎬 Media setup](saturn-media-setup.md) ·
[📈 Monitoring](saturn-monitoring.md) · [🔐 Secrets](secrets.md)

## Hardware

| Part | Details |
|---|---|
| CPU | Intel Core i7-8750H (UHD 630 iGPU) |
| GPU | NVIDIA GTX 1060 Mobile (Pascal), wired to the HDMI port |
| System disk | Intel NVMe 256 GB (`nvme0n1`), managed by disko |
| Data disk | NTFS HDD labelled `ScoobyDoo` (see [Storage](#storage)) |
| Boot | UEFI, systemd-boot |

The built-in screen has been removed, and firmware screens (BIOS, boot menu)
don't show over HDMI. The Linux console appears once the kernel loads.

## Everyday use

Run these on saturn, from the clone in `~/nixos-config`. Run `just` on its
own to list every recipe.

| Command | Does |
|---|---|
| `just switch-saturn` | Apply config changes |
| `just boot-saturn` | Build now, activate on the next boot |
| `just update` | Update every flake input (then switch) |
| `just bump-t3` | Pin the T3 Code server to the latest nightly (then switch) |
| `just rollback-saturn` | Go back to the previous generation |
| `just gc` | Delete generations older than 30 days (also runs weekly) |

Before committing, format and check that every host still evaluates:

```bash
just fmt        # nix fmt
just check      # evaluates saturn and mercury, for both platforms
just eval-all   # prints both hosts' drvPaths
```

> [!TIP]
> Flakes only see files git tracks. `git add` new files before rebuilding,
> or Nix reports that the path doesn't exist.

### Rolling back

Every rebuild adds a generation to the systemd-boot menu (the last 10 are
kept). Since saturn's boot menu can't be seen, roll back over SSH instead:
run `just rollback-saturn`, or pick the entry for the next boot with
`sudo bootctl set-oneshot <entry>.conf`.

## Services

Each service in `modules/system/services/` gets its own HTTPS address,
`https://<name>.home.anandrajaram.dev`, reachable only over Tailscale:

```text
tailnet device ─▶ <name>.home.anandrajaram.dev ─(DNS)─▶ saturn's Tailscale IP:443 ─▶ Caddy ─▶ 127.0.0.1:<port>
```

| | Name | Does |
|:-:|---|---|
| 🎬 | `jellyfin` | Plays the library, transcoding with NVENC on the GTX 1060 |
| 🙋 | `seerr` | Movie and TV requests |
| 📺 | `sonarr`, `radarr`, `lidarr` | TV, movies and music: pick releases and import them into the library |
| 🔍 | `prowlarr` | Indexers, shared with the three above (FlareSolverr on `localhost:8191` gets past Cloudflare) |
| 💬 | `bazarr` | Subtitles for Sonarr and Radarr |
| ⬇️ | `qbittorrent` | Torrent downloads |
| 🎵 | `slskd` | Soulseek client. Soularr (no UI) fills Lidarr's wanted albums from it every 5 minutes |
| 🏠 | `homepage` | Start page: a tile per service with an up/down check, plus CPU, memory and disk |
| 📈 | `beszel` | CPU, memory, disk, network, GPU and container graphs, with history and alerts |
| 🩺 | `scrutiny` | Disk health from SMART data, with failure warnings |
| 🤖 | `cliproxy` | CLIProxyAPI: one API endpoint for several AI subscriptions (admin panel at `/management.html`) |

Nix only installs and runs the services. Each app's settings (folders,
download clients, connections between apps, logins) are made once in its web
UI and kept under `/var/lib/<app>` on saturn, so they only need redoing after
a reinstall. [Media setup](saturn-media-setup.md) walks through every app in
order, and [Monitoring](saturn-monitoring.md) covers the monitoring apps.

### How the addresses work

- **DNS:** a Cloudflare `A` record points `*.home` at saturn's Tailscale IP
  (`tailscale ip -4`, currently `100.95.91.64`), DNS only (grey cloud). That
  `100.x` address only works inside the tailnet.
- **HTTPS:** Caddy gets one wildcard certificate through a Cloudflare DNS
  challenge, using `cloudflare_api_token` from `secrets/saturn.yaml` (an "Edit
  zone DNS" token for this zone only). Nothing has to be reachable from the
  internet, and public certificate logs don't list individual service names.
  Unknown names get no response, and ports 80/443 are open only on
  `tailscale0`.
- **Adding a service:** write a brick in `modules/system/services/` that
  enables it and sets `homeProxy.routes.<name> = <port>;`, then import it from
  the host. The DNS record and certificate already cover the new name.

### Outside Tailscale

- **Jellyfin** also listens on the LAN at `http://192.168.0.69:8096` (plain
  HTTP) for the TV. Add it there by address; autodiscovery doesn't work.
- **Peer ports:** qBittorrent's 6881 (TCP/UDP) and Soulseek's 50300 are open
  too. They only reach the internet if the router forwards them to
  192.168.0.69.

### Checking it works

From a tailnet device, `dig +short jellyfin.home.anandrajaram.dev` should
return the Tailscale IP, and `curl -I https://jellyfin.home.anandrajaram.dev`
should answer with a valid certificate. Certificate problems show up in
`journalctl -u caddy`.

## Storage

> [!CAUTION]
> The `ScoobyDoo` disk holds irreplaceable data. Never format, partition or
> force-mount it, and never add it to `disko.nix`.

The disk is mounted once, read-write with ntfs-3g, at `/srv/scoobydoo/disk`
inside a root-only directory, and exposed in two places:

| Path | Access | What |
|---|---|---|
| `/mnt/data` | read-only | The whole disk |
| `/data` | read-write | Only its `data/` folder: the media tree |

Services see only `/data`, and only start once it's mounted, so a missing disk
can't fill up the SSD. Jellyfin sees `/data` read-only. Files are owned by
altf4 with group `media` (group-writable), and every media service runs in
that group.

```text
/data/
├── torrents/{movies,tv,music}     qBittorrent downloads
├── slskd/{downloads,incomplete}   Soulseek downloads
└── media/{movies,tv,music}        the library Jellyfin reads
```

Downloads and the library share one filesystem, so Sonarr, Radarr and Lidarr
import with hardlinks: instantly, without using the space twice. This follows
the [TRaSH Guides](https://trash-guides.info/File-and-Folder-Structure/)
layout, so their guides apply as written.

> [!IMPORTANT]
> App databases live on the SSD under `/var/lib/<app>`. Back that up: it
> holds every setting.

If Windows left the disk hibernated or unclean, ntfs-3g refuses to mount it
read-write, and `/mnt/data`, `/data` and the media services stay down. Fix it
from Windows (a full shutdown, not hibernate) rather than forcing the mount.

## Fresh install

> [!CAUTION]
> Step 1 **erases** every disk listed in `hosts/saturn/disko.nix`. Only run it
> for a reinstall. To re-mount an existing install without wiping it, use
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

# 3. Set the user password (sudo needs it; SSH uses keys)
sudo nixos-enter --root /mnt -c 'passwd altf4'

# 4. Remove the USB stick and reboot
```

Use disko's `--flake` mode as shown. The plain-file mode evaluates against the
installer's channel and can stall for a long time downloading dependencies.

### After the first boot

Over SSH:

- [ ] **Secrets:** the reinstall created a new SSH host key, so sops can't
      decrypt yet. Update saturn's age key in `.sops.yaml` and re-encrypt (see
      [Secrets](secrets.md)), then rebuild.
- [ ] **Tailscale:** run `sudo tailscale up` and open the login link it prints.
- [ ] **GitHub CLI and agents:** run `gh auth login`, then sign in to Claude
      Code, OpenCode, Grok Build (`grok`) and Antigravity CLI (`agy`).
- [ ] **Services:** if saturn's Tailscale IP changed, update the `*.home`
      record in Cloudflare. Then restore `/var/lib/<app>` from a backup, or
      follow [Media setup](saturn-media-setup.md).
- [ ] **T3 Connect:** run `t3 connect link`, open the URL it prints on any
      device and enter the code, then `sudo systemctl restart t3code`. The
      `t3code` service starts the server on boot; `t3 connect status` checks
      it.

## NVIDIA driver

`modules/system/nvidia.nix` replaces nouveau. After a rebuild (which builds
the kernel module locally), reboot and check it with `nvidia-smi`.

The brick defaults to the open kernel modules and the `stable` driver, which
suit Turing and newer GPUs. The GTX 1060 is Pascal, so
`hosts/saturn/default.nix` overrides both:

| Setting | Value | Why |
|---|---|---|
| `hardware.nvidia.open` | `false` | The open modules need Turing or newer |
| `hardware.nvidia.package` | `legacy_580` | 580 is the last driver series that supports Pascal |

CUDA 13 also dropped Pascal, so CUDA workloads such as Ollama need a CUDA 12
build. Unfree packages have to be listed by name in `allowedUnfreePackages`:
`nvidia.nix` lists the driver's, so add others (e.g. CUDA) there.

Jellyfin transcodes with NVENC on the GTX 1060 (turned on in its dashboard,
see [Media setup](saturn-media-setup.md)). The Intel iGPU's Quick Sync isn't
set up; it would need `intel-media-driver` in
`hardware.graphics.extraPackages`.

## Known issues

### nouveau deadlocks when the GPU wakes up

**Symptom:** everything that touches a TTY hangs: the console, `sudo` on the
console, systemd units, and Nix builds (they open a pty).

**Cause:** with nouveau, the GTX 1060 drives the console over HDMI. When
something powers the GPU down (switching the monitor to another input, say)
and it later wakes, nouveau's resume code redraws the console and waits on the
very resume it's part of, while holding the console lock.

**Fix:**

- **Installed system:** `boot.kernelParams = [ "nouveau.runpm=0" ]` stops the
  GPU from runtime-suspending at all. It's only set while nouveau is in use,
  i.e. when `modules/system/nvidia.nix` isn't imported.
- **Installer:** while the console is still visible, run
  `echo on | sudo tee /sys/bus/pci/devices/0000:01:00.0/power/control` before
  switching inputs or running anything that probes PCI devices (`lspci`).
- **Already stuck:** processes in D state can't be killed, so reboot with
  `echo b > /proc/sysrq-trigger`.

### Slow downloads from cache.nixos.org

Some Fastly edges are occasionally slow from this network. If an install or
rebuild stalls on `copying path ... from 'https://cache.nixos.org'`, restart
it. Finished paths are kept, and a new connection usually lands on a faster
edge.
