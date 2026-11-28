[← saturn](saturn.md#services)

# 📈 Monitoring

Three apps keep an eye on saturn. Each is at
`https://<name>.home.anandrajaram.dev` on the tailnet.

| | App | Shows | Setup |
|:-:|---|---|---|
| 🏠 | **Homepage** (`homepage`) | The start page: a tile per service with a green/red up check, plus CPU, memory, CPU temperature, uptime and free space on the NVMe and ScoobyDoo. Scrutiny's tile shows drive health counts. | None |
| 📊 | **Beszel** (`beszel`) | CPU, memory, disk usage and I/O (NVMe and ScoobyDoo), network, temperatures, the GPU, Podman containers and systemd units, with history and alerts | [Once, below](#beszel-first-run) |
| 🩺 | **Scrutiny** (`scrutiny`) | SMART health for the NVMe and the ScoobyDoo HDD, with failure warnings | None |

- **Homepage** builds its tiles from `homeProxy.routes`, so a new service
  brick gets a tile automatically. Widgets that would need an app's API key
  are left out on purpose, so no keys are stored.
- **Beszel** reads ScoobyDoo through the read-only `/mnt/data` and the GPU
  through `nvidia-smi`.
- **Scrutiny** collects once a day, so its first data shows up after the
  first run. To run it now: `sudo systemctl start scrutiny-collector`.

> [!NOTE]
> Scrutiny and smartd only read SMART data. They never write to a disk.

## Beszel first run

The agent stays off until it knows the hub's public key, so setup takes one
extra switch.

1. Open `https://beszel.home.anandrajaram.dev` and create the admin account.
2. Click **Add System** and fill in:
   - Name: `saturn`
   - Host / IP: `127.0.0.1`
   - Port: `45876`
3. Copy the **Public Key**, then click **Add System**.
4. In `hosts/saturn/default.nix`, set the key (it's public, so it's fine in
   the repo), then run `just switch-saturn`:

   ```nix
   services.beszel.agent.environment.KEY = "ssh-ed25519 AAAA...";
   ```

5. Within a minute, saturn turns green in Beszel.
6. *Optional:* in **Settings → Notifications**, add an email or webhook
   target, then set alerts per system with the bell icon (e.g. disk above
   90%, CPU above 90% for 10 minutes, system down).

### Watching another NixOS host

Import `beszel-agent.nix` on that host, add it in Beszel by its Tailscale IP,
and set the same `KEY` there.
