# -----------------------------------------------------------------------------
# Bearer Event Stream POST — token omitted so the provider uses
# TFC_WORKLOAD_IDENTITY_TOKEN (injected when TFC_WORKLOAD_IDENTITY_AUDIENCE is set).
# -----------------------------------------------------------------------------
action "aap_eda_eventstream_post" "eda_test" {
  config {
    limit             = var.limit
    template_type     = var.template_type
    job_template_name = var.job_template_name
    organization_name = var.organization_name
    event_stream_config = {
      auth_type            = "bearer"
      url                  = var.eda_event_stream_url
      insecure_skip_verify = var.eda_insecure_skip_verify
    }
  }
}

resource "terraform_data" "eda_test" {
  # timestamp() changes every plan so after_update always re-fires the action
  input = timestamp()

  lifecycle {
    action_trigger {
      events  = [after_create, after_update]
      actions = [action.aap_eda_eventstream_post.eda_test]
    }
  }
}
