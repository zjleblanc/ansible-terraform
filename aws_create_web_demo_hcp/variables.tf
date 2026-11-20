# -----------------------------------------------------------------------------
# AWS provider authentication (for TFE workspace aws-web-demo-dev)
# Set in TFE as sensitive where applicable.
# -----------------------------------------------------------------------------
variable "aws_access_key_id" {
  type        = string
  description = "AWS access key ID for API authentication"
}

variable "aws_secret_access_key" {
  type        = string
  description = "AWS secret access key for API authentication"
  sensitive   = true
}

# -----------------------------------------------------------------------------
# Generic AWS vars
# -----------------------------------------------------------------------------
variable "aws_region" {
  type        = string
  default     = "us-east-1"
  description = "AWS region for resources"
}

variable "web_tags_base" {
  type        = map(string)
  description = "Common resource tags applied to web demo AWS resources"
  default = {
    owner      = "zleblanc"
    demo       = "web"
    deployment = "terraform"
    config     = "ansible"
  }
}

# -----------------------------------------------------------------------------
# Web demo AWS vars
# -----------------------------------------------------------------------------
variable "web_vpc_cidr" {
  type        = string
  default     = "10.0.0.0/16"
  description = "CIDR for the demo VPC"
}

variable "web_subnet_cidr" {
  type        = string
  default     = "10.0.2.0/24"
  description = "CIDR for the public subnet"
}

variable "web_vm_name" {
  type        = string
  default     = "web-demo-vm"
  description = "Base name for web EC2 instances"
}

variable "web_instance_type" {
  type        = string
  default     = "t3.small"
  description = "EC2 instance type for web servers"
}

variable "web_demo_admin_username" {
  type        = string
  default     = "ec2-user"
  description = "SSH username (e.g. ec2-user for Amazon Linux, ec2-user for RHEL on AWS)"
}

variable "web_demo_key_name" {
  type        = string
  default     = "web-demo-key"
  description = "Name for the SSH key pair created in AWS"
}

variable "web_demo_ssh_pubkey" {
  type        = string
  description = "Contents of the SSH public key for instance access"
}

# -----------------------------------------------------------------------------
# Post-apply EDA notification
# -----------------------------------------------------------------------------
variable "eda_event_stream_url" {
  type        = string
  description = "AAP Event Stream POST URL (typically set via TF_VAR_eda_event_stream_url in an HCP Variable Set)"
}

variable "eda_event_type" {
  type        = string
  default     = "aws.web_demo.apply.completed"
  description = "EDA routing key for a successful web-demo apply"
}

variable "eda_skip_tls_verify" {
  type        = bool
  default     = true
  description = "When true, disables TLS verification for the Event Stream POST (private AAP with an internal CA)"
}

variable "hcp_hostname" {
  type        = string
  default     = "app.terraform.io"
  description = "HCP Terraform / TFE hostname used to build run lookup URL prefixes"
}

# -----------------------------------------------------------------------------
# HCP Terraform run identity (auto-injected when declared; do not set in workspace)
# https://developer.hashicorp.com/terraform/cloud-docs/run/run-environment
# -----------------------------------------------------------------------------
variable "TFC_WORKSPACE_NAME" {
  type        = string
  description = "HCP Terraform workspace name for this run"
}

variable "TFC_WORKSPACE_ID" {
  type        = string
  description = "HCP Terraform workspace ID for this run"
}

variable "TFC_WORKSPACE_SLUG" {
  type        = string
  description = "HCP Terraform organization/workspace slug for this run"
}

variable "TFC_PROJECT_NAME" {
  type        = string
  description = "HCP Terraform project name for this run"
}

variable "TFC_PROJECT_ID" {
  type        = string
  description = "HCP Terraform project ID for this run"
}
