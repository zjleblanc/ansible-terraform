# AWS Web Demo (Terraform Cloud / HCP)

This project is the **AWS counterpart** to `azure_create_web_demo_hcp`. It provisions **two RHEL web servers** on AWS and is intended to run from **Terraform Cloud / HCP** with workspace name **`aws-web-demo-dev`**.

## Layout

| Path | Purpose |
|------|---------|
| [main.tf](./main.tf) | VPC, subnet, security group, key pair, 2× EC2 instances (RHEL) |
| [eda.tf](./eda.tf) | Post-apply EDA notification via `eda-notifier` (fires when outputs change) |
| [providers.tf](./providers.tf) | Terraform Cloud block + AWS provider (credentials from variables); Terraform `>= 1.14.0` |
| [variables.tf](./variables.tf) | AWS auth, web demo, EDA, and HCP run-identity variables |
| [ansible/tf_ops.yml](./ansible/tf_ops.yml) | Run Terraform apply/destroy from Ansible (cloud.terraform.terraform); set `TF_WORKSPACE=aws-web-demo-dev` and AWS/SSH vars |
| [ansible/configure_web.yml](./ansible/configure_web.yml) | Playbook: configure web servers (httpd, firewalld, index page) |
| [ansible/vars/main.yml](./ansible/vars/main.yml) | Playbook vars |
| [ansible/templates/index.html.j2](./ansible/templates/index.html.j2) | Template for the demo index page |

## TFE workspace

- **Workspace name:** `aws-web-demo-dev`
- Create the workspace in Terraform Enterprise/Cloud and connect it to this repo (or use CLI-driven workflow). Configure the variables below in the workspace.

## AWS authentication (variables for TFE)

Credentials are supplied via Terraform variables so they can be set in the TFE workspace (e.g. as **sensitive** for the secret).

| Variable | Description | Sensitive |
|----------|-------------|-----------|
| `aws_access_key_id` | AWS access key ID | No |
| `aws_secret_access_key` | AWS secret access key | **Yes** (mark in TFE) |

Optional: use a **TFE credential type** that maps to AWS (e.g. env vars `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`) and leave these variables unset when running in TFE; then configure the provider to use the environment. This layout uses **variables** so credentials are explicit in the workspace.

## Required variables

| Variable | Description |
|----------|-------------|
| `aws_access_key_id` | AWS access key ID for API authentication |
| `aws_secret_access_key` | AWS secret access key (set as **sensitive** in TFE) |
| `web_demo_ssh_pubkey` | Contents of the SSH **public** key used to log in to EC2 (e.g. `~/.ssh/id_rsa.pub`) |
| `eda_event_stream_url` | AAP Event Stream POST URL (typically via org Variable Set env `TF_VAR_eda_event_stream_url`) |

HCP Terraform injects the following when they are declared (do **not** also set them in the workspace):

| Variable | Description |
|----------|-------------|
| `TFC_WORKSPACE_NAME` | Workspace name |
| `TFC_WORKSPACE_ID` | Workspace ID |
| `TFC_WORKSPACE_SLUG` | `organization/workspace` slug |
| `TFC_PROJECT_NAME` | Project name |
| `TFC_PROJECT_ID` | Project ID |

## Optional variables (defaults)

| Variable | Default | Description |
|----------|---------|-------------|
| `aws_region` | `us-east-1` | AWS region |
| `web_vpc_cidr` | `10.0.0.0/16` | VPC CIDR |
| `web_subnet_cidr` | `10.0.2.0/24` | Subnet CIDR |
| `web_vm_name` | `web-demo-vm` | Base name for EC2 instances |
| `web_instance_type` | `t3.small` | EC2 instance type |
| `web_demo_admin_username` | `ec2-user` | SSH user (RHEL on AWS uses `ec2-user`) |
| `web_demo_key_name` | `web-demo-key` | Name for the SSH key pair in AWS |
| `web_tags_base` | `{ owner, demo, deployment, config }` | Common resource tags |
| `eda_event_type` | `aws.web_demo.apply.completed` | EDA routing key for a successful apply |
| `eda_skip_tls_verify` | `true` | Skip TLS verify for the Event Stream POST (private AAP) |
| `hcp_hostname` | `app.terraform.io` | Hostname used to build run lookup URL prefixes |

## EDA notification (post-apply)

