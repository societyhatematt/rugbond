# Flap Pool Launch integration notes
- Track: Flap Privacy-Powered Token Launches ($5,000), BNB Privacy Hackathon, deadline Jan 16 2027 00:59 WAT.
- Requirement: integrate Flap Pool Launch mechanics with a privacy layer, working prototype.
- Pool Launch Portal: 0x000042108465206185A077Edc3F3fd2b49060000 on BNB Chain and BNB Chain Testnet (per docs.flap.sh, checked 2026-12-26).
- RugBond is a Launcher/Vault-side mechanism: bond escrow + vesting vault + fairness receipt wrap a Pool Launch. It does not build a new launchpad.
- Mainnet beta: Flap must audit and enable Launcher Factory / Vault Factory on the Portal. Testnet/preview first, mainnet enablement is Flap's decision. Say this plainly to judges.
- Privacy layer: sealed dev allocation commitment, sealed BundleHunter evidence, anon dev/hunter identity. Bond/triggers/payouts public.
