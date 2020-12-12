module "eh_elb" {
  source  = "terraform-aws-modules/elb/aws"
  version = "~> 2.0"

  name = "elb-${var.owner}-${var.environment}"

  subnets         = local.public_subnet_ids
  security_groups = [aws_security_group.allow_traffic_from_internet.id]
  internal        = false

  listener = [
    {
      instance_port      = "80"
      instance_protocol  = "HTTP"
      lb_port            = "443"
      lb_protocol        = "HTTPS"
      ssl_certificate_id = aws_acm_certificate_validation.eh_certificate_validation.certificate_arn
    },
  ]

  # Static file written by user_data once the instance is fully configured.
  # It is served by Apache directly, so WordPress redirects cannot fail it.
  health_check = {
    target              = "HTTP:80/healthz.html"
    interval            = 30
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 5
  }

  connection_draining         = true
  connection_draining_timeout = 60

  tags = local.tags
}
