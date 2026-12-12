[← README](../README.md)

# Job hunt

A weekly digest on saturn. It searches for backend, DevOps, systems, and
AI-engineering roles, writes a tailored resume and a short draft, and
emails that to the owner. It does not apply, and it does not contact
anyone else.

The program and the Firecrawl calls are documented in
[pkgs/jobhunt/README.md](../pkgs/jobhunt/README.md). This page is how to
turn it on.

The timer is Monday 08:00 in the host time zone (`Asia/Calcutta` in
`owner.nix`). A second scan that mails only high scores is installed but
not scheduled until `services.jobhunt.exceptionalScan.enable` is set.

## 1. Create the accounts

- Firecrawl: sign up at [firecrawl.dev](https://www.firecrawl.dev) and
  create an API key. The team on that key needs Alexandria. Job search is
  not part of the keyless free tier.
- DeepSeek: create an API key from the console linked on
  [api-docs.deepseek.com](https://api-docs.deepseek.com/). The module's
  model is `deepseek-flash`, which those docs say is DeepSeek-V4.1-Flash.
- Gmail: the digest goes to `anandrajaram21@gmail.com` (the owner email).
  Use an app password, not the normal account password. SMTP is
  `smtp.gmail.com` port 587 with STARTTLS, which is the module default.

If the first Firecrawl call fails with `THIRD_PARTY_DATA_TERMS_REQUIRED`,
the journal prints a URL. Open it and accept the provider terms. The
service does not accept them itself.

## 2. Replace the placeholder secrets

The three keys already exist in `secrets/jobhunt.yaml`, encrypted to the
same age keys as `secrets/saturn.yaml`. The committed values are the
placeholder `REPLACE_ME`. They are not usable. On a Mac, in this repo
(fish is fine):

```fish
sops secrets/jobhunt.yaml
```

Replace each `REPLACE_ME` with the real string. Do not put the values in
a Nix file.

```yaml
firecrawl_api_key: the Firecrawl key
deepseek_api_key: the DeepSeek key
jobhunt_smtp_password: the SMTP app password
```

Save, commit the encrypted file, and pull that commit on saturn before
the rebuild. saturn's age key can decrypt `secrets/jobhunt.yaml`. A run
that still has `REPLACE_ME` fails in the journal and sends no mail.

The unit reads them with systemd `LoadCredential` from
`/run/secrets/firecrawl_api_key`, `/run/secrets/deepseek_api_key`, and
`/run/secrets/jobhunt_smtp_password`. They are mode `0400` and owned by
the owner user, so a dry run does not need root.

## 3. Put the resume where the service can read it

The service cannot see your home directory. Copy the LaTeX file into the
state directory. fish, on saturn:

```fish
sudo install -d -o altf4 -g users -m 700 /var/lib/jobhunt
cp ~/path/to/resume.tex /var/lib/jobhunt/resume.tex
chmod 600 /var/lib/jobhunt/resume.tex
```

Replace the path with the real resume. When the resume changes, copy it
again. The profile (titles, summary, salary floor, repos) is
`pkgs/jobhunt/profile.toml`. Edit that in the repo and rebuild; flakes
only see tracked files, so `git add` it first.

## 4. Rebuild

On saturn, from `~/nixos-config`:

```fish
git pull
just switch
```

`just switch` builds the host named after the machine. It does not start
a search. Check the timer:

```fish
systemctl list-timers jobhunt-weekly.timer
```

`jobhunt-scan.timer` should be absent. That is the exceptional scan, and
it is off.

## 5. Dry run before trusting the timer

This spends Firecrawl credits and calls DeepSeek. It prints the digest
and does not send mail, and it does not mark the roles as already sent.

```fish
set -x JOBHUNT_FIRECRAWL_KEY_FILE /run/secrets/firecrawl_api_key
set -x JOBHUNT_DEEPSEEK_KEY_FILE /run/secrets/deepseek_api_key
jobhunt run --dry-run
```

An offline preview, from a checkout of this repo, is in the package
README. It uses fake postings and does not need keys.

To run the real weekly job once:

```fish
sudo systemctl start jobhunt-weekly.service
journalctl -u jobhunt-weekly.service -n 200 --no-pager
```

A failed run leaves the roles unsent, so the next start tries again.
Logs are only in the journal. State, including the SQLite file of roles
already mailed, is `/var/lib/jobhunt/jobhunt.sqlite`. Generated PDFs are
under `/var/lib/jobhunt/out/` and are removed after 30 days.

## What it will not do

The only SMTP recipient is `services.jobhunt.smtp.to`, which defaults to
the owner email. The code refuses any other address. Hiring contacts are
names and profile links inside the digest. `apollo/people/match` is not
called, so a work email is never fetched.

## Changing the search

Edit `pkgs/jobhunt/profile.toml` for titles, keywords, the LPA floor
(`min_lpa`, default 20), the minimum fit score, and which GitHub repos
are fetched. Then `git add` and `just switch`.

The model, SMTP, and the Monday calendar are module options in
`modules/services/jobhunt.nix`. On saturn those win over the same fields
in the toml. Details and the Firecrawl endpoints are in the
[package README](../pkgs/jobhunt/README.md).
