# S3 backend for storing Terraform state with DynamoDB locking.
# NOTE: on the first run keep this commented out, create the bucket and table
# with the s3_backend module, then uncomment and run `terraform init` again
# to migrate the state to S3.
terraform {
  backend "s3" {
    bucket         = "uanvi-terraform-state-lesson-5"
    key            = "lesson-5/terraform.tfstate"
    region         = "us-west-2"
    dynamodb_table = "terraform-locks"
    encrypt        = true
  }
}
