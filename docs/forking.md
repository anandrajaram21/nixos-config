# Forking

1. Fork and clone over HTTPS.
2. Edit `owner.nix`: `username` (an existing account on a Mac), `fullName`,
   `email`, `sshSigningKey`, `timeZone`, `homeDomain` (optional).
3. Make your keys outside the repo:

   ```bash
   nix shell nixpkgs#age -c age-keygen -o ~/Downloads/keys.txt
   ssh-keygen -t ed25519 -f ~/Downloads/github -C you@example.com
   ```

   Back up `keys.txt`. Add `github.pub` to GitHub as an authentication and a
   signing key, and put it in `owner.sshSigningKey`.
4. Put your age public key in `.sops.yaml`, delete `secrets/*.yaml`, and
   create `secrets/common.yaml` with `sops`. It needs `github_ssh_key` and
   `server_ssh_key`, plus the CLIProxyAPI and Cloudflare secrets if you use
   them (see [Secrets](secrets.md)).
5. Copy `hosts/mercury` to `hosts/<hostname>`, add it to `flake.nix`, and
   remove what you don't want, including the owner's personal settings
   (`askForPasswordDelay`, `~/Life` folders, `cliproxy.url`). Delete the
   hosts you don't use.
6. `git add -A && just check`, then run `./scripts/mac-setup.sh` on the Mac.
7. Search for leftovers:
   `grep -rn -e altf4 -e anandrajaram -e onca-minor --exclude-dir=.git .`
