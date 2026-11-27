# HCP Terraform → EDA Event Stream

After a successful apply, demos in this repo can notify Ansible Automation Platform (AAP) Event-Driven Ansible (EDA) so a rulebook can launch follow-on automation. Workspaces do that with the private-registry module [`app.terraform.io/<org>/eda-notifier/zjleblanc`](https://github.com/zjleblanc/terraform-zjleblanc-eda-notifier): they pass an `event_type` and non-sensitive `outputs`; the module reads the HCP Terraform workload-identity OIDC token at apply time and POSTs JSON to an AAP Event Stream.

## Prerequisites

### HCP Variable Set (organization)

Set these once (typically on an organization Variable Set applied to every notifying workspace):

| Category | Key | Purpose |
|----------|-----|---------|
| env | `TFC_WORKLOAD_IDENTITY_AUDIENCE` | Audience claimed by the OIDC token (`aud`). Must match the EDA OAuth2 JWT Event Stream credential audience. |
| env | `TF_VAR_eda_event_stream_url` | Supplies `eda_event_stream_url` to every workspace that declares the variable. |

When `TFC_WORKLOAD_IDENTITY_AUDIENCE` is set, HCP injects `TFC_WORKLOAD_IDENTITY_TOKEN` into the run environment for plan and apply. Without that audience variable, no token is minted and the module POST fails.

Workspaces that call the module need **Terraform `>= 1.14.0`** (ephemeral values and write-only resource attributes).

### EDA: OAuth2 JWT Event Stream credential

Create an **OAuth2 JWT Event Stream** credential on the Event Stream that receives posts:

| Field | Value |
|-------|-------|
| JWKS URL | `https://app.terraform.io/.well-known/jwks` (or `https://<tfe-hostname>/.well-known/jwks` for Terraform Enterprise) |
| Audience | Same string as `TFC_WORKLOAD_IDENTITY_AUDIENCE` |
| HTTP header | `Authorization` (Bearer JWT) |

EDA fetches public keys from the JWKS endpoint, verifies the JWT signature (and issuer), and—when audience is configured—rejects tokens whose `aud` claim does not match. Attach that credential to the Event Stream URL you put in `TF_VAR_eda_event_stream_url`.

## Usage

Minimal caller:

```hcl
module "eda-notifier" {
  source  = "app.terraform.io/zleblanc/eda-notifier/zjleblanc"
  version = "1.0.0"

  eda_event_stream_url   = var.eda_event_stream_url
  event_type             = "app.infrastructure.deployed"
  skip_tls_verify        = true
  trigger_on_every_apply = false

  outputs = {
    # Non-secret identifiers only — values are stored in terraform_data state
    lb_dns = aws_lb.main.dns_name
    vpc_id = module.vpc.vpc_id
  }
}
```

Because `outputs` references provisioned attributes, Terraform waits for those resources before notifying EDA.

| Input | Role |
|-------|------|
| `eda_event_stream_url` | AAP Event Stream POST URL |
| `event_type` | Routing key matched by EDA rules (default `terraform.apply.completed`) |
| `outputs` | Map included in the event body under `outputs` |
| `skip_tls_verify` | Skip TLS verify for private AAP (default `true`) |
| `trigger_on_every_apply` | When `false` (default), notify only when `event_type` or `outputs` change |

**Do not pass secrets in `outputs`.** They are assigned to `terraform_data.eda_trigger.input` and persist in Terraform state. Pass identifiers (Secrets Manager ARNs, Vault paths, hostnames) so Ansible can fetch secrets itself.

With `trigger_on_every_apply = false`, unchanged infrastructure does not re-notify even though HCP rotates the OIDC token every run. Set it to `true` only when every apply must fire EDA.

Worked example in this repo: [`aws_create_web_demo_hcp/eda.tf`](../aws_create_web_demo_hcp/eda.tf).

## End-to-end flow

```mermaid
---
config:
  themeVariables:
    actorLineColor: "#f1e5ff"
    signalColor: "#fe616e"
    signalTextColor: "#e0f0ff"
    noteBkgColor: "#fef3c7"
    noteBorderColor: "#f59e0b"
    noteTextColor: "#92400e"
  themeCSS: |
    rect.actor-top,
    rect.actor-bottom {
      fill: #1E1E1E !important;
      stroke: #5e40be !important;
      stroke-width: 2px !important;
    }
    text.actor tspan {
      fill: #e5d0ff !important;
    }
---
sequenceDiagram
  participant HCP as Terraform
  participant Mod as Custom<br>Module
  participant EDA as Event<br>Stream
  participant RB as Rulebook<br>Activation

  HCP->>HCP: Mint OIDC JWT<br> (TFC_WORKLOAD_IDENTITY_AUDIENCE must be set)
  HCP->>Mod: Inject TFC_WORKLOAD_IDENTITY_TOKEN<br>and run metadata
  Mod->>Mod: local_command extracts token<br>and run metadata
  Mod->>Mod: terraform_data trigger changes<br>when outputs or event_type change
  Mod->>EDA: POST event with JWT
  EDA->>HCP: Fetch JWKS URL
  HCP-->>EDA: JWKS
  EDA->>EDA: Verify signature and aud claim
  EDA->>RB: Forward event event
  RB->>RB: Match rule condition<br>and trigger action
```

### What the module does

From the [eda-notifier](https://github.com/zjleblanc/terraform-zjleblanc-eda-notifier) implementation:

1. **Ephemeral reads** — `ephemeral "local_command"` runs `printenv` for `TFC_WORKLOAD_IDENTITY_TOKEN`, `TFC_WORKSPACE_NAME`, and `TFC_RUN_ID`. Ephemeral values are never written to plan or state.
2. **Change trigger** — `terraform_data.eda_trigger` holds `event_type`, `outputs`, and either a static nonce or `timestamp()` when `trigger_on_every_apply` is true.
3. **Write-only POST** — `terracurl_request` creates with write-only `headers_wo` / `request_body_wo` so the Bearer token is not stored. `skip_destroy = true` keeps destroy silent. `replace_triggered_by` on the trigger re-POSTs with a fresh token when the trigger input changes. Accepts HTTP `200` or `202`.

Terraform 1.14+ rejects ephemeral values on non-write-only action attributes, which is why the module uses write-only resource fields instead of a terracurl action for the Authorization header.

### How EDA validates the token

1. The Event Stream extracts the JWT from `Authorization: Bearer …`.
2. It loads signing keys from the configured JWKS URL (`https://app.terraform.io/.well-known/jwks` for HCP Terraform).
3. It verifies the RS256 signature and that the token is from the expected issuer (`iss`, e.g. `https://app.terraform.io`).
4. If the credential has an **audience**, it requires the JWT `aud` claim to match that value—the same string you set in `TFC_WORKLOAD_IDENTITY_AUDIENCE`.
5. On success, the event body is available to the rulebook activation; on mismatch or bad signature, the POST is rejected.

## Example token claims (from HCP)

HCP Terraform workload-identity tokens are OIDC JWTs. Example decoded payload for a workspace apply (from HashiCorp docs / the module README):

```json
{
  "jti": "1192426d-b525-4fde-9d42-f238be437bbd",
  "iss": "https://app.terraform.io",
  "aud": "my-example-audience",
  "iat": 1650486122,
  "nbf": 1650486117,
  "exp": 1650486422,
  "sub": "organization:my-org:project:Default Project:workspace:my-workspace:run_phase:apply",
  "terraform_organization_id": "org-GRNbCjYNpBB6NEH9",
  "terraform_organization_name": "my-org",
  "terraform_project_id": "prj-vegSA59s1XPwMr2t",
  "terraform_project_name": "Default Project",
  "terraform_workspace_id": "ws-mbsd5E3Ktt5Rg2Xm",
  "terraform_workspace_name": "my-workspace",
  "terraform_full_workspace": "organization:my-org:project:Default Project:workspace:my-workspace",
  "terraform_run_id": "run-X3n1AUXNGWbfECsJ",
  "terraform_run_phase": "apply"
}
```

| Claim | Role for this integration |
|-------|---------------------------|
| `iss` | Issuer; must match HCP / TFE |
| `aud` | Must equal `TFC_WORKLOAD_IDENTITY_AUDIENCE` and the EDA credential audience |
| `sub` | Org / project / workspace / `run_phase` path |
| `exp` | Short-lived; tied to the apply timeout |
| `terraform_run_id` | Same run as the event’s `run_id` field (useful for correlation) |
| `terraform_run_phase` | Typically `apply` when the notifier POSTs after apply |

`aud` in the example (`my-example-audience`) is whatever you configure—not a fixed HashiCorp value. Align HCP Variable Set and EDA credential on the same string.

## Example event payloads

### Generic module shape

```json
{
  "event_type": "<var.event_type>",
  "workspace": "<TFC_WORKSPACE_NAME>",
  "run_id": "<TFC_RUN_ID>",
  "outputs": {}
}
```

Request headers: `Authorization: Bearer <TFC_WORKLOAD_IDENTITY_TOKEN>`, `Content-Type: application/json`.

`run_id` and `workspace` are read from the run environment at apply time. They are **not** placed inside `outputs`, so rotating run IDs do not defeat the change-based trigger.

### AWS web demo (`aws_create_web_demo_hcp`)

```json
{
  "event_type": "aws.web_demo.apply.completed",
  "workspace": "aws-web-demo-dev",
  "run_id": "run-...",
  "outputs": {
    "region": "us-east-1",
    "admin_username": "ec2-user",
    "vpc_id": "vpc-...",
    "subnet_id": "subnet-...",
    "security_group_id": "sg-...",
    "hosts": [
      {
        "instance_id": "i-...",
        "instance_name": "web-demo-vm0",
        "ansible_host": "x.x.x.x",
        "ansible_user": "ec2-user",
        "computer_name": "web-demo-vm0",
        "public_ip_address": "x.x.x.x",
        "private_ip": "10.0.2.x"
      }
    ],
    "run": {
      "hostname": "app.terraform.io",
      "organization": "zleblanc",
      "workspace_name": "aws-web-demo-dev",
      "workspace_id": "ws-...",
      "workspace_slug": "zleblanc/aws-web-demo-dev",
      "project_name": "...",
      "project_id": "prj-...",
      "run_app_url_prefix": "https://app.terraform.io/app/zleblanc/workspaces/aws-web-demo-dev/runs/",
      "run_api_url_prefix": "https://app.terraform.io/api/v2/runs/"
    }
  }
}
```

A job template can look up the HCP run by appending the event’s `run_id` to `outputs.run.run_api_url_prefix` or `outputs.run.run_app_url_prefix`.

## See also

- Module source and design notes: [zjleblanc/terraform-zjleblanc-eda-notifier](https://github.com/zjleblanc/terraform-zjleblanc-eda-notifier)
- Consumer workspace: [`aws_create_web_demo_hcp`](../aws_create_web_demo_hcp/)
- HCP workload identity tokens: [HashiCorp Developer](https://developer.hashicorp.com/terraform/cloud-docs/dynamic-provider-credentials/workload-identity-tokens)
- Manual token injection (`TFC_WORKLOAD_IDENTITY_AUDIENCE`): [HashiCorp Developer](https://developer.hashicorp.com/terraform/cloud-docs/dynamic-provider-credentials/manual-generation)
