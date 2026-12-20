#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CA_CERT="${LAB_DIR}/certs/out/ca.crt"
RAW_DIR="${LAB_DIR}/pentest-results/raw"

if [[ -f "${LAB_DIR}/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "${LAB_DIR}/.env"
  set +a
fi

NGINX_BASELINE_PORT="${NGINX_BASELINE_PORT:-8443}"
APACHE_BASELINE_PORT="${APACHE_BASELINE_PORT:-8444}"
NGINX_HARDENED_PORT="${NGINX_HARDENED_PORT:-9443}"
APACHE_HARDENED_PORT="${APACHE_HARDENED_PORT:-9444}"

MODE="full"
TARGET="all"
IP_OVERRIDE=""
USE_DOCKER="auto"
TESTSSL_IMAGE="${TESTSSL_IMAGE:-drwetter/testssl.sh:3.2}"

usage() {
  cat <<'EOF'
Usage: run-testssl.sh [--fast | --full] [--target <all|nginx-baseline|apache-baseline|nginx-hardened|apache-hardened>] [--ip <addr>] [--docker]

Options:
  --fast     Run quick ~30s scan per target (-p -P -U -h) for live defense demo.
  --full     Run full assessment scan (-p -S -P -E -U -h) [default].
  --target   Scan a single target or all targets [default: all].
  --ip       Optional IP override passed as --ip=<addr> (e.g., 127.0.0.1 in WSL2).
  --docker   Force running scanner via Docker image (default: auto-fallback to drwetter/testssl.sh:3.2).
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --fast)
      MODE="fast"
      shift
      ;;
    --full)
      MODE="full"
      shift
      ;;
    --target)
      if [[ $# -lt 2 ]]; then
        echo "Error: --target requires a value." >&2
        exit 1
      fi
      TARGET="$2"
      shift 2
      ;;
    --ip)
      if [[ $# -lt 2 ]]; then
        echo "Error: --ip requires an address." >&2
        exit 1
      fi
      IP_OVERRIDE="$2"
      shift 2
      ;;
    --docker)
      USE_DOCKER="yes"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: Unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

find_testssl() {
  if [[ -n "${TESTSSL_BIN:-}" ]] && [[ -x "${TESTSSL_BIN}" ]]; then
    echo "${TESTSSL_BIN}"
    return 0
  fi
  if command -v testssl.sh >/dev/null 2>&1; then
    command -v testssl.sh
    return 0
  fi
  if command -v testssl >/dev/null 2>&1; then
    command -v testssl
    return 0
  fi
  if [[ -x "${HOME}/testssl.sh/testssl.sh" ]]; then
    echo "${HOME}/testssl.sh/testssl.sh"
    return 0
  fi
  return 1
}

SCANNER_MODE=""
TESTSSL_CMD=""
if [[ "$USE_DOCKER" == "yes" ]]; then
  if ! command -v docker >/dev/null 2>&1; then
    echo "Error: --docker requested but 'docker' command is not installed." >&2
    exit 1
  fi
  SCANNER_MODE="docker"
elif TESTSSL_CMD="$(find_testssl)"; then
  SCANNER_MODE="local"
elif command -v docker >/dev/null 2>&1; then
  SCANNER_MODE="docker"
  echo "Notice: local testssl.sh not found; falling back to Docker scanner (${TESTSSL_IMAGE})."
else
  echo "Error: neither testssl.sh nor docker was found. Install testssl.sh or Docker to run scans." >&2
  exit 1
fi

if [[ ! -f "$CA_CERT" ]]; then
  echo "Error: CA certificate not found at '${CA_CERT}'. Run '${LAB_DIR}/certs/gen-certs.sh' first." >&2
  exit 1
fi

mkdir -p "$RAW_DIR"

if [[ "$MODE" == "fast" ]]; then
  SCAN_FLAGS=(-p -P -U -h)
else
  SCAN_FLAGS=(-p -S -P -E -U -h)
fi

EXTRA_FLAGS=(--color 0 --wide --nodns min --assume-http --overwrite)

host_path() {
  local p="$1"
  if command -v cygpath >/dev/null 2>&1; then
    cygpath -m "$p"
  else
    printf '%s\n' "$p"
  fi
}

discover_compose_network() {
  local net=""
  net="$(docker network ls --filter "label=com.docker.compose.network=lab_net" --format '{{.Name}}' 2>/dev/null | head -n 1 || true)"
  if [[ -z "$net" ]] && docker network inspect implement_lab_net >/dev/null 2>&1; then
    net="implement_lab_net"
  fi
  printf '%s\n' "$net"
}

resolve_target_ip() {
  local service="$1"
  local net="$2"
  local cid=""
  cid="$(docker ps -q --filter "label=com.docker.compose.service=${service}" --filter "network=${net}" 2>/dev/null | head -n 1 || true)"
  if [[ -z "$cid" ]]; then
    cid="$(docker ps -q --filter "name=${service}" --filter "network=${net}" 2>/dev/null | head -n 1 || true)"
  fi
  if [[ -n "$cid" ]]; then
    docker inspect -f "{{with index .NetworkSettings.Networks \"${net}\"}}{{.IPAddress}}{{end}}" "$cid" 2>/dev/null || true
  fi
}

run_scan() {
  local name="$1"
  local port="$2"
  local prefix="${RAW_DIR}/${name}-${MODE}"
  local url="https://localhost:${port}"

  echo "=== Scanning ${name} (${url}) [${MODE}, ${SCANNER_MODE}] ==="
  rm -f "${prefix}.log" "${prefix}.json" "${prefix}.csv" "${prefix}.html"
  local rc=0
  # Never use invalid --sni or --servername flags; target https://localhost:<port> directly.
  if [[ "$SCANNER_MODE" == "local" ]]; then
    local local_flags=("${EXTRA_FLAGS[@]}" --add-ca "$CA_CERT")
    if [[ -n "$IP_OVERRIDE" ]]; then
      local_flags+=(--ip="$IP_OVERRIDE")
    fi
    "$TESTSSL_CMD" "${SCAN_FLAGS[@]}" "${local_flags[@]}" -oA "$prefix" "$url" || rc=$?
  else
    local ca_dir ca_name lab_net target_ip docker_net docker_target
    ca_dir="$(dirname "$CA_CERT")"
    ca_name="$(basename "$CA_CERT")"
    lab_net="$(discover_compose_network)"
    target_ip=""
    if [[ -n "$lab_net" ]] && [[ "$IP_OVERRIDE" != "127.0.0.1" ]]; then
      target_ip="${IP_OVERRIDE:-$(resolve_target_ip "$name" "$lab_net")}"
    fi
    local docker_flags=("${EXTRA_FLAGS[@]}" --add-ca "/certs/${ca_name}")
    if [[ -n "$lab_net" ]] && [[ -n "$target_ip" ]]; then
      docker_net="$lab_net"
      docker_target="https://localhost:443"
      docker_flags+=(--ip "$target_ip")
    else
      docker_net="host"
      docker_target="$url"
      if [[ -n "$IP_OVERRIDE" ]]; then
        docker_flags+=(--ip="$IP_OVERRIDE")
      fi
    fi
    MSYS_NO_PATHCONV=1 docker run --rm --network "$docker_net" \
      -v "$(host_path "$RAW_DIR"):/evidence" \
      -v "$(host_path "$ca_dir"):/certs:ro" \
      "$TESTSSL_IMAGE" "${SCAN_FLAGS[@]}" "${docker_flags[@]}" \
      -oA "/evidence/${name}-${MODE}" "$docker_target" || rc=$?
  fi
  if [[ ! -s "${prefix}.json" ]]; then
    echo "Error: scan for ${name} (${url}) failed (exit ${rc}); no output written to ${prefix}.json." >&2
    exit 1
  fi
  echo "Saved outputs with prefix: ${prefix}.{log,json,csv,html} (testssl exit ${rc})"
}

case "$TARGET" in
  all)
    run_scan "nginx-baseline" "$NGINX_BASELINE_PORT"
    run_scan "apache-baseline" "$APACHE_BASELINE_PORT"
    run_scan "nginx-hardened" "$NGINX_HARDENED_PORT"
    run_scan "apache-hardened" "$APACHE_HARDENED_PORT"
    ;;
  nginx-baseline)
    run_scan "nginx-baseline" "$NGINX_BASELINE_PORT"
    ;;
  apache-baseline)
    run_scan "apache-baseline" "$APACHE_BASELINE_PORT"
    ;;
  nginx-hardened)
    run_scan "nginx-hardened" "$NGINX_HARDENED_PORT"
    ;;
  apache-hardened)
    run_scan "apache-hardened" "$APACHE_HARDENED_PORT"
    ;;
  *)
    echo "Error: Invalid target '${TARGET}'." >&2
    usage >&2
    exit 1
    ;;
esac
