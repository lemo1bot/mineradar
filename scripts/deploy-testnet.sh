#!/usr/bin/env bash
# Deploy MineRadar to the Onyx testnet (chain onyx-1).
#
# Prerequisites (all human steps, do these first):
#   1. Fund the deployer key with test GNOT at https://faucet.gno.land/
#      (Onyx Faucet, 100 GNOT per claim, hCaptcha protected).
#      Address to fund: g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693
#   2. The deployer key must exist in your gnokey keybase under the name
#      "mineradar-deployer" (created with: gnokey add mineradar-deployer).
#      The key uses an EMPTY passphrase.
#   3. Gno toolchain v1.8.0 installed (gno, gnokey) and GNOROOT set to the
#      matching gno source checkout.
#
# Usage: ./scripts/deploy-testnet.sh
#   Run from the repo root. Deploys mineradar/ at its declared path:
#   gno.land/r/g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693/mineradar
set -euo pipefail

REALM="gno.land/r/g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693/mineradar"
DEPLOYER_ADDR="g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693"
KEY_NAME="mineradar-deployer"
CHAIN_ID="onyx-1"
REMOTE="https://rpc.onyx.testnets.gno.land:443"

cd "$(dirname "$0")/.."

echo "== MineRadar testnet deploy =="
echo "Realm:   $REALM"
echo "Deployer: $DEPLOYER_ADDR"
echo "Chain:   $CHAIN_ID ($REMOTE)"
echo

echo "-- balance check --"
gnokey query auth/accounts/"$DEPLOYER_ADDR" -remote "$REMOTE" 2>&1 | head -5 || true
echo
read -r -p "Does the deployer hold test GNOT (faucet: https://faucet.gno.land/)? [y/N] " ok
case "$ok" in
  y|Y) ;;
  *) echo "Fund the deployer first, then re-run."; exit 1 ;;
esac

echo
echo "-- deploying realm (addpkg) --"
printf '\n' | gnokey -insecure-password-stdin maketx addpkg \
  -pkgpath "$REALM" \
  -pkgdir ./mineradar \
  -chainid "$CHAIN_ID" -remote "$REMOTE" \
  -gas-fee 100000ugnot -gas-wanted 10000000 \
  "$KEY_NAME"

echo
echo "-- verifying deployment --"
gnokey query vm/qeval -remote "$REMOTE" -data "$REALM.Count()"

echo
echo "Deployed. Browse it at:"
echo "  https://latest.testnets.gno.land/r/$DEPLOYER_ADDR/mineradar"
echo
echo "Next: seed a couple of real launches (see README 'Try it'), then"
echo "record the demo video (see DEMO.md) and submit the BUIDL on DoraHacks."
