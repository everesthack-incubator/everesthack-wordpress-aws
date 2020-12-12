locals {
  private_subnet_ids = module.eh_vpc.private_subnets
  public_subnet_ids  = module.eh_vpc.public_subnets
}
resource "aws_security_group" "eh_db_sg" {
  name        = "${local.name}_db_sg"
  description = "rds sg for ${local.name}"
  vpc_id      = module.eh_vpc.vpc_id

  ingress {
    from_port = 3306
    to_port   = 3306
    protocol  = "tcp"

    security_groups = [aws_security_group.eh_worker_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

}

# Unique final snapshot name, so destroying a second deployment with the same
# db_instance_name does not collide with the snapshot left by the first.
resource "random_id" "db_final_snapshot" {
  byte_length = 4
}

module "eh_db" {
  create_db_instance        = var.db_create
  create_db_option_group    = var.db_create
  create_db_parameter_group = var.db_create
  create_db_subnet_group    = var.db_create

  source  = "terraform-aws-modules/rds/aws"
  version = "~> 2.0"

  identifier = "mysql-${var.db_instance_name}"

  engine               = "mysql"
  engine_version       = "8.0.16"
  family               = "mysql8.0"
  major_engine_version = "8.0"
  instance_class       = var.db_instance_type
  allocated_storage    = 10
  storage_encrypted    = true
  multi_az             = var.db_multi_az
  apply_immediately    = false
  deletion_protection  = var.db_deletion_protection
  ca_cert_identifier   = "rds-ca-2019"

  name     = var.db_name
  username = var.db_user
  password = var.db_password
  port     = "3306"

  vpc_security_group_ids = [aws_security_group.eh_db_sg.id]

  maintenance_window = "Sat:00:00-Sat:03:00"
  backup_window      = "03:00-06:00"

  backup_retention_period = 30

  subnet_ids = local.private_subnet_ids

  final_snapshot_identifier = "mysql-${var.db_instance_name}-final-${random_id.db_final_snapshot.hex}"

  tags = local.tags
}
