# SRE-AI-Infra

**SRE-AI-Infra** is a complete infrastructure-as-code and MLOps stack that demonstrates how to build production-grade, observable, and reliable AI/ML platforms on Kubernetes.

## Elevator Pitch

This project bridges the gap between **Software Engineering** and **Site Reliability Engineering** for AI workloads. It provides:

- **Terraform** for infrastructure provisioning (cloud resources, VPCs, networking)
- **Kubernetes** manifests for deploying AI training pipelines and serving models
- **GitHub Actions** CI/CD pipelines for automated testing, linting, and deployment
- **Bash scripts** for self-service operations and cluster management
- **Python training code** (`src/train.py`) as a reference AI workload
- **Comprehensive documentation** including runbooks, architecture diagrams, and progress tracking
- **One-command Makefile** targets for common operations

## Quick Start

```bash
# Initialize the infrastructure
make up

# Deploy the AI training pipeline
make deploy

# Tear down resources
make down
```

## Philosophy

- **Observability first**: All components export metrics and logs in standardized formats
- **GitOps workflow**: All changes go through pull requests; Terraform state is the source of truth
- **Self-service**: Engineers can deploy and troubleshoot without manual intervention
- **Cost-aware**: Infrastructure scales down automatically; spending is visible and predictable

## Directory Structure

```
SRE-AI-infra/
├── .github/workflows/       # CI/CD pipelines (GitHub Actions)
├── infra/                   # Terraform modules for the cluster
├── k8s/                     # K8s manifests (Deployments, DaemonSets)
├── scripts/                 # Bash scripts (self-service deployment)
├── src/                     # Python AI training code (train.py)
├── docs/                    # The "Why" and the "How"
│   ├── progress.log         # Daily "I did this" journal
│   ├── RUNBOOK.md           # Incident response guide
│   └── ARCHITECTURE.md      # Diagrams/Description of the stack
├── README.md                # The "Elevator Pitch" for your portfolio
└── Makefile                 # One-command shortcuts (make up, make down)
```

## Getting Started

1. Clone the repo and install prerequisites: `terraform`, `kubectl`, `helm`
2. Run `make init` to set up the environment
3. Review `docs/ARCHITECTURE.md` for the architecture overview
4. Run `make up` to provision infrastructure and deploy workloads
5. Check `docs/progress.log` for deployment journal

## License

MIT