# CLAUDE.md

Pulumi (Python, `pulumi_gcp`) on Google Cloud. The program is [__main__.py](__main__.py); it starts empty apart from the `labels` you must use. Run everything through pixi (`pixi task list`): `pixi run preview`, `pixi run up`, `pixi run pulumi ...`. Pixi sources [env.sh](env.sh) first, which sets the project (`$GOOGLE_PROJECT`), the state bucket and the identity. One stack: `gcp` (region us-west1). There is no local emulator for Compute Engine, so `pixi run preview` is the safe step.

## Rules

1. **Cost estimate first.** Before you add or change any resource, give an hourly and monthly cost estimate (on-demand price, region, assumptions). Get prices from the Cloud Billing Catalog API, not memory. Include disks and external IPv4 addresses, not just VMs.
2. **Minimal complexity.** Use the fewest resources and lines that meet the requirement. No new components, abstractions, providers, or dependencies unless asked.
3. **Preview, then wait.** Before any `pulumi up` or `pulumi destroy`, run `pixi run preview`, show the output, and wait for explicit approval. Only after the user approved that specific preview, run `pixi run up --yes` (or `pixi run destroy --yes`). Always run Pulumi through `pixi run`. A `pulumi` outside pixi won't find the stack or run as `iac-agent`.
4. **Label everything.** Every labelable resource gets the `labels` dict from `__main__.py` (`project`, `owner`, `deployed-by`). Never hard-code or override `deployed-by`. Firewall rules can't have labels, so mention `project=iac-agents-demo` in their description.

## Guardrails

- Pulumi runs as the `iac-agent` service account (impersonation or a 1-hour token, no keys). Its custom role is [iam/agent-role.yaml](iam/agent-role.yaml). If a change needs more permissions, propose a role change and stop. Never use your own credentials to work around a 403, and never create service account keys.
- Never run `pixi run setup` or `pixi run token`. They are for a human project admin.
- Pulumi state lives in `gs://<project>-pulumi-state` (`PULUMI_BACKEND_URL` in env.sh). Only touch it through `pulumi`. Never edit, delete or download the state objects directly.
- Never attach a service account to a VM. The project's default compute service account has Editor.
- Never use the project's `default` network. It allows SSH and RDP from `0.0.0.0/0`.
- SSH ingress is allowed only from a single `/32` (the user's current public IP), never `0.0.0.0/0`.
- A running VM costs money every hour. After a demo or test, offer to `pixi run destroy`.

## Secrets

- Never write tokens, keys or credentials into any file in this repo, and never echo them into command output. Pass them through environment variables only.
- Never commit `.pulumi-state/`, `.env*` or key files. Never use `git commit --no-verify`. The pre-commit hook (`.githooks/pre-commit`, gitleaks) must run. Run `pixi run scan` before pushing.
- Never `pulumi config set --secret`: the passphrase is empty, so "secret" config would be effectively plaintext in the repo.
