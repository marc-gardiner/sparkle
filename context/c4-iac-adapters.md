# C4 IaC Adapters

This file defines the recognition rules and resource taxonomies used by the **c4-container** and **c4-verifier** agents to walk infrastructure-as-code (IaC) files and inventory the compute, stateful, and messaging resources that become C4 containers.

## How to Use This File

- **c4-container agent (master mode)** loads this file at synthesis time to build its Infrastructure Inventory.
- **c4-verifier agent (iac mode)** loads it to perform an independent re-walk for cross-checking.

Both agents apply the same rules to the same files. The verifier is genuinely independent because it computes its own inventory from source, not from the manifest. Discrepancies between the manifest's inventory and the verifier's re-walk indicate either a bug in the c4-container agent or stale state — both worth surfacing.

## Resource Taxonomy

C4 containers correspond to runtime resources that **execute code** or **store/transport data** in the C4 model's sense. We classify IaC resources into four classes:

| Class | Examples | Becomes a C4 Container? | Mermaid Node Type |
|-------|----------|:----------------------:|-------------------|
| **Compute** | EC2, ECS Service, ECS Task, Lambda, App Runner, Fargate, K8s Deployment/StatefulSet/Job/CronJob/DaemonSet, Cloud Run, Cloud Functions, App Engine service, App Service, Container Apps, Function App, Azure VM, Container Group, Compose service, Procfile process, Vercel/Netlify/Fly/Render/Railway service | Yes | `Container(...)` |
| **Stateful** | RDS, DynamoDB, ElastiCache, S3 (business-data), EFS, Cosmos DB, Cloud SQL, Spanner, Bigtable, Firestore, Storage Account, Redis, PVC bound to a class, OpenSearch / Elasticsearch / Solr | Yes | `ContainerDb(...)` |
| **Messaging** | SQS, SNS, EventBridge, Kinesis, MSK, Pub/Sub topic/subscription, Service Bus queue/topic, EventHub, Confluent Kafka, RabbitMQ (managed) | Yes | `Container_Queue(...)` |
| **Boundary** | IAM (roles, policies, users), VPC, subnets, security groups, route tables, NAT, Route53, ACM, KMS keys, Secrets Manager (metadata), CloudWatch alarms / log groups, X-Ray, CloudTrail, Config Rules, GuardDuty | **No** — record as Boundary Infrastructure | n/a |

### Edge Cases

- **S3 bucket** holding application data → Stateful (`ContainerDb`). S3 holding Terraform state, build artifacts, or CDN-fronted static assets → boundary (Terraform state) or supporting (build artifacts) or **promote to a Container** when it serves user traffic via a website/CDN config (`Container(s3-website, ...)`).
- **KMS key** = encryption boundary for application data → mention in the container's `Security` notes; do not promote.
- **Secrets Manager / Parameter Store**: secret VALUES are boundary. When a secret is rendered as an env var by a compute resource, the secret name appears in that container's `Deployment Configuration` but does not get a container of its own.
- **Cloudflare Workers / DNS / CDN**: Workers = compute. DNS records / CDN rules without compute = boundary unless they are the system's edge-routing layer (then promote to `Container_Ext` representing the edge).
- **K8s `Service`**: a network endpoint, not a deployable unit — skip. K8s `Ingress` similarly. The Pod-spec containers are inside Deployments/StatefulSets/etc., which we already inventory.
- **K8s `ConfigMap` / `Secret`**: boundary. Surface them in the consuming container's deployment configuration.
- **Helm release** itself is not a container — its rendered manifests are. Render before classifying.

When in doubt, ask: "If this resource were missing, would the system stop running, lose data, or fail to communicate?" If yes → C4 container. If no → boundary.

## Image-Source Cross-Reference Rules

For every compute resource that references an image string (ECS task definition, K8s Pod spec, Cloud Run, App Service container_apps, etc.), attempt to trace the image to a Dockerfile in the repo:

