#!/bin/bash
set -euo pipefail

# ------------------------------------------------------------------
# VMSS startup script (place in Terraform `custom_data`, NOT user_data)
# Installs Apache + PHP and serves a simple app on port 80.
# ------------------------------------------------------------------

# 1. Install packages
apt-get update -y
apt-get install -y apache2 php php-curl libapache2-mod-php php-mysql jq curl

# 2. Web root permissions (use the actual admin user: adminuser)
mkdir -p /var/www/html
chown -R adminuser:adminuser /var/www
chmod 2775 /var/www
find /var/www -type d -exec chmod 2775 {} \;
find /var/www -type f -exec chmod 0664 {} \;

cd /var/www/html

# 3. Make PHP the default index (index.php must outrank index.html)
sed -i 's/DirectoryIndex index.html/DirectoryIndex index.php index.html/' \
  /etc/apache2/mods-enabled/dir.conf

# 4. Download the PHP app FIRST, with error handling.
#    -f  = fail on HTTP errors (don't save a 404 page)
#    -S  = show errors,  -L = follow redirects
APP_URL="https://raw.githubusercontent.com/Azure/vm-scale-sets/master/terraform/terraform-tutorial/app/index.php"
if ! curl -fSL "$APP_URL" -o index.php; then
  echo "App download failed, writing fallback page..."
  cat > index.php <<'EOF'
<?php
echo "<h2>Hello from " . gethostname() . " 🎉</h2>";
echo "<p>Apache + PHP are running on this VMSS instance.</p>";
?>
EOF
fi

# 5. (Optional) Also expose IMDS metadata at /metadata.html for debugging.
#    NOTE: named metadata.html so it does NOT override index.php.
curl -s -H Metadata:true --noproxy "*" \
  "http://169.254.169.254/metadata/instance?api-version=2021-02-01" \
  | jq . > metadata.json || true
{ echo "<pre>"; cat metadata.json; echo "</pre>"; } > metadata.html

# 6. Restart Apache so DirectoryIndex change + new files take effect
systemctl enable apache2
systemctl restart apache2
