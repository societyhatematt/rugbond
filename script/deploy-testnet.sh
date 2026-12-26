#!/usr/bin/env bash
# RugBond BSC testnet deploy, production timing 24h appeal / 7d min lock. No keys in repo. Matthew runs this
# with his own wallet env when he approves a testnet deploy.
# Required env (set locally, never commit):
#   BSC_TESTNET_RPC   e.g. https://data-seed-prebsc-1-s1.binance.org:8545
#   PRIVATE_KEY       deployer key from Matthew wallet (testnet only)
#   VERIFIER_ADDRESS  named verifier attester address for MVP
set -euo pipefail
: "${BSC_TESTNET_RPC:?set BSC_TESTNET_RPC}"
: "${PRIVATE_KEY:?set PRIVATE_KEY locally, never commit}"
: "${VERIFIER_ADDRESS:?set VERIFIER_ADDRESS}"
export PATH="$HOME/.foundry/bin:$PATH"
forge test
echo "Dry check only unless DEPLOY=1"
if [ "${DEPLOY:-0}" = "1" ]; then
  forge create contracts/BondEscrow.sol:BondEscrow \
    --rpc-url "$BSC_TESTNET_RPC" \
    --private-key "$PRIVATE_KEY" \
    --constructor-args "$VERIFIER_ADDRESS" 86400 7
else
  echo "Set DEPLOY=1 to broadcast to BSC testnet chain 97."
fi
