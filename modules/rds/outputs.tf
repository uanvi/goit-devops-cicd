output "db_subnet_group_name" {
  description = "Name of the DB subnet group"
  value       = aws_db_subnet_group.default.name
}

output "security_group_id" {
  description = "Security group protecting the database"
  value       = aws_security_group.rds.id
}

output "standard_endpoint" {
  description = "RDS address (null when use_aurora = true)"
  value       = one(aws_db_instance.standard[*].address)
}

output "standard_port" {
  description = "RDS port (null when use_aurora = true)"
  value       = one(aws_db_instance.standard[*].port)
}

output "standard_identifier" {
  description = "RDS identifier (null when use_aurora = true)"
  value       = one(aws_db_instance.standard[*].identifier)
}

output "aurora_cluster_endpoint" {
  description = "Aurora writer endpoint (null when use_aurora = false)"
  value       = one(aws_rds_cluster.aurora[*].endpoint)
}

output "aurora_reader_endpoint" {
  description = "Aurora reader endpoint (null when use_aurora = false)"
  value       = one(aws_rds_cluster.aurora[*].reader_endpoint)
}

output "aurora_port" {
  description = "Aurora port (null when use_aurora = false)"
  value       = one(aws_rds_cluster.aurora[*].port)
}

output "aurora_cluster_identifier" {
  description = "Aurora cluster identifier (null when use_aurora = false)"
  value       = one(aws_rds_cluster.aurora[*].cluster_identifier)
}
