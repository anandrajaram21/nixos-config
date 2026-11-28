[← saturn](saturn.md#services)

# Monitoring

saturn runs three monitoring apps, each at `https://<name>.<domain>` on the
tailnet (`<domain>` is `homeProxy.domain` in `hosts/saturn/default.nix`).

| App | Shows | Setup |
|---|---|---|
| Homepage (`homepage`) | Start page with a link and up/down status for each service, plus CPU, memory, CPU temperature, uptime and free space on the NVMe and ScoobyDoo. Scrutiny's tile shows drive health. | None |
| Beszel (`beszel`) | CPU, memory, disk usage and I/O (NVMe and ScoobyDoo), network, temperatures, GPU, Podman containers and systemd units, with history and alerts | [Once, below](#setting-up-beszel) |
| Scrutiny (`scrutiny`) | SMART health for the NVMe and the ScoobyDoo HDD, with failure warnings | None |

Homepage builds its list from `homeProxy.routes`, so new services are added
automatically. It doesn't use widgets that need an app's API key, so no keys
are stored.

Beszel reads ScoobyDoo through the read-only `/mnt/data` and the GPU through
`nvidia-smi`.

Scrutiny collects data once a day, so nothing shows until the first run. To
run it now: `sudo systemctl start scrutiny-collector`. Scrutiny and smartd
only read SMART data; they never write to the disks.

## Setting up Beszel

The Beszel agent doesn't start until it has the hub's public key, so this
needs one extra switch.

1. Open `https://beszel.<domain>` and create the admin account.
2. Click **Add System** and enter:
   - Name: `saturn`
   - Host / IP: `127.0.0.1`
   - Port: `45876`
3. Copy the **Public Key**, then click **Add System**.
4. In `hosts/saturn/default.nix`, set the key (it's a public key, so it can be
   committed), then run `just switch` on saturn:

   ```nix
   services.beszel.agent.environment.KEY = "ssh-ed25519 AAAA...";
   ```

5. saturn should show as up in Beszel within a minute.
6. Optionally, add an email or webhook in **Settings → Notifications**, then
   set alerts for the system with the bell icon (for example disk above 90%,
   CPU above 90% for 10 minutes, or system down).

To monitor another NixOS host, import `beszel-agent.nix` on it, add it in
Beszel with its Tailscale IP, and set the same `KEY`.