1. **Direct path match**: when the IaC has a `build` block (compose `build: <path>`, K8s manifest with `imagePullPolicy: Never` and known build context), match the path against repo Dockerfiles directly.
2. **Tag substitution**: when the image tag is a build-time substitution (`${var.image_tag}`, `${IMAGE_TAG}`, `${CI_COMMIT_SHA}`, `:latest`), match by image NAME against Dockerfile-emitting CI workflow files (`.github/workflows/*.yml`, `.gitlab-ci.yml`, `azure-pipelines.yml`, `buildspec.yml`, `Jenkinsfile`).
3. **Repository name matching**: when image is `<registry>/<repo>:<tag>`, match `<repo>` against directory names that contain a Dockerfile (heuristic — prefer if 1:1).
4. **External marker**: images from public registries with version tags (`postgres:16`, `redis:7`, `nginx:1.25`, `traefik:v3`, `mongo:7`) are external — record `image: external (<registry-path>)` and the resulting container has `Source: external` (still a C4 container, just sourceless).
5. **Registry-only**: when image is `<account>.dkr.ecr.<region>.amazonaws.com/<repo>:<tag>` and no Dockerfile in the repo emits this image, mark `UNTRACEABLE` and the verifier flags it.

When an image cannot be traced AND is not an external public-registry image, the verifier flags `UNTRACEABLE_IMAGE`. The c4-container agent records the trace status in the inventory's `Image / Runtime` column.

## Adapters

Each adapter lists: file globs, recognition strategy, compute resource types, stateful resource types, messaging resource types, parse strategy notes.

### Terraform / OpenTofu

- **File patterns**: `**/*.tf`, `**/*.tf.json`, `**/terragrunt.hcl`
- **Recognition**: parse `resource "<TYPE>" "<NAME>" { ... }` blocks
- **Strategy**: source parsing only (Terraform state lives in a backend, not the repo)

**AWS compute**: `aws_instance`, `aws_ecs_service`, `aws_ecs_task_definition`, `aws_lambda_function`, `aws_eks_node_group`, `aws_app_runner_service`, `aws_batch_job_definition`, `aws_lightsail_instance`, `aws_ec2_fleet`, `aws_emr_cluster` (compute layer)

**AWS stateful**: `aws_db_instance`, `aws_db_cluster`, `aws_dynamodb_table`, `aws_elasticache_cluster`, `aws_elasticache_replication_group`, `aws_efs_file_system`, `aws_dax_cluster`, `aws_neptune_cluster`, `aws_redshift_cluster`, `aws_opensearch_domain`, `aws_docdb_cluster`, `aws_s3_bucket` (when consumed by application logic — heuristic: skip if the bucket name contains `tfstate`, `logs`, `cloudtrail`)

**AWS messaging**: `aws_sqs_queue`, `aws_sns_topic`, `aws_kinesis_stream`, `aws_kinesis_firehose_delivery_stream`, `aws_msk_cluster`, `aws_eventbridge_bus`, `aws_cloudwatch_event_rule` (only when target is a compute resource — otherwise boundary)

**GCP compute**: `google_compute_instance`, `google_cloud_run_service`, `google_cloud_run_v2_service`, `google_cloudfunctions_function`, `google_cloudfunctions2_function`, `google_app_engine_service`, `google_kubernetes_engine_node_pool`, `google_cloud_run_v2_job`

**GCP stateful**: `google_sql_database_instance`, `google_redis_instance`, `google_storage_bucket` (heuristic same as AWS), `google_firestore_database`, `google_bigtable_instance`, `google_spanner_instance`, `google_bigquery_dataset` (when consumed by application; otherwise analytics/boundary)

**GCP messaging**: `google_pubsub_topic`, `google_pubsub_subscription`

