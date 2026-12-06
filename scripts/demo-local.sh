#!/usr/bin/env bash
# Local demo: boot a gnodev devnet, deploy MineRadar at its real path,
# add two launches, verify one, and print the gnoweb URL.
# Used to rehearse the demo video (see DEMO.md) without testnet funds.
#
# Usage: ./scripts/demo-local.sh
#   Requires: gno toolchain v1.8.0 (gno, gnokey, gnodev), GNOROOT set,
#   and the "mineradar-deployer" key in your gnokey keybase (see README).
#   Leave it running; stop with Ctrl-C when done.
set -euo pipefail

REALM="gno.land/r/g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693/mineradar"
DEPLOYER_ADDR="g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693"
KEY_NAME="mineradar-deployer"

cd "$(dirname "$0")/.."

gnodev local -deploy-key "$KEY_NAME" \
  -add-account "$DEPLOYER_ADDR=100000000000ugnot" \
  --extra-root . > /tmp/mineradar-gnodev.log 2>&1 &
GNODEV_PID=$!
trap 'kill $GNODEV_PID 2>/dev/null || true' EXIT
echo "gnodev started (pid $GNODEV_PID), waiting for the node..."
for _ in $(seq 1 30); do
  curl -s --max-time 2 -o /dev/null http://127.0.0.1:8888/ && break
  sleep 1
done

call() { # call <func> [args...]
  local func="$1"; shift
  local args=()
  for a in "$@"; do args+=(-args "$a"); done
  printf '\n' | gnokey -insecure-password-stdin maketx call \
    -pkgpath "$REALM" -func "$func" "${args[@]}" \
    -gas-fee 100000ugnot -gas-wanted 10000000 \
    -broadcast -chainid dev -remote "127.0.0.1:26657" "$KEY_NAME" 2>&1 | grep -E "TX HASH|Error|error" | head -2
}

echo "-- adding ExampleCoin --"
call AddLaunch "ExampleCoin" "EXC" "SHA256" "2026-12-05" "50 EXC" \
  "https://example.com/miner" "https://example.com/pool" "https://example.com/ann"
echo "-- adding SecondCoin --"
call AddLaunch "SecondCoin" "SCND" "RandomX" "2026-12-06" "12.5 SCND" \
  "https://example.com/miner2" "" "https://example.com/ann2"
echo "-- verifying launch 1 --"
call VerifyLaunch 1
sleep 2
echo "-- state --"
gnokey query vm/qeval -remote "127.0.0.1:26657" -data "$REALM.Count()" | grep data
gnokey query vm/qeval -remote "127.0.0.1:26657" -data "$REALM.VerifiedCount()" | grep data
echo
echo "Open the board at:"
echo "  http://127.0.0.1:8888/r/$DEPLOYER_ADDR/mineradar"
echo "Press Ctrl-C to stop the devnet."
wait $GNODEV_PID
