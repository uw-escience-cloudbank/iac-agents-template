"""Your infrastructure goes here. Empty on purpose: ask the agent (see README, "The prompt")."""
import getpass
import os

import pulumi
import pulumi_gcp as gcp  # noqa: F401

cfg = pulumi.Config()
owner = (cfg.get("owner") or getpass.getuser()).lower()

# Put these labels on every resource that takes labels (CLAUDE.md rule 4).
labels = {  # GCP labels: lowercase letters, digits, - and _ only
    "project": "iac-agents-demo",
    "owner": owner,
    # Claude Code sets CLAUDECODE=1 in its shell, so agent-run deploys are labeled automatically.
    "deployed-by": "claude-code" if os.environ.get("CLAUDECODE") else "human",
}
