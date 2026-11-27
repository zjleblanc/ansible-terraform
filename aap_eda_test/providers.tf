# AAP EDA eventstream action test (HCP CLI-driven + Local execution)
terraform {
  required_version = "1.17.2"

  cloud {
    organization = "zleblanc"

    workspaces {
      name = "aap_eda_test"
    }
  }

  required_providers {
    aap = {
      source  = "ansible/aap"
      version = "=1.4.0"
    }
  }
}

# Controller API auth (required by provider Configure even when only using the action).
# Prefer workspace vars or AAP_HOSTNAME / AAP_TOKEN env.
provider "aap" {
  host                 = var.aap_host
  token                = var.aap_token
  insecure_skip_verify = var.aap_insecure_skip_verify
  timeout              = var.aap_timeout
}