**Azure compute**: `azurerm_app_service`, `azurerm_function_app`, `azurerm_linux_function_app`, `azurerm_windows_function_app`, `azurerm_container_group`, `azurerm_container_app`, `azurerm_kubernetes_cluster_node_pool`, `azurerm_virtual_machine`, `azurerm_linux_virtual_machine`, `azurerm_windows_virtual_machine`, `azurerm_virtual_machine_scale_set`

**Azure stateful**: `azurerm_sql_database`, `azurerm_mssql_database`, `azurerm_cosmosdb_account`, `azurerm_redis_cache`, `azurerm_storage_account` (heuristic same as AWS), `azurerm_postgresql_server`, `azurerm_mysql_server`

**Azure messaging**: `azurerm_servicebus_namespace`, `azurerm_servicebus_queue`, `azurerm_servicebus_topic`, `azurerm_eventhub`, `azurerm_eventhub_namespace`

**Boundary (record but skip C4 container)**: `aws_iam_*`, `aws_vpc`, `aws_subnet`, `aws_security_group`, `aws_route53_*`, `aws_acm_certificate`, `aws_kms_key`, `aws_secretsmanager_secret_*`, `aws_cloudwatch_*`, `aws_xray_*`, equivalents in `google_*` and `azurerm_*` namespaces.

### AWS CDK

- **File patterns**: `**/cdk.json`, `**/cdk.context.json`, `**/lib/*.ts`, `**/lib/*.py`, `**/lib/*.go`, `**/lib/*.java`, `**/cdk.out/*.template.json`
- **Recognition**: in source, `new aws_lambda.Function(...)`, `new aws_ecs.FargateService(...)`, etc. In synthesized output, the templates are CloudFormation.
- **Strategy**: PREFER reading synthesized CFN templates in `cdk.out/` (deterministic, post-construct-tree). If `cdk.out/` is gitignored or absent, fall back to source class-name heuristics.

When parsing source:
- TypeScript / JavaScript: `new <module>.<ClassName>(this, '<id>', { ... })`
- Python: `<ClassName>(self, '<id>', ... )`
- Java / .NET: `new <ClassName>(this, "<id>", ...)`

Map class names to CFN resource families using the same compute/stateful/messaging taxonomy as Terraform AWS / GCP / Azure (CDK class names mirror the underlying CFN resource).

### Pulumi

- **File patterns**: `**/Pulumi.yaml`, `**/Pulumi.*.yaml`, `**/index.ts`, `**/__main__.py`, `**/main.go`, `**/Program.cs`
- **Recognition**: `new aws.lambda.Function(...)`, `new aws.ecs.Service(...)`, `aws_native.lambda.Function(...)`, similar to CDK
- **Strategy**: state lives in a Pulumi backend (Pulumi Cloud / S3 / etc.), not the repo. Source-only parsing using class-name heuristics scoped to the supported resource types.
- **Multi-language gotcha**: Pulumi supports TypeScript, Python, Go, .NET, Java, YAML. Adapter must handle all six. `Pulumi.yaml` (YAML mode) is the most parseable; the others require language-aware tokenization.

### Azure Bicep

- **File patterns**: `**/*.bicep`, `**/*.bicepparam`
- **Recognition**: `resource <name> '<API>' = { ... }` and `module <name> '<path>' = { ... }`
- **Compute types** (resource API patterns): `Microsoft.Web/sites`, `Microsoft.Web/serverfarms`, `Microsoft.Web/sites/slots`, `Microsoft.Web/staticSites`, `Microsoft.ContainerInstance/containerGroups`, `Microsoft.App/containerApps`, `Microsoft.App/managedEnvironments`, `Microsoft.Compute/virtualMachines`, `Microsoft.Compute/virtualMachineScaleSets`, `Microsoft.ContainerService/managedClusters`
- **Stateful**: `Microsoft.Sql/servers`, `Microsoft.Sql/servers/databases`, `Microsoft.DocumentDB/databaseAccounts`, `Microsoft.Cache/Redis`, `Microsoft.Storage/storageAccounts`, `Microsoft.DBforPostgreSQL/*`, `Microsoft.DBforMySQL/*`
- **Messaging**: `Microsoft.ServiceBus/namespaces`, `Microsoft.EventHub/namespaces`, `Microsoft.EventGrid/topics`
- **Strategy**: source parsing. Modules are recursive — follow `module <name> '<path>'` to nested files.

