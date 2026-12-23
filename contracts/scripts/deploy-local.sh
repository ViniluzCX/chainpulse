#!/bin/sh
# Deploys PulseToken to the local node and writes its address to a shared file.
# Safe to run again: it does nothing while that contract is still on the chain.
set -eu

file="${CONTRACT_ADDRESS_FILE:-/shared/contract-address}"

if [ -s "$file" ]; then
  address="$(cat "$file")"
  code="$(curl -sf -H 'Content-Type: application/json' "$HARDHAT_NODE_URL" \
    -d "{\"jsonrpc\":\"2.0\",\"method\":\"eth_getCode\",\"params\":[\"$address\",\"latest\"],\"id\":1}")"
  case "$code" in
    *'"result":"0x"'*) ;;
    *'"result":"0x'*)
      echo "PulseToken already deployed to $address"
      exit 0
      ;;
  esac
fi

# The node starts with an empty chain, so any previous journal is stale.
npx hardhat ignition deploy ignition/modules/PulseToken.js --network localhost --reset

node -p 'JSON.parse(require("fs").readFileSync("ignition/deployments/chain-31337/deployed_addresses.json"))["PulseTokenModule#PulseToken"]' > "$file"
echo "PulseToken deployed to $(cat "$file")"
