# Lesson 5 — Terraform AWS Infrastructure

Terraform project that provisions core AWS infrastructure using reusable modules:
a remote state backend (S3 + DynamoDB), a network (VPC), and a container registry (ECR).

## Project structure

```
lesson-5/
├── main.tf            # Connects all modules and configures the AWS provider
├── backend.tf         # S3 backend for remote state + DynamoDB locking
├── outputs.tf         # Aggregated outputs from all modules
├── modules/
│   ├── s3-backend/    # S3 bucket + DynamoDB table for Terraform state
│   ├── vpc/           # VPC, subnets, Internet/NAT gateways, route tables
│   └── ecr/           # ECR repository
└── README.md
```

## Modules

### s3-backend
Creates the resources for centralized, safe state storage:
- S3 bucket for the Terraform state file, with **versioning** (state history) and **AES256 encryption**.
- DynamoDB table (`LockID`) for **state locking** to prevent concurrent changes.
- Outputs: S3 bucket name/URL and DynamoDB table name.

### vpc
Builds the network layer:
- VPC with a `10.0.0.0/16` CIDR block.
- 3 public and 3 private subnets across 3 availability zones.
- Internet Gateway for public subnets and a NAT Gateway for private subnets.
- Public and private route tables with associations.
- Outputs: VPC ID, public/private subnet IDs.

### ecr
Creates a container registry:
- ECR repository with **scan on push** enabled.
- Lifecycle policy (keep last 10 images) and a repository access policy.
- Outputs: ECR repository URL.

## Commands

```bash
terraform init      # Initialize providers and backend
terraform plan      # Preview changes
terraform apply     # Create the infrastructure
terraform destroy   # Remove all created resources
```

## First run (bootstrap)

The S3 backend needs the bucket and DynamoDB table to exist before it can be used.
On the very first run:

1. Comment out the `backend "s3"` block in `backend.tf`.
2. Run `terraform init` and `terraform apply` to create the bucket and table.
3. Uncomment the `backend "s3"` block.
4. Run `terraform init` again and confirm migrating the state to S3.

## Cleanup

Run `terraform destroy` after review to avoid AWS charges. The S3 bucket and
DynamoDB table hold the state, so remove/migrate the state before destroying them.
