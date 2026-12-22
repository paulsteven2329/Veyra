#!/usr/bin/env bash
# Ubuntu pilot. Only act on services owned by this user in this checkout.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
mode=${1:-help}
if (($#)); then shift; fi
dry=0
serial=${ANDROID_SERIAL:-}
failed=0
usage() {
  echo "Usage: bash tool/stop.sh {web|mobile|all} [--dry-run] [-s ANDROID_SERIAL]"
}
case "$mode" in
  web|mobile|all) ;;
  help|-h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac
while (($#)); do
  case "$1" in
    --dry-run) dry=1 ;;
    -s|--serial) [[ -n ${2:-} ]] || { usage >&2; exit 2; }; serial=$2; shift ;;
    --help|-h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
  shift
done

# Read argv as NUL-delimited elements. Never print command lines or env values.
matches_service() {
  local svc=$1 proc=$2 cwd bin script
  local -a args=()
  [[ "$svc" == web && -O "$proc" && -r "$proc/cmdline" ]] || return 1
  mapfile -d '' -t args < "$proc/cmdline" 2>/dev/null || return 1
  bin=${args[0]:-}
  [[ ${bin##*/} == python* ]] || return 1
  cwd=$(readlink "$proc/cwd" 2>/dev/null) || return 1
  script=${args[1]:-}
  [[ "$script" == "$root/tool/web_host.py" || ( "$cwd" == "$root" && "$script" == tool/web_host.py ) ]]

}

stop_service() {
  local svc=$1 proc pid found=0 tick
  for proc in /proc/[0-9]*; do
    matches_service "$svc" "$proc" || continue
    found=1
    pid=${proc##*/}
    if ((dry)); then echo "Would stop $svc (PID $pid)"; continue; fi
    if ! kill -TERM "$pid" 2>/dev/null && [[ -d "$proc" ]]; then
      echo "Could not stop $svc (PID $pid)" >&2; failed=1; continue
    fi
    for ((tick=0;tick<100;tick++)); do
      [[ -d "$proc" ]] && matches_service "$svc" "$proc" || break
      sleep 0.1
    done
    if matches_service "$svc" "$proc"; then
      echo "$svc (PID $pid) still shutting down after 10 seconds. Check again before restarting." >&2
      failed=1
    else
      echo "Stopped $svc (PID $pid)"
    fi
  done
  if (( !found )); then echo "$svc is not running"; fi
}

stop_mobile() {
  local package=org.veyra.messenger devices target
  if ! command -v adb >/dev/null; then
    echo 'Android skipped. ADB is unavailable.'
    if [[ -n "$serial" ]]; then failed=1; fi
    return
  fi
  if ! devices=$(adb devices); then failed=1; return; fi
  devices=$(awk '$2=="device"{print $1}' <<<"$devices")
  if [[ -n "$serial" ]]; then
    if ! grep -Fxq -- "$serial" <<<"$devices"; then
      echo 'Selected Android device is not connected or authorized.' >&2; failed=1; return
    fi
    devices=$serial
  fi
  if [[ -z "$devices" ]]; then echo 'No authorized Android devices connected.'; return; fi
  while IFS= read -r target; do
    if ! adb -s "$target" shell pm path "$package" </dev/null 2>/dev/null | grep '^package:' >/dev/null; then
      echo "Veyra not found on $target. Skipped."; continue
    fi
    if ((dry)); then
      echo "Would close Veyra on $target"
    elif adb -s "$target" shell am force-stop "$package" </dev/null; then
      echo "Closed Veyra on $target"
    else
      failed=1; continue
    fi
  done <<<"$devices"
}

case "$mode" in web|all) stop_service web ;; esac
case "$mode" in mobile|all) stop_mobile ;; esac
exit "$failed"
