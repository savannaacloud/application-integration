variable "prefix" {
  description = "Prefix for every resource name so multiple environments coexist."
  type        = string
  default     = "appint-demo"
}

variable "region" {
  description = "Savannaa region: ng-abuja-1 or ng-lagos-1."
  type        = string
  default     = "ng-abuja-1"
}

variable "network_name" {
  description = "Name of an existing network (defaults to 'default')."
  type        = string
  default     = "default"
}

# ── Message Queue ──────────────────────────────────────────────────────────

variable "queue_enabled" {
  description = "Create a RabbitMQ-style managed message queue."
  type        = bool
  default     = true
}

variable "queue_flavor" {
  description = "Compute size for the queue broker."
  type        = string
  default     = "m1.small"
}

# ── Notifications ──────────────────────────────────────────────────────────

variable "notification_channels" {
  description = <<-EOT
    Map of channel-name → spec. Each channel is a notification endpoint
    (email, slack webhook, sms, etc). Module ships an ops-team email
    channel + a slack channel as defaults.
  EOT
  type = map(object({
    type     = string                  # email | slack | sms | webhook
    target   = string                  # email address, slack webhook URL, phone number, or HTTPS endpoint
    severity = optional(string, "info")
  }))
  default = {
    "ops-email" = {
      type     = "email"
      target   = "ops@example.com"
      severity = "warn"
    }
    "ops-slack" = {
      type     = "slack"
      target   = "https://hooks.slack.com/services/PLACEHOLDER"
      severity = "info"
    }
  }
}

# ── Streaming (Kafka) ──────────────────────────────────────────────────────

variable "streaming_enabled" {
  description = "Spin up a managed Kafka cluster (the platform's Streaming product)."
  type        = bool
  default     = true
}

variable "streaming_broker_count" {
  description = "Number of Kafka brokers — 3 is the minimum for production HA."
  type        = number
  default     = 3
}

variable "streaming_storage_gb" {
  description = "Per-broker storage (GiB)."
  type        = number
  default     = 50
}

variable "streaming_version" {
  description = "Kafka version."
  type        = string
  default     = "3.7"
}

# ── Container Registry ─────────────────────────────────────────────────────

variable "registry_name" {
  description = "Container registry name (becomes the host part of pull URLs: \"<name>.cr.savannaa.com/...\")."
  type        = string
  default     = "appint-demo"
}

# ── CI/CD ──────────────────────────────────────────────────────────────────

variable "pipelines" {
  description = <<-EOT
    Map of pipeline-name → spec. Each pipeline points at a git source +
    triggers on push. Provider's pipeline resource is Tier-3 generic;
    the config blob is forwarded to the platform CI/CD engine.
  EOT
  type = map(object({
    git_url     = string
    git_branch  = optional(string, "main")
    build_image = optional(string, "ubuntu:24.04")
    on_push     = optional(bool, true)
  }))
  default = {}
}
