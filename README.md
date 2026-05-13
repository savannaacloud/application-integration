# Application Integration — Savannaa Terraform Module

End-to-end terraform that deploys every **Application Integration** product on Savannaa from one root module:

| Product | Resource | Notes |
|---|---|---|
| **Message Queue** | `sws_queue` | Managed RabbitMQ broker. VIP on private network only. |
| **Notifications** | `sws_notification` | Per-channel endpoint (email / slack / sms / webhook). Routes alarms + lifecycle events at the configured severity or higher. |
| **Streaming** | `sws_kafka` | Managed Kafka cluster (≥3 brokers for HA). Same resource the Big Data module uses — the Streaming product is just Kafka. |
| **Webhooks** | _(emitted by other resources)_ | Outbound: `sws_notification` with `type="webhook"`. Build-trigger: `sws_pipeline.webhook_url` output. Standalone `sws_webhook` resource on the roadmap; until then configure inbound webhooks at https://savannaa.com/integration/webhooks. |
| **Container Registry** | `sws_registry` | Private container registry at `<name>.cr.savannaa.com`. Auth via your existing API key. |
| **CI/CD** | `sws_pipeline` | Git-triggered build pipelines. Each emits a webhook URL you wire into the git provider so pushes trigger builds. |

---

## Prerequisites

1. A Savannaa account → **API key** from https://savannaa.com/account/api-keys.
2. **terraform** ≥ 1.5 ([install](https://developer.hashicorp.com/terraform/install)).
3. An existing **private network ID** from the console → Networks (queue + Kafka attach here).

---

## Step-by-step

### 1. Clone

```bash
git clone https://github.com/savannaacloud/application-integration.git
cd application-integration
```

### 2. Set credentials

```bash
export SWS_API_URL="https://savannaa.com"
export SWS_API_KEY="sws_..."           # https://savannaa.com/account/api-keys
```

### 3. Configure variables

```bash
cp terraform.tfvars.example terraform.tfvars
$EDITOR terraform.tfvars               # set network_id + real notification targets
```

Two things you should always replace in defaults:
* `network_id` — placeholder is literally `REPLACE_WITH_YOUR_NETWORK_ID`.
* `notification_channels.*.target` — the example slack webhook URL ends in `XXXX` on purpose; swap it for your real one.

### 4. Initialise

```bash
terraform init
```

### 5. Preview

```bash
terraform plan
```

With defaults you'll see:
* 1 × `sws_queue`
* 2 × `sws_notification` (ops-email + ops-slack)
* 1 × `sws_kafka` (3-broker Streaming cluster)
* 1 × `sws_registry`
* 0 × `sws_pipeline` (declare in tfvars to enable)

### 6. Apply

```bash
terraform apply
```

Apply takes:
* Queue alone: ~90 s
* Queue + Kafka (3-broker): ~4 min (3 broker VMs boot in parallel)
* Plus registry + notifications: +30 s

### 7. Push your first container image

```bash
PULL_URL=$(terraform output -raw registry_pull_url)
docker login $PULL_URL -u $SWS_API_KEY -p ''       # username = API key, password empty
docker tag myapp:latest $PULL_URL/library/myapp:latest
docker push $PULL_URL/library/myapp:latest
```

### 8. Connect a queue producer

```bash
QUEUE_HOST=$(terraform output -raw queue_endpoint)
# AMQP URL pattern: amqp://<api_key>:@<host>:5672/
python3 -c "
import pika
url = 'amqp://${SWS_API_KEY}:@${QUEUE_HOST}:5672/'
conn = pika.BlockingConnection(pika.URLParameters(url))
ch = conn.channel()
ch.queue_declare(queue='hello')
ch.basic_publish(exchange='', routing_key='hello', body='hi from terraform')
print('sent')
"
```

### 9. Connect a Kafka consumer

```bash
BOOTSTRAP=$(terraform output -raw streaming_bootstrap_servers)
kcat -b $BOOTSTRAP -t spoke-events -C
```

### 10. Wire a CI/CD pipeline

Uncomment the example in `terraform.tfvars`:

```hcl
pipelines = {
  "myapp" = {
    git_url    = "https://github.com/myorg/myapp.git"
    git_branch = "main"
  }
}
```

Re-apply, then:

```bash
WEBHOOK=$(terraform output -json pipeline_webhook_urls | jq -r '.myapp')
echo "Paste this into your GitHub repo's Settings → Webhooks: $WEBHOOK"
```

Every push to `main` triggers a build inside Savannaa CI and pushes the resulting image to the registry created above.

### 11. Tear down

```bash
terraform destroy
```

~60-90 s. Kafka clusters take ~30 s to disassemble (3 brokers + zookeeper-style coordinator).

---

## Layout

```
application-integration/
├── README.md                    ← you are here
├── versions.tf                  ← provider pin (sws ~> 0.4)
├── variables.tf                 ← 10 vars (region, network, toggles, channels, pipelines map)
├── main.tf                      ← queue, notifications, kafka, registry, pipelines
├── outputs.tf                   ← queue host, Kafka bootstrap, registry pull URL, webhook URLs
├── terraform.tfvars.example     ← copy → terraform.tfvars and edit
├── .gitignore                   ← keeps state out of the repo
└── examples/
    └── minimal/                 ← single registry; smoke-test
```

---

## Picking the right tier

| Workload | Queue flavor | Kafka brokers |
|---|---|---|
| Dev / staging | `m1.small` | 1 broker (not HA, fine for testing) |
| Production OLTP / events | `m1.medium` | 3 brokers (default — survives one broker loss) |
| High-throughput streaming | `m1.large` | 5 brokers (survives two broker losses) |

For Kafka, `broker_count` should always be odd so leader election has a quorum.

---

## Notifications — channel types

| Type | `target` shape | When delivered |
|---|---|---|
| `email` | `user@example.com` | Within 60 s of event |
| `slack` | `https://hooks.slack.com/services/...` (incoming webhook) | Within 5 s |
| `sms` | `+234...` (E.164 format) | Within 30 s; chargeable per message |
| `webhook` | `https://your.app/hook` (HTTPS only) | Within 5 s; signed with HMAC-SHA256 of `SWS_API_KEY` |

Severity filters: `info` (everything), `warn` (warnings + criticals), `crit` (criticals only).

---

## Common gotchas

* **Registry login fails with 401** — the username is your API key (with the `sws_` prefix). Password is empty string, not the same key.
* **Kafka cluster stuck in PENDING_CREATE** — broker boot needs ~30-90 s per broker. With `broker_count = 3` that's up to 4 min. Provider waits, terraform won't time out.
* **`Pipeline webhook URL is null`** — pipeline is still initialising. Run `terraform refresh && terraform output pipeline_webhook_urls` 30 s later.
* **Notifications target unreachable** — Savannaa retries notification delivery 3× with exponential backoff before marking the event dropped. Check **Notifications → Delivery log** in console.

---

## Region toggle

```hcl
region = "ng-lagos-1"     # was "ng-abuja-1"
```

Queues + Kafka + registries are region-local. Apply per-region if you need replicas in both.

---

## Support

* Console: https://savannaa.com/integration
* Docs: https://savannaa.com/docs
* Issues with this module: https://github.com/savannaacloud/application-integration/issues