### AWS SAM

- **File patterns**: `**/template.yaml`, `**/template.yml`, `**/sam.yaml`, `**/sam.yml`, `**/.aws-sam/build/template.yaml`
- **Recognition**: CFN with the `Transform: AWS::Serverless-2016-10-31` directive AND/OR resources of types `AWS::Serverless::Function`, `AWS::Serverless::Api`, `AWS::Serverless::HttpApi`, `AWS::Serverless::StateMachine`, `AWS::Serverless::SimpleTable`, `AWS::Serverless::LayerVersion`
- **Strategy**: PREFER `.aws-sam/build/template.yaml` (post-transform = real CFN resources). Otherwise source-parse and apply the SAM-to-CFN transform mentally:
  - `AWS::Serverless::Function` → Compute (Lambda)
  - `AWS::Serverless::Api` / `HttpApi` → boundary (API Gateway)
  - `AWS::Serverless::StateMachine` → Compute (Step Functions)
  - `AWS::Serverless::SimpleTable` → Stateful (DynamoDB)

### CloudFormation

- **File patterns**: `**/cloudformation*.{yml,yaml,json}`, `**/cfn*.{yml,yaml,json}`, `**/*-stack.{yml,yaml,json}`, `**/template.{yml,yaml,json}` (when not SAM; check for `Transform`)
- **Recognition**: top-level `AWSTemplateFormatVersion` + `Resources:` map; resource types follow `AWS::<Service>::<ResourceType>` naming
- **Strategy**: source parsing. Resource type families mirror Terraform AWS — apply the same compute/stateful/messaging/boundary classification.

### K8s Manifests (raw)

- **File patterns**: `**/k8s/**/*.{yaml,yml}`, `**/manifests/**/*.{yaml,yml}`, `**/deploy/**/*.{yaml,yml}`, plus any YAML containing `apiVersion: apps/v1` / `apiVersion: batch/v1` / `apiVersion: v1` with `kind:` matching the resource list below
- **Compute kinds**: `Deployment`, `StatefulSet`, `DaemonSet`, `Job`, `CronJob`, `Pod` (when standalone — rare), `ReplicaSet` (when standalone — usually owned by Deployment, skip), `ReplicationController`
- **Stateful kinds**: `PersistentVolumeClaim` (only when bound to a non-default StorageClass and consumed by a stateful workload — heuristic). Most stateful infra in K8s comes via operators (e.g., `Postgresql`, `KafkaCluster`, `Redis`) — recognize CRD `kind:` strings via a maintained list (Postgres operator: `Postgresql`, `Cluster`; Strimzi Kafka: `Kafka`, `KafkaTopic`; Redis: `RedisFailover`).
- **Messaging kinds**: typically operator CRDs (`KafkaTopic`, `RabbitmqCluster`, `NATS`, etc.) — same operator-CRD recognition rule.
- **Skip kinds (boundary or non-container)**: `Service`, `Ingress`, `IngressClass`, `NetworkPolicy`, `ConfigMap`, `Secret`, `ServiceAccount`, `ClusterRole`, `Role`, `RoleBinding`, `ClusterRoleBinding`, `PodDisruptionBudget`, `HorizontalPodAutoscaler`, `Namespace`, `LimitRange`, `ResourceQuota`
- **Strategy**: source parsing. For multi-document YAML files (`---` separators), iterate each document.

### Helm Charts

