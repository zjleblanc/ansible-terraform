# Changelog

All notable changes to this repository are documented in this file.

Each top-level directory under this repo is a self-contained demo Terraform workspace
(plus optional Ansible). Changelog entries must **tag** the workspace(s) touched by
that change batch.

| Tag | Meaning |
| --- | --- |
| Directory name (e.g. `aws_create_web_demo_hcp`) | Changes under that demo workspace |
| `repo` | Root / cross-cutting tooling (pre-commit, gitignore, CI, this changelog) |

Format: after the `## YYYY-MM-DD — Summary` header, include a **Workspaces:** line with
backtick-quoted tags, comma-separated. List every demo directory with meaningful edits;
use `repo` when root files change. Newest entries first.

## 2026-11-26 — Add aap_eda_test bearer action workspace

**Workspaces:** `aap_eda_test`, `repo`

### Added
- Minimal `aap_eda_test` workspace: HCP `cloud` block (`zleblanc` / `aap_eda_test`), `aap_eda_eventstream_post` with bearer auth via `TFC_WORKLOAD_IDENTITY_TOKEN`, and `terraform_data` trigger that uses `timestamp()` so every apply re-fires
- Root README section for AAP actions demos

## 2026-11-26 — Switch eda-notifier to public registry

**Workspaces:** `repo`, `aws_create_web_demo_hcp`

### Changed
- Point AWS HCP web demo at public-registry module `zjleblanc/eda-notifier/null` (`1.0.1`) instead of the private HCP registry source
- Restyle the HCP → EDA sequence diagram in `docs/hcp_eda_integration.md` (participant labels and theme)

### Added
- Ignore `**/*.draft.md` so local draft notes stay out of git

## 2026-11-20 — Document HCP EDA post-apply integration

**Workspaces:** `repo`, `aws_create_web_demo_hcp`

### Added
- Top-level `docs/` with TOC and `hcp_eda_integration.md` covering eda-notifier usage, HCP workload-identity token injection, EDA JWKS / audience validation, and example token claims and event payloads

### Changed
- Link root README and AWS HCP web demo README to the new HCP → EDA guide

## 2026-11-19 — Add pre-commit hooks and changelog

**Workspaces:** `repo`, `aws_create_web_demo_hcp`, `azure_create_remote_storage`, `azure_create_resource_group`, `azure_create_resource_group_backend`, `azure_create_web_demo`, `azure_create_web_demo_hcp`, `azure_create_web_demo_hcp_driven`, `azure_create_web_demo_tfe_aap`

### Added
- `CHANGELOG.md` with workspace tagging for demo Terraform stacks
- `.pre-commit-config.yaml` with base file checks, gitleaks, `terraform_fmt`, `terraform_tflint`, and `terraform_validate`
- `.tflint.hcl` with the Terraform recommended preset (pre-commit fails only on TFLint errors so existing demo-stack notices/warnings do not block commits)

### Changed
- Normalize trailing whitespace, EOF newlines, and `terraform fmt` across demo projects via the first pre-commit run
- Ignore `**/.terraform.lock.hcl` so local `terraform_validate` runs do not leave untracked lockfiles

## 2026-11-19 — Notify EDA after AWS web demo apply

**Workspaces:** `aws_create_web_demo_hcp`

### Added
- Post-apply EDA notification via private-registry module `app.terraform.io/zleblanc/eda-notifier/zjleblanc` (`1.0.0`)
- Event payload with hosts, network IDs, and stable HCP run lookup URL prefixes; notifies when that map changes
- EDA and HCP run-identity variables (`eda_event_stream_url`, `eda_event_type`, `TFC_WORKSPACE_*`, `TFC_PROJECT_*`, and related)

### Changed
- Require Terraform `>= 1.14.0` for the AWS HCP web demo workspace
- Document Event Stream Variable Set prerequisites and the event payload in the AWS web demo README
