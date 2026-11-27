# -----------------------------------------------------------------------------
# Ansible Automation Platform (provider Configure)
# -----------------------------------------------------------------------------
variable "aap_host" {
  type        = string
  description = "AAP Controller base URL (e.g. https://aap.example.com)"
}

variable "aap_token" {
  type        = string
  sensitive   = true
  description = "AAP token for Controller API access (or set AAP_TOKEN)"
}

variable "aap_insecure_skip_verify" {
  type        = bool
  default     = false
  description = "Skip TLS verification for AAP API"
}

variable "aap_timeout" {
  type        = number
  default     = 5
  description = "Timeout in seconds for AAP API requests (0 = no timeout)"
}

# -----------------------------------------------------------------------------
# EDA Event Stream POST (action)
# -----------------------------------------------------------------------------
variable "eda_event_stream_url" {
  type        = string
  description = "EDA Event Stream POST URL (org Variable Set TF_VAR_eda_event_stream_url is fine)"
}

variable "eda_insecure_skip_verify" {
  type        = bool
  default     = true
  description = "Skip TLS verification when POSTing to the Event Stream"
}

variable "organization_name" {
  type        = string
  default     = "Default"
  description = "AAP organization name included in the event payload"
}

variable "job_template_name" {
  type        = string
  default     = "Terraform // EDA // Hello"
  description = "Job template name included in the event payload (template_type = job)"
}

variable "limit" {
  type        = string
  default     = "all"
  description = "Ansible limit included in the event payload"
}

variable "template_type" {
  type        = string
  default     = "job"
  description = "Template type in the event payload: job or workflow_job"
}
