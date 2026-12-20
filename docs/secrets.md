# Secrets

Secrets are encrypted with [sops-nix](https://github.com/Mic92/sops-nix) in
`secrets/`. `.sops.yaml` lists the keys that can decrypt them:

- The personal age key, at `~/Library/Application Support/sops/age/keys.txt`
  on each Mac. Keep a backup; without it secrets can't be edited.
- One key per NixOS host, derived from its SSH host key.

`secrets/common.yaml` is for every host; `secrets/<host>.yaml` for one host.

| Secret | Used for |
|---|---|
| `github_ssh_key` | GitHub SSH and commit signing |
| `server_ssh_key` | SSH to other hosts |
| `cliproxyapi_api_key` | CLIProxyAPI client key |
| `cliproxyapi_management_key` | CLIProxyAPI management API |
| `cloudflare_api_token` | Caddy's DNS challenge |

```bash
sops secrets/common.yaml               # edit
sops updatekeys secrets/common.yaml    # re-encrypt after changing .sops.yaml
```

To add a NixOS host's key, get it with
`nix run nixpkgs#ssh-to-age -- -i /etc/ssh/ssh_host_ed25519_key.pub`, add it
to `.sops.yaml`, and run `sops updatekeys`. Repeat after a reinstall.
