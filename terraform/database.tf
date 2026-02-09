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

  instance_class = "db.r5.2xlarge"

  allocated_storage     = 100
  max_allocated_storage = 500
  storage_type          = "gp2"
  storage_encrypted     = true

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.database.id]

  multi_az = false

  publicly_accessible = true

  deletion_protection = false

  backup_retention_period = 0
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  skip_final_snapshot = true

  performance_insights_enabled = false

  tags = {
    Name = "ml-classifier-db"
  }
}

