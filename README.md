# Terraform `rds` module (RDS / Aurora)

A reusable module that creates either a single RDS instance or an Aurora cluster,
depending on `use_aurora`. In both cases it also creates a DB subnet group, a security
group and a parameter group.

The branch also carries the previous homework (EKS, ECR, Jenkins, Argo CD) — see
[Rest of the stack](#rest-of-the-stack).

## Layout

```
.
├── main.tf, backend.tf, variables.tf, outputs.tf
├── modules/rds/        rds.tf, aurora.tf, shared.tf, variables.tf, outputs.tf
├── modules/            s3-backend, vpc, ecr, eks, jenkins, argo-cd
├── charts/django-app/  application Helm chart
├── django/             Docker build context
└── Jenkinsfile
```

`modules/rds` files: `shared.tf` — subnet group and security group, `rds.tf` —
`aws_db_instance` + parameter group, `aurora.tf` — cluster, writer, readers + cluster
parameter group.

## Usage

Standard RDS (PostgreSQL):

```hcl
module "rds" {
  source = "./modules/rds"

  name                       = "myapp-db"
  use_aurora                 = false
  engine                     = "postgres"
  engine_version             = "17.2"
  parameter_group_family_rds = "postgres17"
  instance_class             = "db.t3.micro"
  allocated_storage          = 20

  db_name            = "appdb"
  username           = "postgres"
  password           = var.rds_master_password
  vpc_id             = module.vpc.vpc_id
  subnet_private_ids = module.vpc.private_subnet_ids
  subnet_public_ids  = module.vpc.public_subnet_ids

  tags = { Environment = "dev" }
}
```

Aurora cluster (PostgreSQL-compatible) — same block with three values changed:

```hcl
  use_aurora                    = true
  engine_cluster                = "aurora-postgresql"
  engine_version_cluster        = "15.3"
  parameter_group_family_aurora = "aurora-postgresql15"
  aurora_replica_count          = 1
  instance_class                = "db.t3.medium"
```

The password is never committed. Put it in `terraform.tfvars` (gitignored) or export
`TF_VAR_rds_master_password`:

```hcl
rds_master_password = "CHANGE_ME"
rds_use_aurora      = false
```

Then:

```bash
terraform init
terraform plan
terraform apply
```

## Variables

| Variable | Type | Default | Description |
|---|---|---|---|
| `name` | string | — | Name prefix for all resources |
| `use_aurora` | bool | `false` | `true` → Aurora cluster, `false` → single RDS instance |
| `engine` | string | `postgres` | RDS engine (`postgres`, `mysql`) |
| `engine_version` | string | `17.2` | RDS engine version |
| `parameter_group_family_rds` | string | `postgres17` | Parameter group family, must match the engine major version |
| `engine_cluster` | string | `aurora-postgresql` | Aurora engine |
| `engine_version_cluster` | string | `15.3` | Aurora engine version |
| `parameter_group_family_aurora` | string | `aurora-postgresql15` | Aurora cluster parameter group family |
| `aurora_replica_count` | number | `1` | Number of Aurora read replicas |
| `instance_class` | string | `db.t3.micro` | Instance class for RDS and for Aurora instances |
| `allocated_storage` | number | `20` | Storage in GB (RDS only) |
| `db_name` | string | — | Initial database name |
| `username` | string | — | Master username |
| `password` | string (sensitive) | — | Master password |
| `vpc_id` | string | — | VPC to place the security group in |
| `subnet_private_ids` | list(string) | — | Subnets for the DB subnet group |
| `subnet_public_ids` | list(string) | — | Used instead of private ones when `publicly_accessible = true` |
| `publicly_accessible` | bool | `false` | Expose the endpoint publicly |
| `multi_az` | bool | `false` | Multi-AZ for RDS (ignored by Aurora) |
| `backup_retention_period` | number | `0` | Backup retention in days; Aurora raises 0 to 1 |
| `db_port` | number | `5432` | Port opened in the security group (MySQL: 3306) |
| `allowed_cidr_blocks` | list(string) | `["10.0.0.0/16"]` | CIDRs allowed to reach the database |
| `parameters` | map(string) | `max_connections`, `log_statement`, `work_mem` | Engine parameters for the parameter group |
| `tags` | map(string) | `{}` | Tags applied to every resource |

## Changing the database

- **RDS → Aurora**: set `use_aurora = true`. This destroys `aws_db_instance` and creates
  a cluster with a writer and `aurora_replica_count` readers.
- **Engine / version**: change `engine` + `engine_version` together with
  `parameter_group_family_rds` (for Aurora — `engine_cluster`, `engine_version_cluster`,
  `parameter_group_family_aurora`). The family must match the major version, otherwise
  AWS rejects the parameter group.
- **MySQL**: `engine = "mysql"`, `parameter_group_family_rds = "mysql8.0"`,
  `db_port = 3306`.
- **Instance class**: `instance_class`. Aurora does not support `db.t3.micro` — use
  `db.t3.medium` or larger.
- **Parameters**: override the `parameters` map; keys must exist in the chosen family.

`backup_retention_period` defaults to `0` to stay inside the free tier.

## Rest of the stack

Terraform also provisions VPC, ECR, EKS, Jenkins and Argo CD. Jenkins builds the Django
image with Kaniko, pushes it to ECR, bumps the tag in `charts/django-app/values.yaml`
and pushes to Git; Argo CD watches the same branch and syncs the chart into the cluster.

```mermaid
flowchart LR
  Repo[(Git repo)] --> Jenkins
  Jenkins -->|Kaniko| ECR[(ECR)]
  Jenkins -->|bump values.yaml| Repo
  Repo --> ArgoCD --> App[django-app in EKS]
  ECR --> App
```

`GIT_PUSH_BRANCH` in the Jenkinsfile and `gitops_target_revision` in `variables.tf` must
point at the same branch — currently `lesson-db-module`.

Jenkins admin credentials come from AWS Secrets Manager:

```bash
aws secretsmanager create-secret --name "jenkins/admin" \
  --secret-string '{"username":"admin","password":"<PASSWORD>"}' --region us-east-1
```

Apply order on a clean account:

```bash
terraform init -backend=false -reconfigure
terraform apply -target=module.s3_backend
terraform init -migrate-state
terraform apply
terraform output -raw eks_configure_kubeconfig | bash
```

Run `terraform destroy` when finished — Jenkins, Argo CD and the database all cost money.
Delete the LoadBalancer services first, otherwise the ELBs keep the subnets busy.
