#!/usr/bin/env bash
set -eu

binary=$1
source_plist=$2
label=$3
data_dir=$4
plist="$HOME/Library/LaunchAgents/$label.plist"
domain="gui/$(id -u)"
service="$domain/$label"

if [[ ! -x "$binary" ]]; then
  echo "Slack Rex executable unavailable. Skipping its launch agent." >&2
  exit 0
fi

mkdir -p "$(dirname "$plist")" "$data_dir"
# Replace the versioned plist from 'slack-rex service install' once.
gui=false
if launchctl print "$domain" >/dev/null 2>&1; then
  gui=true
fi
if ! cmp -s "$source_plist" "$plist"; then
  if "$gui" && launchctl print "$service" >/dev/null 2>&1; then
    launchctl bootout "$service"
  fi
  install -m 644 "$source_plist" "$plist"
elif "$gui" && job=$(launchctl print "$service" 2>/dev/null); then
  pid=$(awk '$1 == "pid" {print $3; exit}' <<< "$job")
  if [[ "$pid" =~ ^[0-9]+$ ]] && [[ "$(ps -ww -p "$pid" -o comm=)" == "$(realpath "$binary")" ]]; then
    exit 0
  fi
  exec launchctl kickstart -k "$service"
fi

# Without a GUI session, launchd loads the plist at the next login.
if "$gui"; then
  launchctl bootstrap "$domain" "$plist"
fi
