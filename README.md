# CI/CD with Jenkins and Argo CD (lessons 8-9)

Terraform provisions VPC, ECR, an EKS cluster, Jenkins and Argo CD.
Jenkins builds the Django image and pushes it to ECR, then bumps the image tag in
`charts/django-app/values.yaml` and pushes to Git. Argo CD watches the same branch and
syncs the chart into the cluster.

```mermaid
flowchart LR
  Repo[(Git repo)] --> Jenkins
  Jenkins -->|Kaniko| ECR[(ECR)]
  Jenkins -->|bump values.yaml| Repo
  Repo --> ArgoCD
  ArgoCD --> App[django-app in EKS]
  ECR --> App
```

Jenkins and Argo CD are exposed via LoadBalancer services and cost money — run
`terraform destroy` when finished.

## Layout

```
.
├── main.tf, backend.tf, variables.tf, outputs.tf
├── modules/            s3-backend, vpc, ecr, eks, jenkins, argo-cd
├── charts/django-app/  deployment, service, configmap, secret, hpa, postgres
├── charts/metrics-server/
├── django/             application + Dockerfile
└── Jenkinsfile
```

Both Jenkins and Argo CD use the `lesson-8-9` branch — `GIT_PUSH_BRANCH` in the
Jenkinsfile and `gitops_target_revision` in `variables.tf` must stay in sync.

## Prerequisites

Terraform >= 1.6, AWS CLI v2, kubectl, Helm 3, a GitHub PAT with `repo` scope.

Jenkins admin credentials are read from AWS Secrets Manager. Create the secret once:

```bash
aws secretsmanager create-secret \
  --name "jenkins/admin" \
  --secret-string '{"username":"admin","password":"<PASSWORD>"}' \
  --region us-east-1
```

## 1. Apply Terraform

```bash
terraform init -backend=false -reconfigure
terraform apply -target=module.s3_backend   # S3 + DynamoDB
terraform init -migrate-state               # move state to S3
terraform apply                             # VPC, ECR, EKS, Jenkins, Argo CD (~20 min)

terraform output -raw eks_configure_kubeconfig | bash
```

Two nodes are needed for Jenkins and Argo CD to coexist:

```bash
aws eks update-nodegroup-config \
  --cluster-name lesson-8-9-eks --nodegroup-name lesson-8-9-eks-nodes \
  --scaling-config minSize=1,maxSize=2,desiredSize=2 --region us-east-1
```

## 2. Configure Jenkins

```bash
kubectl get svc -n jenkins                                    # EXTERNAL-IP
aws secretsmanager get-secret-value --secret-id jenkins/admin \
  --query SecretString --output text | jq -r .password        # password
```

In the UI:

1. **Manage Jenkins → Credentials → Global → Add Credentials** — kind *Username with
   password*, your GitHub username and PAT, ID `github-token`.
2. **New Item → `django-app` → Pipeline** — *Pipeline script from SCM* → Git,
   repository `https://github.com/uanvi/goit-devops-cicd.git`, branch `*/lesson-8-9`,
   script path `Jenkinsfile`.
3. **Build Now**. The first run fails while Jenkins registers the pipeline parameters;
   use **Build with Parameters** afterwards.

Stages: `Checkout` → `Resolve ECR coordinates` → `Build and push image (Kaniko)` →
`Bump Helm values and push`.

## 3. Verify Argo CD

```bash
kubectl get svc -n argocd
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d
```

Log in as `admin`. The `django-app` Application should be **Synced** and **Healthy**
after Jenkins pushes a new tag. The app itself:

```bash
kubectl get svc django-app-django   # EXTERNAL-IP = ELB DNS
```

HPA needs metrics-server:

```bash
helm dependency update charts/metrics-server
helm upgrade --install metrics-server charts/metrics-server -n kube-system
kubectl get hpa django-app-django
```

## Cleanup

```bash
terraform destroy
```

Delete the LoadBalancer services first, otherwise the ELBs keep the subnets busy and
`destroy` fails.

## Notes

- EKS auth tokens expire after ~15 minutes. If `terraform apply` runs longer, the
  Kubernetes provider fails on credentials — just re-run it.
- Push the branch to GitHub before creating the Jenkins job, otherwise Jenkins fails
  with `couldn't find remote ref`.
- ELB DNS names take 3-5 minutes to resolve after a Service is created.
- Argo CD repo-server needs more than the default memory; `modules/argo-cd/values.yaml`
  sets `768Mi` to avoid OOMKills.
