# Infrastructure-as-Code with Agents (template)

> [!NOTE]
>
> This demo is part of a [CloudBank](https://www.cloudbank.org/news/cloud-clinic-tomorrow-infrastructure-code-agents) Cloud Clinic webinar on December 1, 2026, without plans for long-term maintenance and review, so use it at your own discretion.

> [!WARNING]
>
> The walkthrough takes about 15 minutes: you run a short sequence of commands and prompts, and the agent launches one billable cloud VM (about $0.015 an hour, so well under $0.01 for the demo, or about $11 a month if you forget to destroy it).

A starting point for letting a coding agent (Claude Code) write and deploy cloud infrastructure with [Pulumi](https://www.pulumi.com) in Python, on Google Cloud with guardrails:

- **[CLAUDE.md](CLAUDE.md)**: rules the agent follows. It must quote prices, keep things minimal, show a `preview` and wait for your OK, and label everything.
- **A dedicated `iac-agent` service account** with a small custom role ([iam/agent-role.yaml](iam/agent-role.yaml)). The agent deploys using that cloud identity, not yours.
- **A credential-free sandbox** ([.devcontainer/](.devcontainer/)) that runs as a GitHub Codespace. The agent works there and never sees your laptop's credentials.
- **A pre-commit secret scanner** (gitleaks).

Repository structure:

```
__main__.py          # your infrastructure (starts empty, apart from the labels to use)
CLAUDE.md            # rules for the agent
iam/agent-role.yaml  # what the agent's service account may do
pixi.toml            # tasks: setup, token, preview, up, ssh, destroy, fmt, scan (`pixi task list`)
env.sh               # sets the project, state bucket and identity for every `pixi run`
Pulumi.yaml          # project (state goes in a GCS bucket, no Pulumi Cloud account needed)
Pulumi.gcp.yaml      # region/zone (the project comes from gcloud)
.devcontainer/       # sandbox: no cloud credentials inside
.githooks/pre-commit # gitleaks: blocks commits containing secrets
docs/                # extra guides (e.g. running the sandbox locally)
```

[`__main__.py`](__main__.py) is empty on purpose. The agent writes it.

## Prerequisites

- A Google Cloud project you're an admin of, with billing enabled. A dedicated one for this demo is best: deleting it cleans everything up.
- A GitHub account with Codespaces (personal accounts get a free monthly allowance)
- On your laptop:
  - [Google Cloud CLI](https://cloud.google.com/sdk/docs/install), logged in: `gcloud auth login --update-adc && gcloud config set project <your-project>`
  - [GitHub CLI](https://cli.github.com), logged in: `gh auth login`
  - [pixi](https://pixi.sh)

Your laptop is only used to set up the project and to hand the sandbox a short-lived token. Everything else, including the agent, runs in the Codespace, where pixi, Pulumi, Claude Code and gitleaks come preinstalled.

## Walkthrough

### 1. Create your repository (laptop)

Create your own copy of this template and clone it. It can be public, since nothing secret belongs in it:

```bash
gh repo create my-iac-demo --template uw-escience-cloudbank/iac-agents-template --public --clone
cd my-iac-demo
```

(Same as **Use this template → Create a new repository** on GitHub, then cloning.)

### 2. Set up the Google Cloud project (laptop, once per project)

```bash
pixi run setup
```

This enables the APIs, creates the `iac-agent` custom role and service account, and creates the state bucket. It also lets **only you** mint short-lived tokens for `iac-agent`. IAM takes up to a minute to propagate.

**Where the Pulumi state lives:** in a private bucket, `gs://<project>-pulumi-state`, not in the repo. Without that, deleting a Codespace would delete the only record of what's deployed, and you couldn't `pixi run destroy` any more. `iac-agent` can read and write objects in that one bucket, and nothing else in Cloud Storage. Cost: the first 5 GiB a month are free, and state is a few hundred KB.

### 3. Hand the sandbox a 1-hour token (laptop)

Store a 1-hour `iac-agent` token and your project ID as Codespaces secrets that only your new repo can use. The token goes straight from gcloud to GitHub, so it never reaches your clipboard, terminal or shell history:

```bash
REPO=$(gh repo view --json nameWithOwner -q .nameWithOwner)
pixi run token            | gh secret set GOOGLE_OAUTH_ACCESS_TOKEN --user --repos "$REPO"
gcloud config get project | gh secret set GOOGLE_PROJECT            --user --repos "$REPO"
```

If `gh secret set` fails with a permissions error, run `gh auth refresh -h github.com -s codespace` to let gh manage Codespaces secrets, then try again.

A secret is normally a bad place for a cloud credential, because it lasts until you delete it. This one is dead within the hour, which is the point.

### 4. Open the Codespace

On your repo's GitHub page, click **Code → Codespaces → Create codespace on main**. Or, from your laptop:

```bash
CS=$(gh codespace create -R "$REPO" -b main -m basicLinux32gb)   # smallest machine: 2 cores, 8 GB RAM
gh codespace code --web -c "$CS"                                 # open it in VS Code in the browser
```

The first start takes a few minutes while it installs pixi, Pulumi and gitleaks and creates a throwaway SSH key.

> [!IMPORTANT]
>
> **From here on, work in the Codespace terminal, not your laptop's.** First set your name as the `owner` label: uncomment the `owner` line in [Pulumi.gcp.yaml](Pulumi.gcp.yaml), then commit and push.

Then check the token works:

```bash
pixi run preview   # should show an empty stack: "1 to create" (the stack itself)
```

If it says `getAccessToken denied`, IAM is still propagating: wait a minute and retry.

### 5. Run the agent

> [!IMPORTANT]
>
> When VS Code and Claude Code ask whether you trust this folder, choose **Yes** both times. Otherwise Claude doesn't load CLAUDE.md and works without its rules. To check, ask Claude "What rules does CLAUDE.md give you?" before pasting the prompt.

Run `claude`, log in through the browser link it prints, and paste the prompt:

> Deploy one small Debian VM that I can SSH into with my key at `~/.ssh/id_ed25519.pub`, reachable only from my current public IP. Export the full ssh command as a stack output named `ssh`.

What should happen, because of CLAUDE.md:

1. The agent looks up **live prices** and gives you an hourly and monthly estimate.
2. It writes `__main__.py`, runs **`pixi run preview`**, shows you the plan and **stops**.
3. You approve, and it runs `pixi run up --yes` (about a minute). Without `--yes`, `up` asks you to confirm.
4. `pixi run ssh` logs you in to the VM from the Codespace.

To confirm you're on a GCP VM, run this on the VM. It asks Google's metadata server for the VM's name, zone and machine type:

```bash
for k in name zone machine-type; do echo "$k: $(curl -s -H 'Metadata-Flavor: Google' http://metadata.google.internal/computeMetadata/v1/instance/$k | sed 's|.*/||')"; done
```

The resources are labeled `deployed-by=claude-code`. Labels aren't visible from inside the VM, so check them on your laptop:

```bash
gcloud compute instances list --filter="labels.deployed-by=claude-code" --format="table(name,zone.basename(),labels)"
```

Because the agent runs as `iac-agent`, Cloud Audit Logs also record its API calls under that account, separately from yours.

**Try it before peeking:** a completed run lives in a separate repo, [iac-agents-reference](https://github.com/uw-escience-cloudbank/iac-agents-reference). Its last commit is exactly what the agent added to this template.

**Token expired?** After an hour, Pulumi calls fail with an authentication error. On your laptop, run the `pixi run token | gh secret set ...` line from step 3 again, then stop and restart the Codespace (secrets are read only when it starts).

**SSH stopped working after a restart?** The Codespace's public IP can change when it restarts, and the firewall still allows only the old one. Ask the agent to update the firewall rule to your new IP and deploy again.

### 6. Clean up

A VM costs money every hour it runs. In the Codespace:

```bash
pixi run destroy                                      # delete everything in the stack
pixi run pulumi stack rm gcp --yes --preserve-config  # remove the empty stack and its history
```

Skip the `stack rm` line if you want to keep the deployment history (`pixi run pulumi stack history`). Commit and push anything you want to keep, then on your laptop:

```bash
gh secret delete GOOGLE_OAUTH_ACCESS_TOKEN --user  # the (expired) token
gh secret delete GOOGLE_PROJECT --user
gh codespace delete                                # pick this demo's codespace
```

## What the sandbox protects

- **No cloud credentials of yours.** The Codespace holds only a 1-hour token for `iac-agent`, which can't mint itself a new one. Your own Google login never enters it.
- **A throwaway SSH key** generated at creation. Your laptop keys never enter.
- **Your laptop's SSH keys stay out of reach.** VS Code can pass your laptop's SSH keys into a container; the sandbox turns that off, so the agent can't push or log in anywhere as you.
- **A Claude Code login that lives and dies with the Codespace.** Don't put a long-lived Claude token or API key into a Codespaces secret just to skip logging in.

The SSH rule allows only the public IP that `pixi run up` runs from, so the VM accepts SSH from the Codespace, not from your laptop. Codespaces also injects a `GITHUB_TOKEN` scoped to your repo, so keep the pre-commit hook on.

Prefer Docker on your laptop to Codespaces? See [docs/local-devcontainer.md](docs/local-devcontainer.md).

## Keeping secrets out of the repo

- **Nothing long-lived exists to leak.** Pulumi uses impersonation or 1-hour tokens. There are no access keys or service-account key files anywhere.
- **A pre-commit hook blocks secrets** (gitleaks on staged changes), and **`pixi run scan`** checks the whole history. On GitHub, turn on push protection as a server-side backstop.
- Pulumi state (which holds your IP and public key) lives in the private state bucket, never in the repo. `.gitignore` covers `.env*`, key files and any local `.pulumi-state/`.
- The Pulumi passphrase is empty because the stack has no secrets. Never use `pulumi config set --secret` here: the "secret" would be stored effectively as plaintext.

### The agent's transcript is a leak path too

Everything a coding agent reads, including command output, ends up in its transcript. If a command prints a credential, that credential is now in three places, and none of them is the repo:

1. **A plaintext file in the sandbox.** Claude Code saves each session under `~/.claude/projects/`. Anything running as your user can read it. Old sessions are deleted after 30 days by default (`cleanupPeriodDays`).
2. **The model provider.** Command output becomes part of the agent's context, so it's sent (over TLS) to the model API. How long it's kept depends on your account's settings.
3. **Anything the agent writes next.** While the credential is in context, the agent can copy it by accident into a file, a commit message or a PR description. The pre-commit hook and push protection are there to catch that.

So give the agent **only short-lived credentials**, pass them through environment variables, and never print them. If one does get printed, treat it as leaked: revoke it or let it expire.

## Going further

- **SSH from your laptop instead:** the agent can't see your laptop's key or IP from inside the Codespace, so put both in the prompt: the output of `cat ~/.ssh/id_ed25519.pub` and of `curl -s ifconfig.me` (as a `/32`), both run on your laptop. Neither is a secret. Your laptop key then gets access to the VM, and the agent can no longer log in to check its work.
- **Real secrets:** add a [Cloud KMS](https://cloud.google.com/kms/docs) secrets provider (`pulumi stack change-secrets-provider gcpkms://...`), so `--secret` values are encrypted with a key that only IAM-approved identities can use. [Pulumi Cloud](https://www.pulumi.com/product/pulumi-cloud/) (free for individuals) is the hosted alternative for both state and secrets.
- **A local emulator:** there's none for Compute Engine, so `preview` is the safe step here. On AWS, emulators such as [Floci](https://hub.docker.com/r/floci/floci) or [LocalStack](https://www.localstack.cloud) let an agent iterate offline before touching a real account. They don't enforce IAM, so they aren't a security boundary.
