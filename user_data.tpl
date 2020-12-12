#! /bin/bash
# Configures a Bitnami WordPress instance to use the shared RDS database and
# EFS-backed wp-content. Rendered by Terraform.
# EFS mount targets: ${efs_mount_target_ids}
set -o pipefail

CONFIG_FILE="${config_file}"
WP_CONTENT="${wp_content_dir}"
MYSQL_BIN=/opt/bitnami/mysql/bin
DB_HOST="${db_address}"
DB_PORT="${db_port}"
DB_USER="${db_user}"
DB_NAME="${db_name}"
DB_PASSWORD="$(echo '${db_password_b64}' | base64 -d)"
NFS_OPTS="nfsvers=4.1,rsize=1048576,wsize=1048576,hard,timeo=600,retrans=2,noresvport,_netdev"

fail() {
  echo "user_data: $1" >&2
  exit 1
}

# Print a single-quoted define() value from wp-config.php
get_wp_config() {
  WP_KEY="$1" perl -ne '
    print $1 if /define\(\s*\x27\Q$ENV{WP_KEY}\E\x27\s*,\s*\x27(.*?)\x27\s*\)/
  ' "$CONFIG_FILE"
}

# Set a define() in wp-config.php (added after <?php if missing), with the
# value escaped for a PHP single-quoted string
set_wp_config() {
  WP_KEY="$1" WP_VALUE="$2" perl -0777 -pi -e '
    BEGIN { ($v = $ENV{WP_VALUE}) =~ s/([\\\x27])/\\$1/g; $k = $ENV{WP_KEY} }
    s/(define\(\s*\x27\Q$k\E\x27\s*,\s*).*?(\s*\);)/$1\x27$v\x27$2/s
      or s/^<\?php\s*\n/<?php\ndefine(\x27$k\x27, \x27$v\x27);\n/
  ' "$CONFIG_FILE"
}

rds_mysql() {
  MYSQL_PWD="$DB_PASSWORD" $MYSQL_BIN/mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$@"
}

apt-get -y update
apt-get -y install nfs-common rsync

# Credentials of the AMI's local database, read before the config is rewritten
LOCAL_DB_NAME="$(get_wp_config DB_NAME)"
LOCAL_DB_USER="$(get_wp_config DB_USER)"
LOCAL_DB_PASSWORD="$(get_wp_config DB_PASSWORD)"
/opt/bitnami/ctlscript.sh start mysql

#-------------- Mount EFS (mount target DNS can take a few minutes) --------------
mkdir -p /mnt/efs
for i in $(seq 1 30); do
  mount -t nfs4 -o $NFS_OPTS ${efs_domain}:/ /mnt/efs && break
  sleep 10
done
mountpoint -q /mnt/efs || fail "could not mount EFS"

#-------------- First boot: seed RDS and EFS from the AMI --------------
# The lock on EFS makes instances that boot together seed one at a time; the
# first one does the work and the rest find it done.
exec 9>/mnt/efs/.seed.lock
flock 9

TABLES="$(rds_mysql -N -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = '$DB_NAME'")" \
  || fail "could not query RDS"
if [ "$TABLES" = "0" ]; then
  MYSQL_PWD="$LOCAL_DB_PASSWORD" $MYSQL_BIN/mysqldump -u "$LOCAL_DB_USER" \
      --single-transaction --set-gtid-purged=OFF "$LOCAL_DB_NAME" \
    | rds_mysql "$DB_NAME" \
    || fail "could not copy the local database to RDS"
fi

if [ ! -f /mnt/efs/.seeded ]; then
  rsync -a "$WP_CONTENT"/ /mnt/efs/ || fail "could not copy wp-content to EFS"
  touch /mnt/efs/.seeded
fi

flock -u 9
exec 9>&-
umount /mnt/efs

#-------------- Point WordPress at RDS and the public HTTPS URL --------------
cp -p "$CONFIG_FILE" "$CONFIG_FILE.bak"
set_wp_config DB_NAME "$DB_NAME"
set_wp_config DB_USER "$DB_USER"
set_wp_config DB_PASSWORD "$DB_PASSWORD"
set_wp_config DB_HOST "$DB_HOST:$DB_PORT"
set_wp_config WP_HOME 'https://${domain_name}'
set_wp_config WP_SITEURL 'https://${domain_name}'

# TLS ends at the ELB; trust its X-Forwarded-Proto so WordPress knows the
# request was HTTPS and does not redirect or build http:// URLs
perl -0777 -pi -e 's/^<\?php\s*\n/<?php\nif (isset(\$_SERVER[\x27HTTP_X_FORWARDED_PROTO\x27]) && \$_SERVER[\x27HTTP_X_FORWARDED_PROTO\x27] === \x27https\x27) {\n    \$_SERVER[\x27HTTPS\x27] = \x27on\x27;\n}\n/' "$CONFIG_FILE"
cp -p "$CONFIG_FILE" "$CONFIG_FILE.aws"
/opt/bitnami/apps/wordpress/bnconfig --disable_banner 1

#-------------- Stop the local database for good --------------
/opt/bitnami/ctlscript.sh stop mysql
mv /opt/bitnami/mysql/scripts/ctl.sh /opt/bitnami/mysql/scripts/ctl.sh.disabled

#-------------- Shared wp-content on EFS --------------
cp -pr "$WP_CONTENT" "$WP_CONTENT.bak"
echo "${efs_domain}:/ $WP_CONTENT nfs4 $NFS_OPTS 0 0" >> /etc/fstab
mount "$WP_CONTENT" || fail "could not mount wp-content from EFS"

# Only now does the ELB health check pass
echo ok > "${htdocs_dir}/healthz.html"
