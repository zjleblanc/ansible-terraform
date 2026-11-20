# -----------------------------------------------------------------------------
# Post-apply EDA notification (fires when outputs change)
# -----------------------------------------------------------------------------

locals {
  web_demo_hosts = [
    for instance in aws_instance.web_demo : {
      instance_id       = instance.id
      instance_name     = instance.tags_all["Name"]
      ansible_host      = instance.public_ip
      ansible_user      = var.web_demo_admin_username
      computer_name     = instance.tags_all["Name"]
      public_ip_address = instance.public_ip
      private_ip        = instance.private_ip
    }
  ]

  eda_organization = split("/", var.TFC_WORKSPACE_SLUG)[0]

  eda_outputs = {
    region            = var.aws_region
    admin_username    = var.web_demo_admin_username
    vpc_id            = aws_vpc.web_demo.id
    subnet_id         = aws_subnet.web_demo.id
    security_group_id = aws_security_group.web_demo.id
    hosts             = local.web_demo_hosts
    run = {
      hostname           = var.hcp_hostname
      organization       = local.eda_organization
      workspace_name     = var.TFC_WORKSPACE_NAME
      workspace_id       = var.TFC_WORKSPACE_ID
      workspace_slug     = var.TFC_WORKSPACE_SLUG
      project_name       = var.TFC_PROJECT_NAME
      project_id         = var.TFC_PROJECT_ID
      run_app_url_prefix = "https://${var.hcp_hostname}/app/${local.eda_organization}/workspaces/${var.TFC_WORKSPACE_NAME}/runs/"
      run_api_url_prefix = "https://${var.hcp_hostname}/api/v2/runs/"
    }
  }
}

module "eda-notifier" {
  source  = "app.terraform.io/zleblanc/eda-notifier/zjleblanc"
  version = "1.0.0"

  eda_event_stream_url   = var.eda_event_stream_url
  event_type             = var.eda_event_type
  skip_tls_verify        = var.eda_skip_tls_verify
  trigger_on_every_apply = false

  outputs = local.eda_outputs
}
