#!/usr/bin/env bash
set -euo pipefail
if (( $# != 1 )) || [[ ! -f $1 ]]; then
  echo "Usage: bash $0 <expanded-kernel-.config>" >&2
  exit 2
fi
cfg=$1
required=(SYSVIPC POSIX_MQUEUE IPC_NS PID_NS DEVTMPFS NETFILTER_XT_MATCH_ADDRTYPE)
failed=0
for symbol in "${required[@]}"; do
  if grep -Fxq "CONFIG_${symbol}=y" -- "$cfg"; then
    printf 'OK      CONFIG_%s=y\n' "$symbol"
  else
    printf 'MISSING CONFIG_%s=y\n' "$symbol" >&2
    failed=1
  fi
done
if (( failed )); then exit 1; fi
echo "Six options present. This is not an ABI, runtime, or flash-safety check."
