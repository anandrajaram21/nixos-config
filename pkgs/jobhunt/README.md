# jobhunt

Unattended job search. Once a week it looks for roles, scores them, writes a
tailored resume and a short draft, and emails that digest to one address.
It does not apply, and it does not email or message anyone else.

On saturn this is a systemd timer. The package can also be run by hand.

## What a run does

1. Reads the LaTeX resume and the profile in `profile.toml`.
2. Fetches READMEs for the GitHub repos listed in the profile.
3. Asks Firecrawl to embed the resume and search Hirebase for roles, then
   filters them locally.
4. Asks the configured chat model (DeepSeek V4.1 Flash by default) for a fit
   score. Hirebase does not return one.
5. For the top matches, looks up a hiring contact, drafts a note, and
   compiles a tailored copy of the resume with tectonic.
6. Emails the digest to the configured recipient, with the PDFs attached.

Roles already sent are stored in SQLite and left out of later digests.

## Setup

You need:

- A Firecrawl API key on a team with Alexandria enabled. Sign up at
  [firecrawl.dev](https://www.firecrawl.dev), create a key, and the first
  time a provider refuses the call with `THIRD_PARTY_DATA_TERMS_REQUIRED`,
  open the URL in the log and accept that provider's terms. This program
  does not accept them.
- A DeepSeek API key. `deepseek-flash` is the model name; DeepSeek's docs
  say that name is served by DeepSeek-V4.1-Flash
  ([api-docs.deepseek.com](https://api-docs.deepseek.com/)).
- An SMTP account. For Gmail, turn on 2-step verification and create an
  app password. The digest is sent to you, from you.
- The LaTeX resume. The path is configurable. The file is not in this repo.

Secrets are files, never flags and never this config. The program reads
whichever is set:

| Secret | File variable | Value variable |
|---|---|---|
| Firecrawl | `JOBHUNT_FIRECRAWL_KEY_FILE` | `JOBHUNT_FIRECRAWL_KEY` |
| DeepSeek | `JOBHUNT_DEEPSEEK_KEY_FILE` | `JOBHUNT_DEEPSEEK_KEY` |
| SMTP password | `JOBHUNT_SMTP_PASSWORD_FILE` | `JOBHUNT_SMTP_PASSWORD` |

A file wins when its variable is set. A dry run does not need the SMTP
password. `--fixtures` does not need any of them.

On saturn the NixOS module loads the three sops secrets through systemd
`LoadCredential`. The keys are in `secrets/jobhunt.yaml`. The committed
values are the placeholder `REPLACE_ME`; replace them before the first
real run (see [docs/jobhunt.md](../../docs/jobhunt.md)):

```yaml
firecrawl_api_key: ...
deepseek_api_key: ...
jobhunt_smtp_password: ...
```

To use a plain env file instead of sops, set
`services.jobhunt.environmentFile` to a root-owned `0600` file containing
the three `JOBHUNT_*` value variables. Do not commit that file.

## Config

`profile.toml` is the file to edit for the career summary, target titles,
keywords, the 20 LPA floor, fit thresholds, GitHub repos, and currency
rates. Titles must be one to three words; Hirebase requires every word to
appear in the job title, so put tools in `keywords`.

On saturn the module overlays paths, the model, and SMTP, and it sets the
recipient to `owner.email`. Changing `smtp.to` inside `profile.toml` does
not change who saturn emails. Change `services.jobhunt.smtp.to` for that,
and keep it as your own address.

| Setting | Where to change it on saturn |
|---|---|
| Summary, experience, titles, keywords, salary floor, fit scores, repos, FX | `pkgs/jobhunt/profile.toml`, then rebuild |
| Resume path | `services.jobhunt.resumePath` (default `/var/lib/jobhunt/resume.tex`) |
| Model and base URL | `services.jobhunt.llm.model`, `services.jobhunt.llm.baseUrl` |
| SMTP host, port, recipient | `services.jobhunt.smtp.*` |
| Monday schedule | `services.jobhunt.weeklyCalendar` (host time zone; saturn is Asia/Calcutta) |
| Extra scan for high scores | `services.jobhunt.exceptionalScan.enable` (off) |

`alerts.transport` accepts only `email`. A Telegram transport would be
another `deliver()` next to `EmailTransport` in `src/jobhunt/notify.py`.
The pipeline never chooses a recipient; it always uses `smtp.to`.

## Commands

fish, from a checkout, using the fixture data (no network, no keys):

```fish
cd pkgs/jobhunt
set -x PYTHONPATH src
set -x JOBHUNT_TECTONIC (pwd)/tests/fake-tectonic
python3 -m jobhunt run --dry-run \
  --config profile.toml \
  --fixtures tests/fixtures \
  --resume tests/fixtures/resume.tex \
  --state /tmp/jobhunt-demo.sqlite \
  --output /tmp/jobhunt-demo-out
```

`tests/fake-tectonic` only writes a placeholder PDF. Unset
`JOBHUNT_TECTONIC` to compile with real tectonic. The saturn service has
tectonic on its `PATH`.

A dry run against the live APIs spends Firecrawl credits and does not
record the roles as sent, so the next real run can still email them:

```fish
set -x JOBHUNT_FIRECRAWL_KEY_FILE /run/secrets/firecrawl_api_key
set -x JOBHUNT_DEEPSEEK_KEY_FILE /run/secrets/deepseek_api_key
jobhunt run --dry-run
```

`--mode exceptional` sends only roles at or above `alerts.exceptional_min`
(88 in the shipped profile) and stays quiet when there are none.

## Firecrawl calls

Checked against the Alexandria contracts on 12 December 2026. Every call
is `POST https://api.firecrawl.dev/v2/scrape` with a bearer API key and
this body. There is no separate jobs endpoint.

```json
{
  "alexandria": {
    "provider": "hirebase",
    "capability": "jobs/search",
    "options": {}
  }
}
```

The HTTP response wraps the tool result in `data.alexandria[0].data`.
Credits are `data.alexandria[0].creditsCost`. A tool-level `success: false`
is a failure even when the outer HTTP status is 200.

| Step | Provider / capability | What it is for | Price in the contract |
|---|---|---|---|
| Embed the resume | `hirebase` / `resumes/embed` | 768-number embedding from `resume_text`. Nothing is stored by Hirebase. | 5 credits |
| Match by meaning | `hirebase` / `jobs/neural-search` | `embedding` plus `lexical` filters (titles, keywords, location, job type). | 4 credits per job returned |
| Rank by pay | `hirebase` / `jobs/search` | Same filters, `sort_by` set to `salary`. | 2 credits per job returned |
| Hiring contact preview | `apollo` / `people/search` | Free preview: first name, masked surname, title. No profile URL. | 0 credits |
| Profile link | `harvestapi` / `linkedin/search-profiles` | Used when the posting includes a company LinkedIn URL. | 2 credits per page |

`apollo` / `people/match` is not called. That call returns a work email,
and this program must not collect an address it could send to.

With the shipped limits (8 neural results and 8 salary results, two
passes, one page) a full run is on the order of 100 Firecrawl credits,
plus 2 per digest role when a LinkedIn lookup runs. An empty page costs
nothing. Dedupe happens after the calls, so overlapping results are still
billed per call.

If the embedding call fails, the neural search falls back to a `query`
string built from the profile. `jobs/search` does not need the embedding.

## Sample dry run

Fixture data, not live postings. Northwind, Southline, and Harbor are
made up. The resume in `tests/fixtures/resume.tex` is a stand-in, not the
real file. The command above printed three roles and dropped a US-only
remote role, an India role listed at about 9 LPA, an expired posting, and
a thin AI posting that scored 42. The first role:

```text
Dry run. This digest was not emailed.
Weekly job hunt for Anand Rajaram.
Nobody was contacted and no application was sent. These drafts are for you to send yourself, if you want to.

3 roles.

1. Backend Engineer at Northwind Labs — fit 92
   Bengaluru, Karnataka, India · Remote · 28–32 LPA
   https://northwind.example/jobs/hb-backend
   Posted: 2026-12-01
   Why: Backend APIs and authentication line up with your API, auth, and database work at rtCamp.
   Hiring contact: Priya Shah, Engineering Manager
   Source: harvestapi/linkedin/search-profiles
   Profile: https://www.linkedin.com/in/example-northwind
   Resume PDF: Northwind-Labs-Backend-Engineer.pdf
   Draft:
   Hello,

   The Backend Engineer role at Northwind Labs looks close to the work I have been doing. At rtCamp I spent a little over two years on WordPress, PHP, and React, and the piece I am most proud of is a site synchronization plugin. A lot of that was APIs, business logic, authentication, and databases, which is the part of this posting I would want to work on. On my own time I have been building small agents and CLI tools, including wp-fast and InputLock.

   I am based in India and looking for backend, DevOps, systems, or AI-engineering work. Happy to walk through the plugin or wp-fast if that is useful.

   Anand
```

The other two were DevOps Engineer at Southline Systems (fit 84, Arun
Mehta, Head of Engineering) and Site Reliability Engineer at Harbor Ops
(fit 80, Meera Iyer, Technical Recruiter). Each had its own PDF.

## Filters

A role is kept when it is in India (including a known Indian city) or
remote without a country, or remote and worldwide. A remote role limited
to another country is dropped. Listed pay is converted to LPA with the
rates in `profile.toml` and dropped only when the top of the range is
under `min_lpa`. Unknown pay is kept unless `require_known_salary` is
true. A posting that asks for more than `max_years_asked` years is
dropped. Expired postings are dropped.

## Logs and failure

The timer logs to stderr, which journald keeps. HTTP 408, 429, and 5xx
are retried with backoff. A 401 is not. If every job search fails, the
process exits 1 and nothing is marked as sent. If the mail send fails,
the roles stay unsent and the next run tries again. A second copy of the
program exits 0 while the first still holds the lock.

`--dry-run` prints the digest, writes the generated files, and does not
update the SQLite "already sent" rows.

## Limitations

- Alexandria is required. A keyless Firecrawl connection can search and
  scrape the web, and cannot call Hirebase, Apollo, or HarvestAPI.
- Neural search has no per-job similarity number. `search.score_threshold`
  in the profile is an optional Hirebase floor (0 to 1). The fit score in
  the digest is from the chat model.
- Apollo's free preview has no profile link. HarvestAPI often returns
  "LinkedIn Member" with no URL; the digest then shows the Apollo preview
  and says so. There is no lookup when the posting has no company domain.
- Salary math is local and only knows INR, USD, EUR, and GBP. A monthly
  figure is treated as monthly only when the payload says so.
- The tailored resume keeps the base document class and must not invent
  employers or numbers. If tectonic cannot compile it, the `.tex` is
  attached and the digest says the compile failed. The first real compile
  may download a LaTeX bundle into the state directory.
- GitHub README fetches use the public API with no token. Private repos
  are skipped. A missing README does not fail the run.
- The model can write a bad draft. Read it before you send it. The
  program will not send it for you.
