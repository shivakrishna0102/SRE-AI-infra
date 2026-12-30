# SRE-AI-Infra Incident Response Runbook

## Overview

This runbook provides guided procedures for responding to common incidents 
in the SRE-AI-Infra stack. Follow the steps in order; skip steps that 
don't apply to your situation.

## Quick Reference

| Incident Type | First Step |
|--------------|------------|
| Pod not starting | `kubectl describe pod <pod-name>` |
| High CPU usage | `kubectl top pods` |
| Terraform apply failure | `cd infra && terraform apply` |
| Service unreachable | `kubectl get svc -A` |
| High error rate | Check logs + metrics |

---

## Section 1: Cluster Deployment Issues

### 1.1 Infrastructure Provisioning Failure

**Symptoms:**
- `terraform apply` fails or times out
- EC2 instances stuck in "pending" state
- VPC creation errors

**Troubleshooting Steps:**

1. **Check Terraform state**
   ```bash
   cd infra
   terraform state list
   terraform show -no-color terraform.tfstate
   ```

2. **Validate configuration**
   ```bash
   terraform fmt -check
   terraform validate
   ```

3. **Check AWS resources**
   - Verify IAM permissions for the tfstate role
   - Confirm S3 bucket exists and has correct policy
   - Check DynamoDB lock table availability

4. **Common fixes:**
   - Run `terraform init` to reinitialize backend
   - Check quota limits (EC2, VPC, IAM)
   - Review recent AWS API changes or restrictions

---

### 1.2 Kubernetes Cluster Not Ready

**Symptoms:**
- `kubectl get nodes` shows `NotReady` status
- `kubectl get pods` errors with "cannot connect to API server"

**Troubleshooting Steps:**

1. **Check node status**
   ```bash
   kubectl get nodes -o wide
   ```

2. **Verify kubeconfig**
   ```bash
   aws eks update-kubecluster --name <cluster-name> --region us-east-1
   ```

3. **Check control plane health**
   - AWS Console: EKS cluster status
   - Review CloudWatch logs for control plane events

4. **Common fixes:**
   - Restart kubelet: `systemctl restart kubelet`
   - Check node disk space: `df -h`
   - Verify security group rules allow necessary ports

---

## Section 2: AI Training Workload Issues

### 2.1 Pod Failing to Start

**Symptoms:**
- Pod status: `ErrImagePull`, `ImageNeverPull`, `CrashLoopBackOff`
- Container restarting continuously

**Troubleshooting Steps:**

1. **Describe the pod**
   ```bash
   kubectl describe pod -l app=ai-training
   ```

2. **Check image availability**
   - Verify the container image is accessible
   - Check ECR/repository permissions if using private registry
   - Ensure tag exists

3. **Validate resource requests**
   ```bash
   kubectl describe pod -l app=ai-training | grep -A 20 "Resources:"
   ```

4. **Common fixes:**
   - Pull image: `kubectl pull <image>:<tag>`
   - Increase resource limits
   - Check PVC binding if using volume claims

---

### 2.2 Training Job Crash or Hang

**Symptoms:**
- Job exits with error code
- Training loop never completes
- Out of memory (OOM) kills

**Troubleshooting Steps:**

1. **Check container logs**
   ```bash
   kubectl logs -l app=ai-training --previous
   ```

2. **Verify environment variables**
   ```bash
   kubectl exec -l app=ai-training -- env | sort
   ```

3. **Check resource usage**
   ```bash
   kubectl top pod -l app=ai-training
   ```

4. **Review application logs**
   - The `train.py` script logs to stderr with structured format
   - Look for "Received signal" messages (graceful shutdown)
   - Check for "Environment validation passed" or error messages

5. **Common causes and fixes:**
   - **Missing env vars**: Set `DATA_DIR` and `MODEL_DIR`
   - **Out of memory**: Increase pod memory limits
   - **Keyboard interrupt**: Send SIGTERM instead of SIGKILL for graceful shutdown
   - **Disk full**: Clean up scratch space, expand storage

---

### 2.3 Graceful Shutdown Issues

**Symptoms:**
- Training job killed without saving model checkpoint
- Data corruption on interrupt
- Incomplete epoch logging

**Troubleshooting Steps:**

1. **Signal handling check**
   ```bash
   # The train.py handler catches SIGINT/SIGTERM
   # Ensure SIGKILL is NOT used (cannot be caught)
   ```

2. **Check for pending shutdowns**
   - Review `docs/progress.log` for last training run status
   - Verify checkpoint directory is writable

3. **Best practices:**
   - Use `kubectl rollout pause/restart` instead of delete
   - Persist checkpoints to PVC or S3
   - Allow 30+ seconds for in-flight requests to complete

---

## Section 3: Networking Issues

### 3.1 Service Unreachable Within Cluster

**Symptoms:**
- `curl` to service IP returns connection refused
- DNS resolution fails for service name

**Troubleshooting Steps:**

1. **Check service status**
   ```bash
   kubectl get services -A | grep ai-training
   ```

2. **Verify endpoint addresses**
   ```bash
   kubectl get endpoints ai-training-service
   ```

3. **Check network policy**
   ```bash
   kubectl get networkpolicy -A
   ```

4. **Verify pod-to-pod communication**
   ```bash
   kubectl run test-pod --rm -i --restart=Never --image=curlimages/curl --rm=true -- /bin/sh -c "curl -s http://ai-training-service:8080/health"
   ```

5. **Common fixes:**
   - Ensure selector matches pod labels
   - Check that at least one pod is Ready
   - Verify ClusterIP is not conflicting with other services

---

