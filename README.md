# RugBond

![Solidity](https://img.shields.io/badge/Solidity-0.8.24-16130E) ![Foundry](https://img.shields.io/badge/tests-5%2F5%20pass-22c55e) ![BNB Chain](https://img.shields.io/badge/BNB%20Chain-testnet%20ready-F0B90B) ![Flap](https://img.shields.io/badge/Flap-Pool%20Launch-B3261E) ![License](https://img.shields.io/badge/license-MIT-blue)

**Anon devs post bail. Rug and it is slashed.**

Live demo: preview in this repo, `site/index.html` (deploy link added on launch)

Built for the Flap track, Privacy-Powered Token Launches ($5,000), in the BNB Privacy Hackathon. Deadline 16 January 2027, 00:59 WAT.

## Look

![RugBond banner: bail ticket stamp and fairness receipt](assets/rugbond-banner.svg)

![RugBond logo](assets/rugbond-logo.svg)

Nobody trusts an anon launch. RugBond makes trust a number. The dev
posts a bond in escrow, allocation sealed but provably capped and
vested, LP locked, max wallet enforced. One fairness receipt card CT
can screenshot. Objective rug triggers slash the bond to holders, and
BundleHunters who prove a bundle get paid with identity sealed.

The look is bail receipt and court ticket ephemera, not a crypto
terminal. Paper cream, ink, stamp red, bonded green, manila. No
gradients, no glass. The launch is a perforated bail ticket with
dotted rows and a printed fairness total. Slash lands as a huge red
SLASHED stamp and the ticket tears. Logo: a rotated double rule
rubber stamp, RB. Motion prints, flips, slams and tears, and
reduced motion is respected.

This is a testnet prototype. It is not audited and the demo holds no
real funds. Dev and hunter identity stays sealed and allocation stays
sealed until reveal. Bond, triggers and payouts stay public. RugBond
does not claim anonymity.

## The card

```
ANON DEV BONDED · 5 BNB · dev 3% locked 30d · max wallet 1% · LP locked · fairness 92
```

Bundle proven:

```
38% supply, 1 source · fairness 92 to 41 · bond slashed · hunter paid, identity sealed
```

## Try it as a judge

1. Open `site/index.html` or the preview file. No wallet needed.
2. Read the fairness receipt: 5 BNB bond, dev 3 percent locked 30
   days, max wallet 1 percent, LP locked, fairness 92.
3. Click **Submit bundle evidence**. Fairness drops 92 to 41.
   Evidence stays sealed.
4. Click **Verifier confirms, slash bond**. Hunter paid 0.5 BNB with
   identity sealed. Holders claim 4.5 BNB pro rata.
5. Click **Reset** and confirm the receipt returns to bonded, 92.
6. Read `contracts/BondEscrow.sol`. Run `forge test`. Confirm 5 of 5
   pass, including cap enforced and verifier only slash.
7. Read `docs/flap-integration.md` for the Flap Pool Launch path and
   the mainnet factory enablement limit, stated plainly.

Steps 1 to 7 do not sign a transaction or spend BNB.

## How it works

| Step | Mechanism |
| --- | --- |
| Post bond | Dev escrows BNB in `BondEscrow`. Dev allocation is a sealed hash commitment, capped at 5 percent, vested. |
| Fairness receipt | `receipt(id)` returns bond, dev percent, max wallet, locks and fairness score in one call. |
| BundleHunter | Anyone submits sealed evidence hash plus cluster size. At 30 percent or more cluster, fairness drops to 41. |
| Slash | Verifier confirms an objective trigger only: LP pulled, dev dump past cap, bundle proven. Hunter gets 10 percent, holders claim the rest pro rata. |
| Release | No rug and locks expired: dev gets the bond back. Behaving is free. |

Who pays: the launcher. Bond plus fee is marketing, cheaper than KOL
calls, and the bond returns if they behave. Traders adopt because
bundles and rugs are the daily pain, and the receipt settles the
argument in one screenshot.

## Proof

| Claim | Evidence |
| --- | --- |
| Bond card, fairness 92 | `testBondCardFairness92` |
| Dev allocation cap enforced | `testDevAllocCapEnforced` |
| Bundle evidence drops fairness to 41, slash pays hunter 0.5 BNB plus holder pro rata | `testBundleEvidenceDropsFairnessAndSlashPays` |
| Bond releases after lock | `testReleaseAfterLock` |
| Slash is verifier only | `testSlashVerifierOnly` |

Run: `forge test` (5 of 5 pass, Foundry, solc 0.8.24).

## Architecture

```mermaid
flowchart LR
  Flap[Flap Pool Launch Portal] --> Launch[Token launch plus LP lock]
  Dev[Anon dev] -->|posts bond, sealed allocation| Escrow[RugBond BondEscrow]
  Escrow --> Receipt[Fairness receipt card]
  Hunter[BundleHunter] -->|sealed evidence| Verifier[Verifier]
  Verifier -->|objective trigger| Slash[Slash bond]
  Slash -->|10 percent| Hunter
  Slash -->|90 percent pro rata| Holders[Holders]
  Escrow -->|no rug, locks expired| Dev
```

Flap integration notes: `docs/flap-integration.md`. Portal
`0x000042108465206185A077Edc3F3fd2b49060000` on BNB Chain and BNB
Chain testnet. Mainnet Launcher and Vault Factory must be audited and
enabled by Flap before a mainnet RugBond factory can launch there.
Testnet and preview come first and the demo says so.

## Honest limits

- Testnet and preview prototype, not audited, no real funds in the
  demo. The site demo is simulated in the browser.
- Slash triggers are objective only. A verifier attests in the MVP.
  Proof based verification is the roadmap.
- Privacy is exact: dev and hunter identity sealed, allocation sealed
  until reveal. Bond, triggers and payouts are public.
- Sybil defence is imperfect. Max wallet plus bundle evidence is
  defence in depth, not a guarantee.
- Holder claim uses current token balance in the MVP. Production
  needs a snapshot at slash time.
- Flap Pool Launch mainnet access is gated by Flap audit and factory
  enablement. RugBond does not claim mainnet launch access today.

## Layout

- `contracts/BondEscrow.sol` bond escrow, fairness, slash, claims
- `contracts/MockToken.sol` test token
- `test/BondEscrow.t.sol` Foundry tests
- `site/index.html` landing plus live demo simulation
- `site/favicon.svg` shield slash logo
- `assets/rugbond-logo.svg` logo
- `assets/rugbond-banner.svg` README banner
- `docs/flap-integration.md` Flap Pool Launch notes

## Topics

`bnb-chain` `flap` `privacy` `token-launch` `bond` `anti-rug`
`bundle-detection` `fairness-receipt` `solidity` `foundry`

## License

MIT.

## About

RugBond: privacy plus accountability for anon launches on Flap.
Anon devs post bail. Rug and it is slashed.
