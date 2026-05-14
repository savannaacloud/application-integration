output "queue_id" {
  value       = try(sws_queue.events[0].id, null)
  description = "Message queue id. null when queue_enabled = false."
}

output "queue_endpoint_console_url" {
  description = "Open the queue in the console to see its AMQP endpoint + credentials. The provider's sws_queue is an envelope shape; the broker URL is rendered server-side."
  value       = try("https://savannaa.com/messaging/queues/${sws_queue.events[0].id}", null)
}

output "notification_channel_ids" {
  value = { for k, v in sws_notification.channels : k => v.id }
}

output "streaming_id" {
  value       = try(sws_kafka.stream[0].id, null)
  description = "Streaming (Kafka) cluster id. null when streaming_enabled = false."
}

output "streaming_console_url" {
  description = "Open the Kafka cluster in the console to copy bootstrap.servers + SASL credentials. Or call GET /api/messaging/kafka/<id> for the JSON."
  value       = try("https://savannaa.com/messaging/streaming/${sws_kafka.stream[0].id}", null)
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

output "pipeline_console_urls" {
  description = "Per-pipeline console URLs. Open each one to copy its build-trigger webhook URL (rendered server-side; not exposed via terraform state for security)."
  value       = { for k, v in sws_pipeline.ci : k => "https://savannaa.com/devtools/pipelines/${v.id}" }
}
