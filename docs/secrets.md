[← README](../README.md)

# Secrets

Secrets are encrypted with [sops-nix](https://github.com/Mic92/sops-nix) and
committed in `secrets/`. `.sops.yaml` lists the keys that can decrypt them:

- A personal age key (named `altf4` in this repo), stored at
  `~/Library/Application Support/sops/age/keys.txt` on each Mac. It's used to
  edit secrets, and Macs decrypt with it too. Keep a copy somewhere safe, such
  as a password manager; without it the secrets can't be edited.
- One key per NixOS host (for example `saturn`), made from the host's SSH host
  key. The host uses it to decrypt secrets into `/run/secrets/` at boot and
  on rebuild.

Secrets are split by which hosts need them:

| File | Who can decrypt | Contains |
|---|---|---|
| `secrets/common.yaml` | The personal key and every NixOS host | Secrets every host uses |
| `secrets/<host>.yaml` | The personal key and that host | Secrets only that host uses |
| `secrets/jobhunt.yaml` | The personal key and saturn | Job-hunt keys. Committed values are placeholders |

Common secrets are declared in `modules/base/shared.nix`. A secret only one
host uses is declared in `hosts/<host>/default.nix` with
`sopsFile = ../../secrets/<host>.yaml;`. A host only needs the secrets it
declares: `github_ssh_key` on every host, `cliproxyapi_api_key` only on hosts
that set `cliproxy.url` or run CLIProxyAPI.

| Secret | File | Used for |
|---|---|---|
| `github_ssh_key` | `common.yaml` | GitHub SSH and commit signing |
| `cliproxyapi_api_key` | `common.yaml` | CLIProxyAPI access key, used by the server and its clients |
| `cloudflare_api_token` | `saturn.yaml` | Caddy's DNS challenge for `*.<homeDomain>` |
| `cliproxyapi_management_key` | `saturn.yaml` | CLIProxyAPI's management API and `/management.html` |
| `firecrawl_api_key` | `jobhunt.yaml` | Job hunt: Firecrawl / Alexandria |
| `deepseek_api_key` | `jobhunt.yaml` | Job hunt: the chat model that scores and drafts |
| `jobhunt_smtp_password` | `jobhunt.yaml` | Job hunt: SMTP password for the digest |

`secrets/jobhunt.yaml` is a separate file because it was added without
decrypting `saturn.yaml`. It uses the same two age keys. The committed
values are the placeholder `REPLACE_ME`. Replace them with `sops` before
the first real run; the steps are in [docs/jobhunt.md](jobhunt.md).

## Editing secrets

On a Mac (`modules/mac/user.nix` installs `sops` and `age`):

```bash
# Edit a secrets file
sops secrets/common.yaml

# Re-encrypt after adding a host or key to .sops.yaml
sops updatekeys secrets/common.yaml
```

## Adding a host's key

1. Get the host's age key from its SSH host key:
   `nix run nixpkgs#ssh-to-age -- -i /etc/ssh/ssh_host_ed25519_key.pub`
2. In `.sops.yaml`, add it under `keys`, add it to the `common.yaml` rule, and
   add a rule for `<host>.yaml`.
3. Run `sops updatekeys secrets/common.yaml`.

A reinstalled host gets a new SSH host key, so update its key the same way
before rebuilding.
