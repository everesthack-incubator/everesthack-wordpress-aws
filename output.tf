output "template" {
  value       = data.template_file.eh_instance_user_data.rendered
  description = "Rendered template file (used in Workergroup)"
  sensitive   = true
}

output "www" {
  value       = aws_route53_record.www.fqdn
  description = "Route 53 record of the Wordpress deployed"
}

output "bastion_ip" {
  value       = aws_eip.bastion.public_ip
  description = "Elastic IP of the bastion host"
}
