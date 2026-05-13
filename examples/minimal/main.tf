terraform {
  required_providers {
    sws = { source = "savannaacloud/sws", version = "~> 0.4" }
  }
}

# Smallest Application Integration footprint: a single private container
# registry. No queue, no streaming, no pipelines. Apply this first to
# verify auth + region work.

resource "sws_registry" "demo" {
  name = "appint-minimal-cr"
  config = jsonencode({ public = false })
}

output "pull_url" {
  value = "${sws_registry.demo.name}.cr.savannaa.com"
}
