data "sws_network" "default" { name = var.network_name }

locals {
  prefix = var.prefix
}

# ── Message Queue ──────────────────────────────────────────────────────────
# Managed RabbitMQ-style broker. Single broker for dev, set
# `queue_flavor = "m1.large"` for production. Same security model as
# managed_database: VIP on private network only by default.

resource "sws_queue" "events" {
  count = var.queue_enabled ? 1 : 0

  name = "${local.prefix}-events"
  config = jsonencode({
    flavor_id  = var.queue_flavor
    network_id = data.sws_network.default.id
    engine     = "rabbitmq"
    version    = "3.13"
  })
}

# ── Notifications ──────────────────────────────────────────────────────────
# Per-channel notification target. Severity routes the channel to alarms
# / lifecycle events at that level or higher.

resource "sws_notification" "channels" {
  for_each = var.notification_channels

  name = "${local.prefix}-${each.key}"
  config = jsonencode({
    type     = each.value.type
    target   = each.value.target
    severity = each.value.severity
  })
}

# ── Streaming (Kafka) ──────────────────────────────────────────────────────
# Same resource as the Big Data module's Kafka — sws_kafka exposes the
# Streaming product. We keep it here because customers shipping events
# through Webhooks → Kafka don't think of it as a Big Data thing.

resource "sws_kafka" "stream" {
  count = var.streaming_enabled ? 1 : 0

  name = "${local.prefix}-stream"
  config = jsonencode({
    flavor_id     = "m1.medium"
    broker_count  = var.streaming_broker_count
    storage_gb    = var.streaming_storage_gb
    network_id    = data.sws_network.default.id
    kafka_version = var.streaming_version
  })
}

# ── Container Registry ─────────────────────────────────────────────────────
# Private container registry. Pull/push at `<name>.cr.savannaa.com`.
# Authentication uses the same API key as terraform.

resource "sws_registry" "private" {
  name = "${local.prefix}-${var.registry_name}"
  config = jsonencode({
    public = false
  })
}

# ── CI/CD pipelines ────────────────────────────────────────────────────────
# One pipeline per git source. Module defaults to zero pipelines; declare
# them in terraform.tfvars to enable. Each pipeline emits a webhook URL
# you wire into your git provider so pushes trigger builds.

resource "sws_pipeline" "ci" {
  for_each = var.pipelines

  name = "${local.prefix}-${each.key}"
  config = jsonencode({
    git_url     = each.value.git_url
    git_branch  = each.value.git_branch
    build_image = each.value.build_image
    on_push     = each.value.on_push
  })
}

# ── Webhooks ───────────────────────────────────────────────────────────────
# Webhooks aren't a separate terraform resource on Savannaa today —
# they're emitted by the resources that need them:
#
#   * sws_pipeline emits a build-trigger webhook in its `webhook_url`
#     attribute. Use that URL inside your git provider's webhook config.
#   * sws_notification with type="webhook" forwards alarm events to an
#     external HTTPS endpoint you provide.
#
# A standalone sws_webhook resource (for arbitrary inbound events that
# fan out to a queue / pipeline / lambda) is on the provider roadmap at
# https://github.com/savannaacloud/terraform-provider-sws.
# Until then, configure inbound webhooks at:
#   https://savannaa.com/integration/webhooks
