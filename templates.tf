data "template_file" "eh_instance_user_data" {
  template = file("${path.module}/user_data.tpl")
  vars = {
    config_file     = "/opt/bitnami/apps/wordpress/htdocs/wp-config.php"
    htdocs_dir      = "/opt/bitnami/apps/wordpress/htdocs"
    wp_content_dir  = "/opt/bitnami/apps/wordpress/htdocs/wp-content"
    db_password_b64 = base64encode(var.db_password)
    db_address      = module.eh_db.this_db_instance_address
    db_port         = module.eh_db.this_db_instance_port
    db_user         = module.eh_db.this_db_instance_username
    db_name         = var.db_name
    domain_name     = var.domain_name
    efs_domain      = aws_efs_file_system.eh_efs.dns_name
    # Referencing the mount targets makes the ASG wait for them; Terraform
    # 0.12 has no depends_on for modules.
    efs_mount_target_ids = join(",", aws_efs_mount_target.efs_target.*.id)
  }
}
