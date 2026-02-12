# Database Subnet Group
resource "aws_db_subnet_group" "main" {
  name       = "ml-classifier-db-subnet"
  subnet_ids = data.aws_subnets.private.ids

  tags = {
    Name = "ml-classifier-db-subnet"
  }
}

# Database Security Group
resource "aws_security_group" "database" {
  name        = "ml-classifier-database"
  description = "Security group for ML classifier database"
  vpc_id      = data.aws_vpc.main.id

  ingress {
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.main.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "ml-classifier-database"
  }
}

# RDS PostgreSQL Instance
resource "aws_db_instance" "main" {
  identifier = "ml-classifier-db"

  engine         = "postgres"
  engine_version = "13.7"

  # Over provisioned. Changed instance size from db.r5.2xlarge (8 vCPU, 64GB) to db.r5.large (2 vCPU, 16GB) for cost savings. 
  # Monitor and adjust if needed.
  instance_class = "db.r5.large"

  allocated_storage     = 100
  max_allocated_storage = 500
  # Changed from gp2 to gp3. cheaper with better performance
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.database.id]

  # Changed to enable Multi-AZ for high availability and automatic failover. prevents outages like the 2 hour.
  multi_az = true

  # Database must not be publicly accessible. exposing database to the internet is major security vulnerability.
  publicly_accessible = false

  # enable deletion protection to prevent accidental database deletion.
  deletion_protection = true

  # Changed to enable automated backups with 7 day retention.
  # previoudly no backups configured. any data loss would be unrecoverable.
  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  # Disable skip_final_snapshot to ensure recovery point on deletion.
  skip_final_snapshot       = false
  final_snapshot_identifier = "ml-classifier-db-final-snapshot"

  # Enable Performance Insights for database monitoring.
  # This was disabled during the DB connection incident and team had no visibility.
  performance_insights_enabled          = true
  performance_insights_retention_period = 7

  tags = {
    Name = "ml-classifier-db"
  }
}

