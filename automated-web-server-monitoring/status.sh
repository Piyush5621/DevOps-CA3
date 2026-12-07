#!/usr/bin/env bash
# ==============================================================================
# Infrastructure & Monitoring Status Script (Control & Monitoring Server)
# Reports actual observed status (never fabricates healthy values).
# ==============================================================================
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TF_DIR="${SCRIPT_DIR}/terraform"

echo "=========================================================="
echo " DevOps Infrastructure & Monitoring Status"
echo " Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
echo "=========================================================="

if [ ! -f "${TF_DIR}/terraform.tfstate" ]; then
    echo "Infrastructure : NOT PROVISIONED (no terraform.tfstate)"
    exit 0
fi

cd "$TF_DIR"
INSTANCE_ID=$(terraform output -raw instance_id 2>/dev/null || echo "Unavailable")
TARGET_IP=$(terraform output -raw public_ip 2>/dev/null || echo "")
PRIVATE_IP=$(terraform output -raw private_ip 2>/dev/null || echo "Unavailable")
CTRL_IP=$(curl -s --max-time 5 https://checkip.amazonaws.com || echo "<CONTROL_NODE_IP>")

echo "Instance ID    : ${INSTANCE_ID}"
echo "Target Pub IP  : ${TARGET_IP:-Unavailable}"
echo "Target Priv IP : ${PRIVATE_IP}"
echo "Website URL    : ${TARGET_IP:+http://${TARGET_IP}/}"
echo "Nagios UI URL  : http://${CTRL_IP}:8080/nagios/"
echo "----------------------------------------------------------"

if [ -z "$TARGET_IP" ]; then
    echo "Status         : UNKNOWN (no target public IP)"
    exit 1
fi

# SSH Check
if ssh -i "${SCRIPT_DIR}/id_rsa" -o BatchMode=yes -o ConnectTimeout=5 "ubuntu@${TARGET_IP}" "true" >/dev/null 2>&1; then
    echo "SSH (22)       : HEALTHY"
else
    echo "SSH (22)       : UNREACHABLE"
fi

# HTTP Check
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 5 "http://${TARGET_IP}/" || echo "000")
if [ "$HTTP_CODE" = "200" ]; then
    echo "Nginx HTTP (80): HEALTHY (HTTP 200)"
else
    echo "Nginx HTTP (80): UNHEALTHY (HTTP ${HTTP_CODE})"
fi

# Local Nagios4 & Apache2 on Control Node
for svc in nagios4 apache2; do
    if systemctl is-active --quiet "$svc" 2>/dev/null; then
        echo "${svc} (ctrl) : HEALTHY (active)"
    else
        echo "${svc} (ctrl) : UNHEALTHY (inactive)"
    fi
done

echo "----------------------------------------------------------"
echo "NRPE Remote Checks (${TARGET_IP}:5666):"
NRPE_BIN="/usr/lib/nagios/plugins/check_nrpe"
if [ -x "$NRPE_BIN" ]; then
    "$NRPE_BIN" -H "$TARGET_IP" -t 10 || echo "  NRPE Ping: FAILED"
    for chk in check_cpu_util check_mem_util check_disk_root check_nginx_service check_puppet_freshness check_uptime; do
        OUT=$("$NRPE_BIN" -H "$TARGET_IP" -t 10 -c "$chk" 2>&1 || true)
        echo "  ${chk}: ${OUT}"
    done
else
    echo "  check_nrpe binary not found at ${NRPE_BIN}"
fi

echo "----------------------------------------------------------"
echo "Recent Self-Healing Events:"
if [ -f /var/lib/nagios-healing/history.log ] && [ -s /var/lib/nagios-healing/history.log ]; then
    tail -n 5 /var/lib/nagios-healing/history.log
else
    echo "  None recorded."
fi
echo "=========================================================="
