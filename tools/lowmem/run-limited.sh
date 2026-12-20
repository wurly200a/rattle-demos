#!/bin/bash
# RUN_UNDER wrapper: runs the compiler while holding one of $SLOTS slots.
# A slot other than the first is taken only when MemAvailable is at least $MIN_FREE_KIB.
dir=$(dirname "$(realpath "$0")")/slots
slots=${SLOTS:-4} min=${MIN_FREE_KIB:-6000000}
while :; do
  for ((i = 1; i <= slots; i++)); do
    if ((i > 1)); then
      avail=$(awk '/^MemAvailable/ {print $2}' /proc/meminfo)
      ((avail >= min)) || break
    fi
    exec {fd}>"$dir/slot$i"
    if flock -n "$fd"; then
      "$@" {fd}>&-
      exit $?
    fi
    exec {fd}>&-
  done
  sleep 3
done
