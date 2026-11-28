[← README](../README.md)

# 🔐 Secrets

Secrets are encrypted with [sops-nix](https://github.com/Mic92/sops-nix) and
committed in `secrets/`. Each machine decrypts them for itself; nothing secret
ends up in the Nix store.

## Who can decrypt

`.sops.yaml` lists the keys:

| Key | Lives at | Used for |
|---|---|---|
| `altf4` | `~/Library/Application Support/sops/age/keys.txt` on each Mac | Editing secrets, and decrypting on Macs |
| One per NixOS host (e.g. `saturn`) | Derived from the host's SSH host key | Decrypting into `/run/secrets/` at boot and on rebuild |

> [!IMPORTANT]
> Keep a backup of the `altf4` key (it's in 1Password). Without it, no one can
> edit the secrets.

## Files

Secrets are split by which machines need them:

| File | Who can decrypt | Holds |
|---|---|---|
| `secrets/common.yaml` | `altf4` and every NixOS host | Secrets every host uses |
| `secrets/<host>.yaml` | `altf4` and that host | Secrets only that host uses |

Common secrets are declared in `modules/system/shared.nix`. A host-only secret
is declared in `hosts/<host>/default.nix` with
`sopsFile = ../../secrets/<host>.yaml;`.

| Secret | File | Used for |
|---|---|---|
| `github_ssh_key` | `common.yaml` | GitHub SSH auth and commit signing |
| `cliproxyapi_api_key` | `common.yaml` | CLIProxyAPI access key, shared by the hub and its clients |
| `cloudflare_api_token` | `saturn.yaml` | Caddy's DNS challenge for `*.home.anandrajaram.dev` |
| `cliproxyapi_management_key` | `saturn.yaml` | CLIProxyAPI's management API and `/management.html` admin panel |

## Editing

On a Mac (`modules/home/mac-user.nix` installs `sops` and `age`):

```bash
sops secrets/common.yaml               # open, edit and re-encrypt on save
sops updatekeys secrets/common.yaml    # re-encrypt after changing .sops.yaml
```

## Adding a host's key

1. Get the host's age key from its SSH host key:

   ```bash
   nix run nixpkgs#ssh-to-age -- -i /etc/ssh/ssh_host_ed25519_key.pub
   ```

2. In `.sops.yaml`, add it under `keys`, add it to the `common.yaml` rule, and
   add a rule for `<host>.yaml`.
3. Run `sops updatekeys secrets/common.yaml` (and the same for the host's own
   file, if it has one).

> [!NOTE]
> A reinstall gives a host a new SSH host key. Update its entry the same way
> before rebuilding, or it can't decrypt anything.
