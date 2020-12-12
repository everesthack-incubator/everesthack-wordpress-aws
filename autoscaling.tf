# Target tracking keeps average CPU around the target and scales both ways.
# Workers default to t3 instances, which run in unlimited credit mode, so CPU
# is not capped at the burst baseline when credits run out.
resource "aws_autoscaling_policy" "cpu_target" {
  name                      = "${local.name}_asg_cpu_target"
  autoscaling_group_name    = module.eh_asg.this_autoscaling_group_name
  policy_type               = "TargetTrackingScaling"
  estimated_instance_warmup = 600

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }

    target_value = var.cpu_target_value
  }
}
