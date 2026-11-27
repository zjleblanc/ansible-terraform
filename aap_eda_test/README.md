# AAP EDA Event Stream action test

Minimal no-infra workspace that exercises the **ansible/aap** action
[`aap_eda_eventstream_post`](https://registry.terraform.io/providers/ansible/aap/latest/docs/actions/eda_eventstream_post)
with **bearer** auth. It posts after `terraform_data.hello` create/update and reads the
Bearer token from HCP-injected `TFC_WORKLOAD_IDENTITY_TOKEN` (no `token` attribute set).

Intended for testing a local provider fork via `.terraformrc` `dev_overrides` while still
getting a real workload-identity JWT from HCP.

## Layout

| Path | Purpose |
|------|---------|
| [main.tf](./main.tf) | `aap_eda_eventstream_post` action + `terraform_data` trigger |
| [providers.tf](./providers.tf) | HCP `cloud` block + `ansible/aap` provider |
| [variables.tf](./variables.tf) | AAP Controller, Event Stream, and payload variables |

## HCP workspace

| Setting | Value |
|---------|-------|
| Organization | `zleblanc` |
| Workspace | `aap_eda_test` |
| Workflow | **CLI-driven** |
| Execution mode | **Local** (required so `dev_overrides` load your fork) |

Create the workspace in HCP if it does not exist, then set **Execution Mode → Local**.
Remote execution ignores your terraformrc and would need a published provider.

### Variable Set (org)

Same contract as [HCP → EDA](../docs/hcp_eda_integration.md):

| Category | Key | Purpose |
|----------|-----|---------|
| env | `TFC_WORKLOAD_IDENTITY_AUDIENCE` | JWT `aud`; must match the EDA OAuth2 JWT Event Stream credential audience |
| env | `TF_VAR_eda_event_stream_url` | Supplies `eda_event_stream_url` |

Without the audience env var, HCP does not mint `TFC_WORKLOAD_IDENTITY_TOKEN` and the action fails.

### EDA

Attach an **OAuth2 JWT Event Stream** credential to the stream URL:

| Field | Value |
|-------|-------|
| JWKS URL | `https://app.terraform.io/.well-known/jwks` |
| Audience | Same string as `TFC_WORKLOAD_IDENTITY_AUDIENCE` |
| HTTP header | `Authorization` |

A rulebook activation should accept the posted payload (`limit`, `template_type`,
`job_template_name`, `organization_name`).

## Provider fork (dev override)

Example `~/.terraformrc`:

```hcl
provider_installation {
  dev_overrides {
    "ansible/aap" = "/Users/zleblanc/repos/terraform-provider-aap"
  }
  direct {}
}
```

Build the provider binary in that directory before applying. `terraform init` will warn
that `ansible/aap` is overridden and skip downloading it — that is expected.

## Required variables

| Variable | Description | Sensitive |
|----------|-------------|-----------|
| `aap_host` | AAP Controller base URL | No |
| `aap_token` | Controller API token (or set `AAP_TOKEN`) | **Yes** |
| `eda_event_stream_url` | Event Stream POST URL (often via Variable Set) | No |

## Optional variables (defaults)

| Variable | Default | Description |
|----------|---------|-------------|
| `aap_insecure_skip_verify` | `false` | Skip TLS verify for Controller API |
| `aap_timeout` | `5` | Controller API timeout (seconds) |
| `eda_insecure_skip_verify` | `true` | Skip TLS verify on Event Stream POST |
| `organization_name` | `Default` | Org name in the event body |
| `job_template_name` | `Terraform // EDA // Hello` | Job template name in the event body |
| `limit` | `all` | Ansible limit in the event body |
| `template_type` | `job` | `job` or `workflow_job` |

## Run

```bash
terraform login   # once
cd aap_eda_test
terraform init    # expect ansible/aap override warning
terraform apply
```

`terraform_data.hello.input` uses `timestamp()`, so every apply updates the resource and
re-fires the action via `after_update`.

Terraform **1.17.2** is required (pinned in `providers.tf`). Actions need ≥ 1.14.
