#!/usr/bin/env bash
set -Eeuo pipefail

CPU_WARN_PERCENT="${CPU_WARN_PERCENT:-85}"
MEM_WARN_PERCENT="${MEM_WARN_PERCENT:-85}"
DISK_WARN_PERCENT="${DISK_WARN_PERCENT:-85}"
LOAD_WARN_PER_CORE="${LOAD_WARN_PER_CORE:-1.5}"
LOG_FILE="${LOG_FILE:-./logs/system-health.log}"
JSON_OUTPUT=0

usage() {
  cat <<'USAGE'
Usage: system_health.sh [--json] [--help]
Environment overrides:
  CPU_WARN_PERCENT=85 MEM_WARN_PERCENT=85 DISK_WARN_PERCENT=85
  LOAD_WARN_PER_CORE=1.5 LOG_FILE=./logs/system-health.log
Exit codes: 0 healthy, 1 warning threshold exceeded, 2 execution error.
USAGE
}

for arg in "$@"; do
  case "$arg" in
    --json) JSON_OUTPUT=1 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "Unknown argument: $arg" >&2; usage >&2; exit 2 ;;
  esac
done

for cmd in awk df free getconf ps date sleep head tail tr; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Required command not found: $cmd" >&2
    exit 2
  fi
done

mkdir -p "$(dirname "$LOG_FILE")"
timestamp="$(date --iso-8601=seconds)"
read_cpu() { awk '/^cpu / {for (i=2; i<=NF; i++) total += $i; idle=$5+$6; printf "%.0f %.0f\n", total, idle; exit}' /proc/stat; }
read -r cpu_total_1 cpu_idle_1 < <(read_cpu)
sleep 1
read -r cpu_total_2 cpu_idle_2 < <(read_cpu)
cpu_used="$(awk -v t1="$cpu_total_1" -v i1="$cpu_idle_1" -v t2="$cpu_total_2" -v i2="$cpu_idle_2" 'BEGIN {dt=t2-t1; di=i2-i1; if (dt>0) printf "%.1f", 100*(dt-di)/dt; else print "0.0"}')"
mem_used="$(free | awk '/Mem:/ {printf "%.1f", ($3/$2)*100}')"
disk_used="$(df -P / | awk 'NR==2 {gsub("%","",$5); print $5}')"
load1="$(awk '{print $1}' /proc/loadavg)"
cores="$(getconf _NPROCESSORS_ONLN)"
load_per_core="$(awk -v l="$load1" -v c="$cores" 'BEGIN {printf "%.2f", l/c}')"
top_processes="$(ps -eo comm,%cpu,%mem --sort=-%cpu | head -n 6 | tail -n 5 | tr '\n' ';')"

status="healthy"
warnings=()
awk -v v="$cpu_used" -v t="$CPU_WARN_PERCENT" 'BEGIN{exit !(v>=t)}' && warnings+=("CPU usage ${cpu_used}% >= ${CPU_WARN_PERCENT}%")
awk -v v="$mem_used" -v t="$MEM_WARN_PERCENT" 'BEGIN{exit !(v>=t)}' && warnings+=("Memory usage ${mem_used}% >= ${MEM_WARN_PERCENT}%")
awk -v v="$disk_used" -v t="$DISK_WARN_PERCENT" 'BEGIN{exit !(v>=t)}' && warnings+=("Root disk usage ${disk_used}% >= ${DISK_WARN_PERCENT}%")
awk -v v="$load_per_core" -v t="$LOAD_WARN_PER_CORE" 'BEGIN{exit !(v>=t)}' && warnings+=("Load/core ${load_per_core} >= ${LOAD_WARN_PER_CORE}")
((${#warnings[@]} > 0)) && status="warning"

if (( JSON_OUTPUT )); then
  warning_json="$(printf '%s\n' "${warnings[@]:-}" | awk 'NF{gsub(/"/,"\\\""); printf "%s\"%s\"", sep, $0; sep=","}')"
  printf '{"timestamp":"%s","status":"%s","cpu_percent":%s,"memory_percent":%s,"disk_percent":%s,"load1":%s,"load_per_core":%s,"warnings":[%s]}\n' \
    "$timestamp" "$status" "$cpu_used" "$mem_used" "$disk_used" "$load1" "$load_per_core" "$warning_json" | tee -a "$LOG_FILE"
else
  {
    printf '[%s] status=%s cpu=%s%% memory=%s%% disk=%s%% load1=%s load_per_core=%s\n' \
      "$timestamp" "$status" "$cpu_used" "$mem_used" "$disk_used" "$load1" "$load_per_core"
    printf '  top_processes=%s\n' "$top_processes"
    for warning in "${warnings[@]:-}"; do [[ -n "$warning" ]] && printf '  WARNING: %s\n' "$warning"; done
  } | tee -a "$LOG_FILE"
fi

((${#warnings[@]} > 0)) && exit 1
exit 0
