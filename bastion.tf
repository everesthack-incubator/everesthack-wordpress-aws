data "aws_ami" "amazon_linux_2" {
  most_recent = true

  owners = ["amazon"]

  filter {
    name   = "owner-alias"
    values = ["amazon"]
  }

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm*"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

resource "aws_security_group" "allow_ssh_from_internet" {
  name        = "${local.name}_bastion_sg"
  description = "Security group to allow ssh traffic from trusted networks"
  vpc_id      = module.eh_vpc.vpc_id

  ingress {
    from_port = 22
    to_port   = 22
    protocol  = "tcp"

    cidr_blocks = var.ssh_allowed_cidrs
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

}

#-------------- Stable public IP for the bastion ---------------------
# The bastion is replaced by its ASG (spot interruptions, AMI updates), so it
# attaches this Elastic IP to itself at boot.
resource "aws_eip" "bastion" {
  vpc  = true
  tags = merge(local.tags, { Name = "${local.name}_bastion" })
}

data "aws_iam_policy_document" "bastion_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "bastion_eip" {
  statement {
    actions   = ["ec2:AssociateAddress"]
    resources = ["*"]
  }
}

resource "aws_iam_role" "bastion" {
  name               = "${local.name}_bastion"
  assume_role_policy = data.aws_iam_policy_document.bastion_assume_role.json
  tags               = local.tags
}

resource "aws_iam_role_policy" "bastion_eip" {
  name   = "${local.name}_bastion_eip"
  role   = aws_iam_role.bastion.id
  policy = data.aws_iam_policy_document.bastion_eip.json
}

resource "aws_iam_instance_profile" "bastion" {
  name = "${local.name}_bastion"
  role = aws_iam_role.bastion.name
}

module "eh_bastion_asg" {
  source  = "terraform-aws-modules/autoscaling/aws"
  version = "~> 3.0"

  name = "${local.name}_bastion"

  # Launch configuration
  lc_name = "${local.name}_bastion_lc"

  image_id                    = data.aws_ami.amazon_linux_2.id
  instance_type               = "t3.micro"
  associate_public_ip_address = true
  iam_instance_profile        = aws_iam_instance_profile.bastion.name

  security_groups = [aws_security_group.allow_ssh_from_internet.id]

  root_block_device = [
    {
      volume_size = "8"
      volume_type = "gp2"
    },
  ]

  user_data = <<-EOF
    #!/bin/bash
    INSTANCE_ID="$(curl -s http://169.254.169.254/latest/meta-data/instance-id)"
    aws ec2 associate-address --region ${var.aws_region} --instance-id "$INSTANCE_ID" --allocation-id ${aws_eip.bastion.id} --allow-reassociation
  EOF

  # Auto scaling group
  asg_name                     = "${local.name}_bastion_asg"
  vpc_zone_identifier          = local.public_subnet_ids
  health_check_type            = "EC2"
  min_size                     = 0
  max_size                     = 1
  desired_capacity             = 1
  wait_for_capacity_timeout    = 0
  key_name                     = aws_key_pair.eh_key_pair.key_name
  spot_price                   = "0.013"
  recreate_asg_when_lc_changes = true

  tags_as_map = local.tags
}
