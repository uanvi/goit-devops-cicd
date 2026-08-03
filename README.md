# Lesson 7 — Django on EKS with Helm

Terraform provisions VPC, ECR and an EKS cluster in AWS; a Helm chart deploys a Django
application with a ConfigMap, a LoadBalancer Service and an HPA.

```
.
├── django/            # Django app + Dockerfile (from lesson 4)
├── terraform/         # VPC, ECR, EKS, S3/DynamoDB backend
│   └── modules/       # s3-backend, vpc, ecr, eks
└── charts/
    ├── django-app/    # deployment, service, configmap, secret, hpa, postgres
    └── metrics-server/# required for HPA CPU metrics
```

Detailed notes: [`terraform/README.md`](terraform/README.md), [`charts/README.md`](charts/README.md).

## Prerequisites

Terraform >= 1.6, AWS CLI v2 (configured), Docker, kubectl, Helm 3.

## 1. Infrastructure

```bash
cd terraform

# first run only: bucket must exist before the S3 backend can be used
terraform init -backend=false -reconfigure
terraform apply -target=module.s3_backend

# enable the backend and provision everything else (~15 min)
terraform init -migrate-state
terraform apply
```

Outputs: `ecr_repository_url`, `eks_cluster_name`, `eks_cluster_endpoint`,
`eks_configure_kubeconfig`.

## 2. Push the image to ECR

```bash
cd ..
ECR_URL=$(terraform -chdir=terraform output -raw ecr_repository_url)

aws ecr get-login-password --region us-east-1 \
  | docker login --username AWS --password-stdin "${ECR_URL%%/*}"

docker build -t django-app ./django
docker tag django-app "$ECR_URL:latest"
docker push "$ECR_URL:latest"
```

If `$ECR_URL` differs from `image.repository` in `charts/django-app/values.yaml`, update it.

## 3. Connect kubectl

```bash
aws eks update-kubeconfig --region us-east-1 --name lesson-7-eks
kubectl get nodes
```

## 4. Deploy with Helm

```bash
# metrics-server first — the HPA reads CPU metrics from it
helm dependency update charts/metrics-server
helm upgrade --install metrics-server charts/metrics-server -n kube-system

helm upgrade --install django-app charts/django-app
```

## 5. Verify

```bash
kubectl get pods                      # db-*, django-app-django-* → Running
kubectl get svc django-app-django     # EXTERNAL-IP = ELB DNS name
kubectl get hpa django-app-django     # MINPODS 2, MAXPODS 6, TARGETS .../70%
curl http://<EXTERNAL-IP>/
```

Load test to watch the HPA scale up:

```bash
kubectl run load --rm -it --image=busybox --restart=Never -- \
  sh -c 'while true; do wget -q -O- http://django-app-django/; done'

kubectl get hpa django-app-django -w
```

## Chart parameters

`charts/django-app/values.yaml`:

| Key | Default | Description |
|---|---|---|
| `image.repository` / `image.tag` | ECR URL / `latest` | Django image |
| `service.type` / `service.port` | `LoadBalancer` / `8000` | Service exposed on port 80 |
| `replicaCount` | `2` | Initial replicas |
| `autoscaling.minReplicas` / `maxReplicas` | `2` / `6` | HPA bounds |
| `autoscaling.targetCPUUtilizationPercentage` | `70` | Scale-up threshold |
| `config.*` | — | Non-sensitive env vars, rendered into the ConfigMap |
| `secrets.djangoSecretKey` / `secrets.postgresPassword` | `change-me-in-production` | Rendered into the Secret |
| `postgres.image` | `postgres:17-alpine` | In-cluster database |

## Cleanup

```bash
helm uninstall django-app
helm uninstall metrics-server -n kube-system
terraform -chdir=terraform destroy
```

Delete the LoadBalancer Service before `terraform destroy` — otherwise the ELB keeps the
VPC subnets busy and the destroy fails.
