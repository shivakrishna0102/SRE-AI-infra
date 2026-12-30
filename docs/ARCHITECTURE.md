# SRE-AI-Infra Architecture

## Overview

SRE-AI-Infra is a complete infrastructure-as-code and MLOps stack designed to deploy production-grade AI/ML workloads on Kubernetes with site-reliability-engineering best practices built in.

## Architecture Layers

### 1. Infrastructure Layer (Terraform)
- **AWS VPC** with public and private subnets across 3 AZs
- **IAM roles** for EC2 instances with least-privilege access
- **EC2 worker nodes** forming a Kubernetes cluster
- **S3 backend** for Terraform state with DynamoDB locking (production-ready)

### 2. Platform Layer (Kubernetes)
- **Deployments** for AI training workloads
- **DaemonSets** for cluster monitoring (GPU device plugin)
- **Services** for internal cluster communication
- **Namespaced resource isolation** via Kubernetes namespaces

### 3. Application Layer (AI Workloads)
- **Python training pipeline** (`src/train.py`)
  - Structured logging for observability
  - Graceful shutdown handling (SIGINT/SIGTERM)
  - Environment validation before training
  - Deterministic training with reproducible seeds
- **Containerized** using Python:3.11-slim base image
- **Resource requests/limits** configured for QoS guarantees

### 4. CI/CD Layer (GitHub Actions)
- **Pipeline 1: Lint & Test**
  - Flake8 Python linting
  - Pytest unit tests
  - Terraform fmt/validate
  - Kubeval K8s validation
- **Pipeline 2: Deploy**
  - AWS credential configuration
  - Terraform apply for infrastructure
  - Kubectl apply for K8s workloads
  - Post-deployment verification

### 5. Operations Layer (Scripts & Tooling)
- **Makefile** one-command targets:
  - `make up` - Provision + deploy
  - `make down` - Tear down
  - `make lint` - Code quality checks
  - `make test` - Run tests
- **Bash scripts** for self-service operations
- **Progress logging** via `docs/progress.log`

## Key Design Principles

| Principle | Description |
|-----------|-------------|
| **Observability First** | All components export metrics/logs in standardized formats |
| **GitOps Workflow** | All changes go through pull requests; Terraform state is source of truth |
| **Self-Service** | Engineers can deploy/troubleshoot without manual intervention |
| **Cost-Aware** | Infrastructure scales down automatically; spending is visible |
| **Idempotent** | All operations can be re-run safely (Terraform, K8s apply) |
| **Secure By Default** | Least-privilege IAM, no public internet exposure unless needed |

## Component Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                    SRE-AI-INFRA STACK                           │
├─────────────────────────────┬───────────────────────────────────┤
│  GitHub Actions CI/CD       │  Terraform (infra/)                 │
│  ⇩ lint → test → deploy     │  ⇩ VPC → Subnets → EC2 → K8s        │
├─────────────────────────────┼───────────────────────────────────┤
│  Kubernetes Cluster         │  S3 Terraform State                 │
│  ⇩ Deployments → DaemonSets │  ⇩ DynamoDB Locking                 │
├─────────────────────────────┼───────────────────────────────────┤
│  AI Training Workload       │  GitOps Monitoring                  │
│  ⇩ train.py (Python)        │  ⇩ Prometheus + Grafana             │
├─────────────────────────────┼───────────────────────────────────┤
│  Self-Service Scripts       │  Documentation                      │
│  ⇩ Makefile → scripts/      │  ⇩ ARCHITECTURE.md → RUNBOOK.md     │
└─────────────────────────────┴───────────────────────────────────┘
```

## Environment Variables

| Variable | Required | Description |
|----------|----------|-------------|
| `DATA_DIR` | Yes | Path to training data directory |
| `MODEL_DIR` | Yes | Path to save trained models |
| `ENVIRONMENT` | No | Deployment environment (dev/staging/prod) |
| `AWS_REGION` | No | AWS region for infrastructure |

## Cost Estimate (us-east-1)

| Resource | Approximate Monthly Cost |
|----------|-------------------------|
| t3.medium x 3 nodes | ~$65 |
| S3 Standard storage | ~$5 |
| Data transfer (low) | ~$10 |
| **Total** | **~$80/month** |

*Note: Costs will vary based on actual usage and data transfer volumes.*

## Security Considerations

- **IAM Least Privilege**: EC2 roles only have needed permissions
- **No Hardcoded Secrets**: Use AWS Secrets Manager or GitHub Secrets
- **Private Subnets**: Worker nodes do not have public IPs
- **Terraform State Encryption**: S3 bucket enforces SSE-S3 encryption
- **VPC Isolation**: Public subnets only for internet-facing resources

## Scaling Strategy

### Horizontal Scaling (Kubernetes HPA)
```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: ai-training-hpa
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: ai-training
  minReplicas: 1
  maxReplicas: 10
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: 70
```

### Cluster Autoscaling
- Terraform configures launch templates with auto-scaling groups
- Node group min: 3, max: 6
- Triggers on pod pending due to insufficient resources

### Cost Optimization
- **Development**: 3 small nodes (t3.medium)
- **Staging**: 2 medium nodes + spot instances
- **Production**: Mixed on-demand + spot, auto-scaling based on load