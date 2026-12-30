#!/bin/bash
# T1·07 · One made-up inspection image every 10 seconds. One log line per try: UTC time, OK or FAIL, HTTP code, IP used.
ACCOUNT="$1"
HOST="$ACCOUNT.blob.core.windows.net"
LOG=/var/log/line-upload.log
while true; do
  now=$(date -u +%H:%M:%S)
  token=$(curl -s -m 5 -H Metadata:true \
    "http://169.254.169.254/metadata/identity/oauth2/token?api-version=2018-02-01&resource=https://storage.azure.com/" |
    python3 -c 'import sys,json; print(json.load(sys.stdin)["access_token"])' 2>/dev/null)
  out=$(head -c 65536 /dev/urandom | curl -s -o /dev/null -m 8 -w '%{http_code} %{remote_ip}' -X PUT \
    -H "Authorization: Bearer $token" -H "x-ms-version: 2023-11-03" -H "x-ms-blob-type: BlockBlob" \
    --data-binary @- "https://$HOST/inspection/frame-$(date -u +%H%M%S).bin")
  case "$out" in 201*) state=OK ;; *) state=FAIL ;; esac
  echo "$now $state $out" >> "$LOG"
  sleep 10
done