- **File patterns**: `**/Chart.yaml`, `**/templates/*.{yaml,yml}`, `**/values*.{yaml,yml}`
- **Strategy**: PREFER rendering. If `helm` is on PATH, run `helm template <chart-dir> --values <values-file>` for each release found, parse the rendered output as raw K8s manifests. If `helm` is not available, statically read `templates/` and replace `{{ .Values.<key> }}` substitutions with the corresponding `values.yaml` keys (best-effort) — flag the result as `(rendered: heuristic)`.
- A `Chart.yaml` itself is not a container; the rendered Deployment / StatefulSet / etc. inside it is.

### Kustomize

- **File patterns**: `**/kustomization.{yaml,yml}`
- **Strategy**: PREFER `kubectl kustomize <dir>` if `kubectl` is on PATH; otherwise treat each `bases:` and `resources:` reference as a path to additional K8s manifests (recurse statically). Apply K8s adapter rules to the result. Patches/overlays are flagged but the base resource still produces one container.

### Docker Compose

- **File patterns**: `**/docker-compose*.{yml,yaml}`, `**/compose*.{yml,yaml}`
- **Recognition**: top-level `services:` map; each service entry = one container
- **Service classification**:
  - Compute by default
  - Heuristic for stateful: image starts with `postgres`, `mysql`, `mariadb`, `mongo`, `redis`, `cassandra`, `couchdb`, `elasticsearch`, `opensearch`, `clickhouse`, `cockroachdb`, `etcd`, `consul` → `Stateful`
  - Heuristic for messaging: image starts with `rabbitmq`, `kafka`, `nats`, `nsqio/nsq`, `streamnative/pulsar`, `redpandadata/redpanda` → `Messaging`
- **Image cross-reference**: when a service has both `image:` AND `build:`, the build context is the source link.

### Dockerfile (alone)

- **File patterns**: `Dockerfile*`, `**/Dockerfile*`, `**/Containerfile`
- **Recognition**: a Dockerfile is an IMAGE recipe, **not a deployable unit by itself**. It produces an image that other IaC types reference (`image: <name>:<tag>`).
- **Strategy**: do NOT emit Dockerfiles as containers. Instead, build a Dockerfile inventory (path → image name(s) emitted via CI) used by image-source cross-referencing. If the project has only Dockerfiles (no orchestrator IaC), the c4-container agent infers a single container per Dockerfile and flags the result as `Inferred: yes (no orchestrator IaC found)`.

### Serverless Framework

- **File patterns**: `**/serverless.yml`, `**/serverless.yaml`, `**/serverless.ts`, `**/serverless.js`, `**/serverless.json`
- **Recognition**: `functions:` map (each function = one Lambda compute container), `resources:` block (CFN — apply CFN adapter to inner content), top-level `provider: aws|gcp|azure`
- **Strategy**: source parsing. Each function entry produces a compute container.

### PaaS Shorthand

- **Vercel** (`**/vercel.json`): each entry under `functions:` or `builds:` → compute container; `routes:` and `headers:` are boundary
- **Netlify** (`**/netlify.toml`, `**/netlify.json`): each `[functions]` block + each `[[edge_functions]]` → compute container
- **Fly.io** (`**/fly.toml`): one container per `[processes]` entry; the top-level `[[mounts]]` indicates stateful storage
- **Heroku** (`**/Procfile`, `**/app.json`): each Procfile process type (`web`, `worker`, `release`, etc.) = one compute container; `app.json` `addons` entries (postgres, redis) → stateful containers
- **Render** (`**/render.yaml`): each entry under `services:` = one container; `databases:` = stateful
- **Railway** (`**/railway.json`, `**/railway.toml`): each service entry = one container
- **GAE** (`**/app.yaml`): one compute container per file; `service:` field names it
- **AWS Amplify** (`**/amplify.yml`, `**/amplify/backend/api/*`, `**/amplify/backend/function/*`): each function entry = compute; each api entry depends on type (REST/GraphQL → API Gateway/AppSync — boundary; the backing functions are containers)

