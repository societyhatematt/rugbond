# Testnet deploy prep (not deployed)

Status: local Foundry only, 19 of 19 tests pass. No contract deployed,
no testnet transaction exists yet. Proof table labels say so.

When Matthew approves:
1. Fund a testnet wallet with tBNB (chain 97).
2. Name the verifier attester address (Verifier Set v0 in site).
3. Set BSC_TESTNET_RPC, PRIVATE_KEY, VERIFIER_ADDRESS locally.
   Never commit keys. `.env` is gitignored.
4. Run `script/deploy-testnet.sh` (dry check), then `DEPLOY=1` run.
5. Record contract address + tx here, update README proof table,
   create one real bonded ticket, file evidence, appeal, slash.
