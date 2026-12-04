#!/usr/bin/env bash
set -euo pipefail
if (( $# != 3 )); then
  echo "Usage: bash $0 <kernel-source-root> <baseline-.config> <new-candidate-.config>" >&2
  exit 2
fi
src=$1
baseline=$2
candidate=$3
if [[ ! -f $src/scripts/config || ! -f $baseline || -e $candidate || -L $candidate ]]; then
  echo "Need kernel scripts/config, a baseline config, and a new output path." >&2
  exit 2
fi
if ! (set -o noclobber; cat -- "$baseline" > "$candidate"); then
  echo "Could not safely create new candidate config." >&2
  exit 2
fi
for symbol in SYSVIPC POSIX_MQUEUE IPC_NS PID_NS DEVTMPFS NETFILTER_XT_MATCH_ADDRTYPE; do
  bash "$src/scripts/config" --file "$candidate" --enable "$symbol"
done
bash "$(dirname -- "$0")/check-droidspaces-kconfig.sh" "$candidate"
echo "Candidate config only. Review the upstream kABI patch, then run olddefconfig in a separate build output and recheck."