### CI Workflow Files (image-source cross-reference only)

- **File patterns**: `.github/workflows/*.{yml,yaml}`, `.gitlab-ci.yml`, `azure-pipelines.yml`, `buildspec.yml`, `Jenkinsfile`, `bitbucket-pipelines.yml`, `.circleci/config.yml`
- **Use**: the c4-container agent reads these only to extract `docker build` / `docker push` invocations and the image names they emit. This populates the Dockerfile → image-name map for cross-referencing. CI files do NOT produce containers.

## Inventory Output Schema

Each inventoried resource MUST be emitted with:

```yaml
resource_id: aws_ecs_service.api               # Stable, IaC-derived
type: ECS Service                              # Human-readable resource type
class: Compute                                 # Compute | Stateful | Messaging
iac_source:
  - file: terraform/ecs.tf
    line: 142
    declaration: 'resource "aws_ecs_service" "api"'
image:
  string: 'XXXXX.dkr.ecr.us-east-1.amazonaws.com/api:${var.image_tag}'
  trace: 'apps/api/Dockerfile'                 # OR 'external (postgres:16)' OR 'untraceable'
ports: [8080]
runtime: 'Node.js 20 (FROM in apps/api/Dockerfile)'
replicas: 3                                    # When known
region: us-east-1                              # When known
maps_to_container: api                         # Filled at synthesis; matches per-container detail filename
```

The c4-container agent serializes the inventory as Markdown tables in `c4-manifest.md` § Infrastructure Resources and § Boundary Infrastructure. The c4-verifier consumes the same schema.

## Multi-IaC Reconciliation

A single C4 container may be backed by multiple IaC declarations:

- **Terraform** declares `aws_ecs_service.api`
- **Dockerfile** at `apps/api/Dockerfile` emits the image
- **Helm chart** at `charts/api/` declares the dev environment's K8s Deployment
- **GitHub Actions** workflow at `.github/workflows/build.yml` builds and pushes the image

All four entries appear in the per-container detail's `Infrastructure Resources` section. The PRIMARY entry (the one that defines runtime existence) is the orchestrator-level resource (ECS service / K8s Deployment / Lambda) — Dockerfiles, Helm values overrides, and CI workflows are SECONDARY and supportive.

The verifier flags `DOUBLE_MAPPED` only when two DIFFERENT C4 containers reference the SAME primary resource (e.g., two per-container docs both claim `aws_ecs_service.api` — a synthesis bug).

## Adapter Recognition Order

When walking the repo, apply adapters in this order (later adapters refine earlier results):

1. CI workflow files → build the Dockerfile→image map
2. Dockerfile, Containerfile → register image emitters
3. Compose, Procfile, fly.toml, render.yaml, railway.json, vercel.json, netlify.toml, app.yaml → "thin" PaaS containers
4. Helm chart render → K8s manifests
5. Kustomize render → K8s manifests
6. Raw K8s manifests
7. CFN, SAM-rendered, CDK-synthesized → CFN resources
8. SAM source (when no rendered output) → CFN-equivalent
9. CDK source (when no synthesized output) → CFN-equivalent
10. Pulumi source → cloud-resource equivalent
11. Bicep → ARM / Azure resources
12. Terraform / OpenTofu → cloud resources

Conflicting declarations (same resource defined in two adapters) MUST surface as a `DOUBLE_DECLARED` warning in the manifest's Inventory; the c4-container agent picks the most specific declaration as primary and lists the rest in the per-container detail.

## When NO IaC Is Found

If the repo has zero IaC matches across all adapters:
- Fall back to the legacy "components → containers" mapping documented in `agents/c4-container-agent.md`
- Mark every resulting container as `Inferred: yes (no IaC found)`
- The verifier in `iac` mode is a no-op (skips with `IaC_NOT_PRESENT` status — not a failure)
- Recommend (in the run report) that the user add at least one IaC source to enable infrastructure-aware modelling