After a successful apply, [eda.tf](./eda.tf) calls the private-registry module [`app.terraform.io/zleblanc/eda-notifier/zjleblanc`](https://github.com/zjleblanc/terraform-zjleblanc-eda-notifier) (`1.0.0`). The module POSTs to the AAP Event Stream when the `outputs` map **changes** (`trigger_on_every_apply = false`). Unchanged instance/network results do not notify again.

For the full HCP token injection, JWKS / audience validation flow, and example claims, see [HCP Terraform → EDA Event Stream](../docs/hcp_eda_integration.md).

### HCP Variable Set (organization)

| Category | Key | Purpose |
|----------|-----|---------|
| env | `TFC_WORKLOAD_IDENTITY_AUDIENCE` | Audience claimed by the OIDC token (must match the EDA JWT credential) |
| env | `TF_VAR_eda_event_stream_url` | Supplies `eda_event_stream_url` to every workspace |

The workspace Terraform version must be **>= 1.14.0**. Ansible [tf_ops.yml](./ansible/tf_ops.yml) does not need the Event Stream URL when it is set on the workspace or Variable Set.

### Event payload

```json
{
  "event_type": "aws.web_demo.apply.completed",
  "workspace": "<TFC_WORKSPACE_NAME>",
  "run_id": "<TFC_RUN_ID>",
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

`run_id` is **not** inside `outputs` (it changes every run and would defeat the diff trigger). A job template looks up the HCP run by appending the event's `run_id` to `outputs.run.run_api_url_prefix` or `outputs.run.run_app_url_prefix`.

## What gets created

1. **Networking:** VPC, internet gateway, public subnet, route table (0.0.0.0/0 → IGW).
2. **Security group:** Inbound SSH (22), HTTP (80), HTTPS (443); outbound all.
3. **SSH key pair:** Created from `web_demo_ssh_pubkey`.
4. **Two EC2 instances:** Latest RHEL 8 AMI (x86_64), `t3.small` by default, in the public subnet with public IPs.
5. **EDA notify (on output change):** POST to the AAP Event Stream with hosts and HCP run lookup prefixes.

## Outputs

- `instance_ids` – EC2 instance IDs
- `public_ips` – Public IPs of the web servers
- `private_ips` – Private IPs
- `instance_names` – Name tags of the instances

Use `public_ips` (or an inventory built from Terraform output) to run the Ansible playbook or to register hosts in AAP.

## Running Terraform from Ansible (tf_ops.yml)

To drive Terraform from Ansible (e.g. from an AAP job or locally):

```bash
cd ansible
export TF_WORKSPACE=aws-web-demo-dev
ansible-playbook tf_ops.yml -e "aws_access_key_id=YOUR_KEY" -e "aws_secret_access_key=YOUR_SECRET" -e "aws_ssh_pubkey=\"$(cat ~/.ssh/id_rsa.pub)\""
```

Required variables for `tf_ops.yml`:

- `aws_access_key_id` – AWS access key
- `aws_secret_access_key` – AWS secret key
- `aws_ssh_pubkey` – SSH public key contents (passed to Terraform as `web_demo_ssh_pubkey`)

Optional: `aws_region` (default `us-east-1`), `aws_ec2_instance_type` (default `t3.small`). Workspace can also be set via env `TF_WORKSPACE`.

To destroy: run the playbook with tag `remove`:
`ansible-playbook tf_ops.yml --tags remove -e "..."`

## Running Ansible after Terraform

From the project root:

```bash
cd ansible
# Build inventory from Terraform output (example; adjust for your setup)
# ansible_host = public IP, computer_name = instance name, public_ip_address = public IP
ansible-playbook configure_web.yml -i "host1,host2" -e "_hosts=tf_group_web_demo" ...
```

Or use Terraform outputs to build a dynamic inventory or feed AAP. Hosts need `ansible_host`, `computer_name`, and `public_ip_address` for the playbook template (see [configure_web.yml](./ansible/configure_web.yml)).

## Destroy

Run `terraform destroy` from the workspace (or locally with the same variables). All created AWS resources (instances, key pair, security group, subnet, route table, IGW, VPC) are removed.

## Comparison with azure_create_web_demo_hcp

| Aspect | azure_create_web_demo_hcp | aws_create_web_demo_hcp |
|--------|---------------------------|--------------------------|
| Cloud | Azure | AWS |
| Auth | Service principal (client id/secret/tenant/subscription) | Access key + secret key |
| Compute | 2× Azure Linux VMs (RHEL) | 2× EC2 (RHEL 8 AMI) |
| Network | Resource group, vnet, subnet, NSG | VPC, subnet, IGW, security group |
| SSH | azurerm_ssh_public_key | aws_key_pair (from variable) |
| TFE workspace | (per your Azure setup) | **aws-web-demo-dev** |
