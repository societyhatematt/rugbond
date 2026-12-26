# Testnet deployment record

Deployed on BSC testnet, chain 97. No keys in repo, deployer key held
in secure local env only.

- BondEscrow: [`0x0F7aBa1A7b440c70E343050bC87026B05cf95f87`](https://testnet.bscscan.com/address/0x0F7aBa1A7b440c70E343050bC87026B05cf95f87)
- MockToken: [`0x32F7feDfE5497cd9625F148E765Ba368F03352E6`](https://testnet.bscscan.com/address/0x32F7feDfE5497cd9625F148E765Ba368F03352E6)
- Verifier attester: [`0x59AB82282cc8F6af4CB9dD597a04c33Aa718Dcff`](https://testnet.bscscan.com/address/0x59AB82282cc8F6af4CB9dD597a04c33Aa718Dcff)
- Hunter: `0x82C88fb689c85F27Af7A14e7d50E60501Ae187B9` · Holder: `0xAFC0b92E9747f48F5fD4e444B2e7f38bcbDb508A`
- Demo timing on this instance: appealWindow 180s, minLockDays 0.
  Constructor caps both at production values (24h, 7 days).
  Production deploy must use 86400 and 7.

Source Match verified on Sourcify (creation and runtime match, not exact_match): https://sourcify.dev/server/v2/contract/97/0x0F7aBa1A7b440c70E343050bC87026B05cf95f87
BscScan and BSCTrace source verification need an explorer API key we do not have; no explorer source claim. Explorer links are address and transaction proof only.
RPC reads: verifier() matches the attester above, appealWindow() 180, minLockDays() 0, launchCount() 2.
Disclosure: one team key was deployer, dev, attester, verifier and slasher; hunter and holder separate. Browser app is simulated, separate from this loop.

Full loop is 13 transactions (2 deploys + 11 actions; 12 excludes MockToken deploy) in the README proof table: deploy, create,
attest, evidence, dispute, resolve, slash, hunter withdraw, claim
root, holder claim, clean create, clean release.

Reproduce: fund a testnet wallet, set BSC_TESTNET_RPC, PRIVATE_KEY and
VERIFIER_ADDRESS locally, run `DEPLOY=1 script/deploy-testnet.sh`.
