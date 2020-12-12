resource "aws_security_group" "allow_traffic_from_internet" {
  name        = "${local.name}_elb_allow_traffic_sg"
  description = "Security group to allow HTTPS traffic from internet to the ELB"
  vpc_id      = module.eh_vpc.vpc_id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.cidr]
  }
}

resource "aws_security_group" "eh_worker_sg" {
  name        = "${local.name}_worker_sg"
  description = "Security group for wordpress workers: HTTP from the ELB, SSH from the bastion"
  vpc_id      = module.eh_vpc.vpc_id

  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.allow_traffic_from_internet.id]
  }

  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.allow_ssh_from_internet.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

module "eh_asg" {
  source  = "terraform-aws-modules/autoscaling/aws"
  version = "~> 3.0"

  name = "${local.name}_wordpress"

  # Launch configuration
  lc_name = "${local.name}_lc"


  image_id                     = var.instance_ami
  instance_type                = var.instance_type
  recreate_asg_when_lc_changes = true
  max_instance_lifetime        = 604800

  security_groups   = [aws_security_group.eh_worker_sg.id]
  load_balancers    = [module.eh_elb.this_elb_id]
  health_check_type = "ELB"
  # user_data installs packages and may seed RDS/EFS on first boot
  health_check_grace_period = 900
  spot_price                = var.worker_spot_price

  root_block_device = [
    {
      volume_size = "30"
      volume_type = "gp2"
    },
  ]

  # Auto scaling group
  asg_name            = "${local.name}_asg"
  vpc_zone_identifier = local.private_subnet_ids
  min_size            = var.worker_min_size
  max_size            = var.worker_max_size
  # Not managed after creation, so applies don't undo the scaling policy
  desired_capacity = null

  # Wait for new instances to pass ELB health checks before the old ASG is
  # destroyed when the launch configuration changes
  wait_for_elb_capacity     = var.worker_min_size
  wait_for_capacity_timeout = "20m"
  key_name                  = aws_key_pair.eh_key_pair.key_name
  user_data_base64          = base64encode(data.template_file.eh_instance_user_data.rendered)

  tags_as_map = local.tags

}