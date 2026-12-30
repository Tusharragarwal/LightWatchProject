#!/bin/bash
set -euo pipefail

echo "Starting LightWatch VM configuration..."

if [ "$(id -u)" -ne 0 ]; then
    echo "Please run this script with sudo."
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive

# Required packages
apt-get update
apt-get install -y nginx curl wget tar unzip gnupg \
    apt-transport-https software-properties-common

# Nginx: localhost-only access
NGINX_SITE="/etc/nginx/sites-enabled/default"

if [ -f "$NGINX_SITE" ]; then
    cp -n "$NGINX_SITE" /etc/nginx/sites-available/default.lightwatch-backup || true

    sed -i \
        -e 's/listen 80 default_server;/listen 127.0.0.1:80 default_server;/' \
        -e '/listen \[::\]:80 default_server;/d' \
        "$NGINX_SITE"
else
    echo "ERROR: Nginx default site not found."
    exit 1
fi

# Node Exporter
NODE_EXPORTER_VERSION="1.9.1"

if [ ! -x /usr/local/bin/node_exporter ]; then
    cd /tmp
    wget -q "https://github.com/prometheus/node_exporter/releases/download/v${NODE_EXPORTER_VERSION}/node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64.tar.gz"
    tar -xzf "node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64.tar.gz"
    install -m 0755 "node_exporter-${NODE_EXPORTER_VERSION}.linux-amd64/node_exporter" /usr/local/bin/node_exporter
fi

if ! id node_exporter >/dev/null 2>&1; then
    useradd --system --no-create-home --shell /usr/sbin/nologin node_exporter
fi

cat > /etc/systemd/system/node_exporter.service <<'SERVICE'
[Unit]
Description=Prometheus Node Exporter
After=network.target

[Service]
User=node_exporter
Group=node_exporter
ExecStart=/usr/local/bin/node_exporter --web.listen-address=127.0.0.1:9100

[Install]
WantedBy=multi-user.target
SERVICE

# Prometheus
PROMETHEUS_VERSION="2.55.1"

if [ ! -x /usr/local/bin/prometheus ]; then
    cd /tmp
    wget -q "https://github.com/prometheus/prometheus/releases/download/v${PROMETHEUS_VERSION}/prometheus-${PROMETHEUS_VERSION}.linux-amd64.tar.gz"
    tar -xzf "prometheus-${PROMETHEUS_VERSION}.linux-amd64.tar.gz"
    install -m 0755 "prometheus-${PROMETHEUS_VERSION}.linux-amd64/prometheus" /usr/local/bin/prometheus
    install -m 0755 "prometheus-${PROMETHEUS_VERSION}.linux-amd64/promtool" /usr/local/bin/promtool
    mkdir -p /etc/prometheus /var/lib/prometheus
    cp -r "prometheus-${PROMETHEUS_VERSION}.linux-amd64/consoles" /etc/prometheus/
    cp -r "prometheus-${PROMETHEUS_VERSION}.linux-amd64/console_libraries" /etc/prometheus/
fi

if ! id prometheus >/dev/null 2>&1; then
    useradd --system --no-create-home --shell /usr/sbin/nologin prometheus
fi

cat > /etc/prometheus/prometheus.yml <<'PROMETHEUS'
global:
  scrape_interval: 15s

scrape_configs:
  - job_name: prometheus
    static_configs:
      - targets: ['localhost:9090']

  - job_name: node_exporter
    static_configs:
      - targets: ['localhost:9100']

  - job_name: blackbox
    metrics_path: /probe
    params:
      module: [http_2xx]
    static_configs:
      - targets: ['http://localhost/']
    relabel_configs:
      - source_labels: [__address__]
        target_label: __param_target
      - source_labels: [__param_target]
        target_label: instance
      - target_label: __address__
        replacement: localhost:9115
PROMETHEUS

chown -R prometheus:prometheus /etc/prometheus /var/lib/prometheus

cat > /etc/systemd/system/prometheus.service <<'SERVICE'
[Unit]
Description=Prometheus Monitoring
After=network.target

[Service]
User=prometheus
Group=prometheus
ExecStart=/usr/local/bin/prometheus --config.file=/etc/prometheus/prometheus.yml --storage.tsdb.path=/var/lib/prometheus --web.listen-address=127.0.0.1:9090

[Install]
WantedBy=multi-user.target
SERVICE

# Blackbox Exporter
BLACKBOX_VERSION="0.25.0"

if [ ! -x /usr/local/bin/blackbox_exporter ]; then
    cd /tmp
    wget -q "https://github.com/prometheus/blackbox_exporter/releases/download/v${BLACKBOX_VERSION}/blackbox_exporter-${BLACKBOX_VERSION}.linux-amd64.tar.gz"
    tar -xzf "blackbox_exporter-${BLACKBOX_VERSION}.linux-amd64.tar.gz"
    install -m 0755 "blackbox_exporter-${BLACKBOX_VERSION}.linux-amd64/blackbox_exporter" /usr/local/bin/blackbox_exporter
fi

if ! id blackbox_exporter >/dev/null 2>&1; then
    useradd --system --no-create-home --shell /usr/sbin/nologin blackbox_exporter
fi

cat > /etc/blackbox.yml <<'BLACKBOX'
modules:
  http_2xx:
    prober: http
    timeout: 5s
    http:
      valid_status_codes: []
BLACKBOX

cat > /etc/systemd/system/blackbox_exporter.service <<'SERVICE'
[Unit]
Description=Prometheus Blackbox Exporter
After=network.target

[Service]
User=blackbox_exporter
Group=blackbox_exporter
ExecStart=/usr/local/bin/blackbox_exporter --config.file=/etc/blackbox.yml --web.listen-address=127.0.0.1:9115

[Install]
WantedBy=multi-user.target
SERVICE

# Azure CLI
if ! command -v az >/dev/null 2>&1; then
    curl -sL https://aka.ms/InstallAzureCLIDeb | bash
fi

# Grafana OSS: correct GPG key installation
install -d -m 0755 /etc/apt/keyrings

curl -fsSL https://apt.grafana.com/gpg.key \
    | gpg --dearmor --yes -o /etc/apt/keyrings/grafana.gpg

chmod 644 /etc/apt/keyrings/grafana.gpg

echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" \
    > /etc/apt/sources.list.d/grafana.list

apt-get update
apt-get install -y grafana

# Grafana: localhost-only access
GRAFANA_CONFIG="/etc/grafana/grafana.ini"

if ! grep -q '^\[server\]' "$GRAFANA_CONFIG"; then
    echo "ERROR: Grafana server section not found."
    exit 1
fi

sed -i '/^\[server\]/,/^\[/{ /^[;#]*http_addr[[:space:]]*=/d; }' "$GRAFANA_CONFIG"
sed -i '/^\[server\]/a http_addr = 127.0.0.1' "$GRAFANA_CONFIG"

# Reload and start services
nginx -t

systemctl daemon-reload

for service in nginx node_exporter prometheus blackbox_exporter grafana-server; do
    systemctl enable "$service"
    systemctl restart "$service"
done

# Verify services
for service in nginx node_exporter prometheus blackbox_exporter grafana-server; do
    if ! systemctl is-active --quiet "$service"; then
        echo "ERROR: $service is not running"
        systemctl status "$service" --no-pager || true
        exit 1
    fi
    echo "$service is running"
done

echo "--- PRIVATE LISTENING PORTS ---"
ss -tlnp | grep -E '127\.0\.0\.1:(80|3000|9090|9100|9115)'

echo "LightWatch VM configuration completed."
