resource "aws_route53_record" "www" {
  zone_id         = data.aws_route53_zone.eh_route53_zone.zone_id
  name            = var.domain_name
  type            = "A"
  allow_overwrite = true

  alias {
    name                   = module.eh_elb.this_elb_dns_name
    zone_id                = module.eh_elb.this_elb_zone_id
    evaluate_target_health = true
  }
}
