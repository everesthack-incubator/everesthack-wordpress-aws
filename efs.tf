resource "aws_efs_file_system" "eh_efs" {
  creation_token = "${local.name}_efs"
  encrypted      = true

  tags = merge(local.tags, { Name = "${local.name}_efs" })
}

resource "aws_security_group" "eh_efs_sg" {
  name        = "${local.name}_efs_sg"
  description = "Security group to allow NFS from wordpress workers to EFS"
  vpc_id      = module.eh_vpc.vpc_id

  ingress {
    from_port       = 2049
    to_port         = 2049
    protocol        = "tcp"
    security_groups = [aws_security_group.eh_worker_sg.id]
  }
}

resource "aws_efs_mount_target" "efs_target" {
  count           = length(var.private_subnets)
  file_system_id  = aws_efs_file_system.eh_efs.id
  subnet_id       = local.private_subnet_ids[count.index]
  security_groups = [aws_security_group.eh_efs_sg.id]
}
