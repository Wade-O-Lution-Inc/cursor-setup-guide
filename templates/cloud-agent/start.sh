#!/usr/bin/env bash
# Per-boot start: only light local services. No credentials.
# Based on Wade-O-Lution-Inc/integrity-ts .cursor/cloud-agent/start.sh.
set -euo pipefail

PG_MAJOR="16"
PG_CLUSTER="dataapi"

if command -v pg_lsclusters >/dev/null 2>&1 \
  && pg_lsclusters -h | awk '{print $1"/"$2}' | grep -qx "$PG_MAJOR/$PG_CLUSTER"; then
  if ! pg_lsclusters -h | awk -v c="$PG_CLUSTER" '$2==c {print $4}' | grep -qx online; then
    sudo pg_ctlcluster "$PG_MAJOR" "$PG_CLUSTER" start
  fi
  pg_lsclusters -h | awk -v c="$PG_CLUSTER" '$2==c'
fi
