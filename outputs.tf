output "queue_id" {
  value       = try(sws_queue.events[0].id, null)
  description = "Message queue id. null when queue_enabled = false."
}

output "queue_endpoint" {
  description = "AMQP endpoint your producers/consumers connect to."
  value       = try(sws_queue.events[0].ip, null)
}

output "notification_channel_ids" {
  value = { for k, v in sws_notification.channels : k => v.id }
}

output "streaming_id" {
  value       = try(sws_kafka.stream[0].id, null)
  description = "Streaming (Kafka) cluster id. null when streaming_enabled = false."
}

output "streaming_bootstrap_servers" {
  description = "Comma-separated broker host:port list — use as bootstrap.servers in your client config."
  value       = try(sws_kafka.stream[0].bootstrap_servers, null)
}

output "registry_id" {
  value = sws_registry.private.id
}

output "registry_pull_url" {
  description = "Use this as the prefix for docker pull / docker push."
  value       = "${sws_registry.private.name}.cr.savannaa.com"
}

output "pipeline_ids" {
  value = { for k, v in sws_pipeline.ci : k => v.id }
}

output "pipeline_webhook_urls" {
  description = "Per-pipeline build-trigger webhook URLs. Wire into your git provider's webhook config."
  value       = { for k, v in sws_pipeline.ci : k => try(v.webhook_url, null) }
  sensitive   = true
}
