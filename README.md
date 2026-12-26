# RugBond

![Solidity](https://img.shields.io/badge/Solidity-0.8.24-14532d) ![Foundry](https://img.shields.io/badge/tests-5%2F5%20pass-22c55e) ![BNB](https://img.shields.io/badge/BNB%20Chain-testnet%20ready-F0B90B) ![License](https://img.shields.io/badge/license-MIT-blue)

**Anon devs post bail. Rug and it's slashed.**

Nobody trusts an anon launch. RugBond makes trust a number. The dev posts a bond in escrow, allocation sealed but provably capped and vested, LP locked, max wallet enforced. One fairness receipt card CT can screenshot. Objective rug triggers slash the bond to holders, and BundleHunters who prove a bundle get paid with identity sealed.

Built for the Flap track (Privacy-Powered Token Launches, $5,000) in the BNB Privacy Hackathon. Deadline Jan 16, 2027, 00:59 WAT.

## The card

```
ANON DEV BONDED · 5 BNB · dev 3% locked 30d · max wallet 1% · LP locked · fairness 92
```

Bundle proven:

```
38% supply, 1 source · fairness 92 → 41 · bond slashed · hunter paid, identity sealed
```

## How it works

| Step | Mechanism |
|---|---|
| Post bond | Dev escrows BNB in `BondEscrow`. Dev allocation is a sealed hash commitment, capped at 5%, vested. |
| Fairness receipt | `receipt(id)` returns bond, dev %, max wallet, locks, fairness score in one call. |
| BundleHunter | Anyone submits sealed evidence hash + cluster size. At 30%+ cluster, fairness drops to 41. |
| Slash | Verifier confirms an objective trigger only: LP pulled, dev dump past cap, bundle proven. Hunter gets 10%, holders claim the rest pro-rata. |
| Release | No rug, locks expired: dev gets the bond back. Behaving is free. |

Who pays: the launcher. Bond plus fee is marketing, cheaper than KOL calls, and the bond returns if they behave.

## Proof

| Claim | Evidence |
|---|---|
| Bond card fairness 92 | `testBondCardFairness92` |
| Dev allocation cap enforced | `testDevAllocCapEnforced` |
| Bundle evidence drops fairness, slash pays hunter 0.5 + holder pro-rata | `testBundleEvidenceDropsFairnessAndSlashPays` |
| Bond releases after lock | `testReleaseAfterLock` |
| Slash is verifier-only | `testSlashVerifierOnly` |

Run: `forge test` (5/5 pass, Foundry, solc 0.8.24).

## Judge steps (2 minutes)

1. Open the demo site / preview. Read the fairness card: 5 BNB, dev 3% locked 30d, max wallet 1%, fairness 92.
2. Click **Submit bundle evidence**. Fairness drops 92 to 41, evidence sealed.
3. Click **Verifier confirms, slash bond**. Hunter paid 0.5 BNB sealed, holders claim 4.5 BNB pro-rata.
4. Read `contracts/BondEscrow.sol`, run `forge test`.

## Architecture

```
Flap Pool Launch (Portal) ── launch ──> token + LP lock
        │
RugBond BondEscrow ── bond escrow, vesting cap, fairness receipt
        │
BundleHunter ── sealed evidence ──> verifier ──> slash ──> hunter 10% / holders 90%
```

Flap integration notes: `docs/flap-integration.md`. Portal `0x000042108465206185A077Edc3F3fd2b49060000` on BNB Chain and testnet. Mainnet Launcher/Vault Factory must be audited and enabled by Flap.

## Honest limits

- Testnet/preview prototype, not audited, no real funds in the demo (simulated).
- Slash triggers are objective only. A verifier attests in the MVP; proof-based verification is the roadmap.
- Privacy is exact: dev and hunter identity sealed, allocation sealed until reveal. Bond, triggers and payouts are public.
- Sybil defence is imperfect. Max-wallet plus bundle evidence is defence in depth, not a guarantee.
- Holder claim uses current token balance in the MVP; production needs a snapshot at slash time.

## Layout

- `contracts/BondEscrow.sol` bond escrow, fairness, slash, claims
- `test/BondEscrow.t.sol` Foundry tests
- `site/index.html` landing + live demo simulation
- `docs/flap-integration.md` Flap Pool Launch notes

## License

MIT. About: RugBond, privacy plus accountability for anon launches on Flap.
