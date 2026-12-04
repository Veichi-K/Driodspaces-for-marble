#!/usr/bin/env bash
set -euo pipefail
if (( $# < 1 || $# > 2 )) || [[ ! -f $1 ]] || { (( $# == 2 )) && [[ $2 != --ipv6-nat ]]; }; then
  echo "Usage: bash $0 <expanded-kernel-.config> [--ipv6-nat]" >&2
  exit 2
fi
cfg=$1
required=(SYSVIPC POSIX_MQUEUE IPC_NS PID_NS DEVTMPFS NETFILTER_XT_MATCH_ADDRTYPE)
if [[ ${2:-} == --ipv6-nat ]]; then
  required+=(IPV6 IP6_NF_NAT IP6_NF_TARGET_MASQUERADE)
fi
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
printf '%s options present. This is not an ABI, runtime, or flash-safety check.\n' "${#required[@]}"