### 3.2 External Access Issues

**Symptoms:**
- Can access service from within cluster
- Cannot access from external network

**Troubleshooting Steps:**

1. **Service type verification**
   ```bash
   kubectl get svc ai-training-service -o yaml
   ```

2. **Ingress/NLB check** (if applicable)
   ```bash
   kubectl get ingress -A
   aws elbv2 describe-load-balancers --names sre-ai-infra
   ```

3. **Security group rules**
   - Allow inbound 443/80 from 0.0.0.0/0 (ingress)
   - Allow outbound to internet (egress)

4. **Common fixes:**
   - Annotate service for LoadBalancer creation
   - Add missing security group rules
   - Check NLB target group health

---

## Section 4: Cost & Performance Issues

### 4.1 Unexpected Cost Spikes

**Symptoms:**
- AWS bill higher than expected
- Cluster running when not in use

**Troubleshooting Steps:**

1. **Identify running resources**
   ```bash
   aws ec2 describe-instances --filters "Name=tag:Environment,Values=dev" --query "Reservations[].Instances[].{ID: InstanceId, State: State.Name, Type: InstanceType}"
   ```

2. **Check for orphaned resources**
   - Terraform `destroy` left resources
   - EBS volumes not attached to anything
   - S3 buckets with unexpected objects

3. **Verify auto-scaling behavior**
   - Check HPA metrics
   - Review cluster autoscaler logs

4. **Cost optimization:**
   - `make down` to tear down dev environments
   - Use spot instances for non-critical workloads
   - Set cluster auto-scaler min=0 during off-hours

---

### 4.2 Performance Degradation

**Symptoms:**
- Training taking longer than usual
- High latency on API endpoints
- GPU underutilization

**Troubleshooting Steps:**

1. **Resource utilization**
   ```bash
   kubectl top nodes
   kubectl top pods
   ```

2. **Check for throttling**
   - CPU: `kubectl top pod` shows usage vs requests
   - Memory: Check OOM kills in pod status
   - GPU: `nvidia-smi` inside the node

3. **Network latency**
   - Check CNI plugin health
   - Verify no bandwidth saturation

4. **Optimization levers:**
   - Adjust HPA thresholds
   - Use node pool with GPU acceleration
   - Enable resource compression for model transfers

---

## Section 5: Emergency Procedures

### 5.1 Complete Cluster Destruction

**When to use:** Critical data breach, runaway costs, major misconfiguration

```bash
# 1. Drain all nodes
kubectl drain <node-name> --delete-emptydir-data --force

# 2. Destroy Terraform infrastructure
cd infra
terraform destroy -auto-approve

# 3. Verify cleanup
aws ec2 describe-instances --filters "Name=tag:Environment,Values=dev" --query "Reservations[].Instances[].InstanceId"
```

### 5.2 Data Recovery

**When to use:** Accidental model deletion, corrupted checkpoints

1. **Check Terraform state for resources**
   ```bash
   terraform state list | grep -iE 's3|efs|storage'
   ```

2. **EBS snapshots** (if using for data persistence)
   ```bash
   aws ec2 describe-snapshots --owner-ids <account-id>
   ```

3. **S3 versioning** (if enabled)
   ```bash
   aws s3api list-object-versions --bucket sre-ai-infra-tfstate
   ```

---

## Monitoring & Alerting

### Prometheus Metrics Endpoints

| Metric | Description | Critical Threshold |
|--------|-------------|-------------------|
| `cpu_usage_percent` | CPU utilization per pod | > 80% for 5min |
| `memory_usage_percent` | Memory utilization per pod | > 90% for 5min |
| `pod_restart_count` | Container restart frequency | > 5 in 10min |
| `training_job_duration` | Training job runtime | > 2x expected |
| `infra_cost_usd_hourly` | Estimated hourly cost | > $5/hr (dev) |

### Alert Rules (Prometheus)

```yaml
groups:
- name: sre-ai-alerts
  rules:
  - alert: HighCpuUsage
    expr: avg_over_time(cpu_usage_percent[5m]) > 0.8
    for: 5m
    labels:
      severity: warning
    annotations:
      summary: "High CPU usage on AI training pods"
      description: "CPU utilization above 80% for 5 minutes"

  - alert: TrainingJobFailed
    expr: failed(training_job_completed[1h]) > 0
    for: 1m
    labels:
      severity: critical
    annotations:
      summary: "AI training job has failed"
      description: "Training job has not completed successfully in the last hour"
```

## Logging Strategy

### Application Logs (train.py)
- **Format**: Structured JSON for log aggregation
- **Output**: stderr → captured by Kubernetes log collector
- **Fields**: timestamp, level, message, epoch, loss, accuracy

### Kubernetes Logs
```bash
# View real-time logs
kubectl logs -f -l app=ai-training

# View previous container logs (after restart)
kubectl logs -l app=ai-training --previous

# Tail specific pod
kubectl logs -f $(kubectl get pod -l app=ai-training -o jsonpath='{.items[0].metadata.name}')
```

### Log Aggregation
- CloudWatch Logs agent or Fluent Bit configured to collect pod logs
- Logs stored in CloudWatch for 30-day retention
- Searchable via AWS Console or `aws logs tail` CLI

## Escalation Path

```
Level 1: On-call Engineer (this runbook)
Level 2: SRE Team Lead (if unresolved after 2 hours)
Level 3: Platform Team (if cluster-level issue)
Level 4: AWS Support (if AWS infrastructure issue)
```

**Always document your findings in `docs/progress.log` after resolving an incident.**

---
*Last updated: 2026-12-28*
*Runbook version: 1.0.0*