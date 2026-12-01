# Sourced by pixi before every `pixi run` and `pixi shell`, so plain `pulumi` commands work too.
# Variables you've already exported win over the defaults below.

# The GCP project: yours from gcloud, or export GOOGLE_PROJECT yourself (e.g. in a sandbox).
export GOOGLE_PROJECT="${GOOGLE_PROJECT:-$(gcloud config get project 2>/dev/null)}"

# Pulumi state lives in a GCS bucket, so it outlives any one laptop or sandbox.
# No secrets are stored in the stack, so the passphrase is empty.
export PULUMI_BACKEND_URL="${PULUMI_BACKEND_URL:-gs://$GOOGLE_PROJECT-pulumi-state}"
export PULUMI_CONFIG_PASSPHRASE="${PULUMI_CONFIG_PASSPHRASE:-}"

# Pulumi always runs as the iac-agent service account, in one of two ways:
#  - laptop:  impersonate it with your own application-default login
#  - sandbox: export GOOGLE_OAUTH_ACCESS_TOKEN (a 1-hour token from `pixi run token`)
export IAC_AGENT="iac-agent@$GOOGLE_PROJECT.iam.gserviceaccount.com"
if [ -z "${GOOGLE_OAUTH_ACCESS_TOKEN:-}" ]; then
  export GOOGLE_IMPERSONATE_SERVICE_ACCOUNT="$IAC_AGENT"
fi
