# RugBond

![Solidity](https://img.shields.io/badge/Solidity-0.8.24-16130E) ![Foundry](https://img.shields.io/badge/tests-19%2F19%20local%20Foundry-16130E) ![BNB Chain](https://img.shields.io/badge/BNB%20Chain-testnet%20ready-F0B90B) ![Flap](https://img.shields.io/badge/Flap-Pool%20Launch-B3261E) ![License](https://img.shields.io/badge/license-MIT-blue)

**Anon devs post bail. Rug and it is slashed.**

Live: https://userugbond.vercel.app · App: https://userugbond.vercel.app/app

Built for the Flap track, Privacy-Powered Token Launches ($5,000), in the BNB Privacy Hackathon. Deadline 16 January 2027, 00:59 WAT.

## Look

![RugBond banner: bail ticket stamp and fairness receipt](assets/rugbond-banner.svg)

![RugBond logo](assets/rugbond-logo.svg)

Nobody trusts an anon launch. RugBond makes trust a number. The dev
posts a bond in escrow, allocation sealed but provably capped and
vested, LP locked, max wallet enforced. One fairness receipt card CT
can screenshot. Objective rug triggers slash the bond to holders, and
BundleHunters who prove a bundle get a pull-payment bounty to their stored submitter wallet.

The look is bail receipt and court ticket ephemera, not a crypto
terminal. Paper cream, ink, manila. Red is reserved for AT RISK and SLASHED only. BONDED and fairness 92 print in ink. No
gradients, no glass. The launch is a perforated bail ticket with
dotted rows and a printed fairness total. Slash lands as a huge red
SLASHED stamp and the ticket tears. Logo: a rotated double rule
rubber stamp, RB. Note: an earlier ProofSwarm swarm logo was tried and
replaced, it fought the paper ticket UI. Motion prints, flips, slams and tears, and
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
38% supply, 1 source · fairness 92 to 41 · bond slashed · hunter paid to stored submitter wallet
```

## Try it as a judge

1. Open https://userugbond.vercel.app, then **Open app** (https://userugbond.vercel.app/app). No wallet needed.
2. Read the fairness receipt: 5 BNB bond, dev 3 percent locked 30
   days, max wallet 1 percent, LP locked, fairness 92.
3. Click **1. File bundle evidence**. Ticket stamps AT RISK,
   fairness stays 92. Filed is not proven. 24h appeal window opens.
4. Click **2. Verifier confirms**. Fairness drops 92 to 41, itemised
   formula printed on the ticket: 52 + 12 + 10 + 10 + 8 - 51 = 41.
5. Click **3. Slash bond**. Payout stub tears and drops. Hunter bounty
   0.5 BNB is credited for pull withdraw to the stored submitter wallet,
   holders claim 4.5 BNB, evidence hash was public since filing and its
   content is revealed after slash.
6. Click **Reset** and confirm the receipt returns to bonded, 92.
7. Read `contracts/BondEscrow.sol`. Run `forge test`. Confirm 19 of 19
   pass, including cap enforced and verifier only slash.
8. Read `docs/flap-integration.md` for the Flap Pool Launch path and
   the mainnet factory enablement limit, stated plainly.

Steps 1 to 8 do not sign a transaction or spend BNB.

## How it works

| Step | Mechanism |
| --- | --- |
| Post bond | Dev escrows BNB in `BondEscrow`. Demo dev allocation is 3 percent, under the 5 percent cap, sealed hash commitment, vested 30 days. Ticket shows token name, ticker and Flap link. |
| Fairness receipt | `receipt(id)` returns bond, dev percent, max wallet, locks and fairness score in one call. |
| BundleHunter | Anyone files evidence (hash public, content sealed). Ticket stamps AT RISK, fairness stays 92, 24h appeal window. Verifier confirms objective cluster, fairness drops to 41. Evidence hash public on filing, content sealed until slash. |
| Slash | Verifier confirms an objective trigger only: LP pulled, dev dump past cap, bundle proven. Hunter gets 10 percent, holders claim the rest pro rata. |
| Release | No rug and locks expired: dev gets the bond back. Behaving is free. |

Who pays: the launcher. Bond plus fee is marketing, cheaper than KOL
calls, and the bond returns if they behave. Traders adopt because
bundles and rugs are the daily pain, and the receipt settles the
argument in one screenshot.

## Audit hardening

- Holder claims are a Merkle snapshot distribution: verifier publishes a
  claim root from balances at slash time, entitlement binds holder and
  amount, per-launch pool decrements and caps every claim. Claim, transfer,
  claim again fails the proof, and one launch cannot drain another.
- Bond cannot release while evidence is active or in appeal. Minimum vest
  and LP lock are 7 days, zero-day locks revert.
- First evidence filing locks hash, submitter, cluster and appeal deadline.
  Refiling cannot overwrite or extend. Hunter bounty pays the stored
  submitter, never an address supplied at slash time.
- Dev may dispute once in the 24h bundle appeal window; verifier resolves
  before slash. No trigger slashes while a dispute is open, LP-pull and
  dev-dump included. If the verifier never resolves within 7 days of the
  dispute, anyone can expire it: unproven evidence is dismissed by
  default and the bond cannot freeze forever.
- Hunter bounty is pull-payment (`withdrawHunterBounty`), credited at
  slash to the stored submitter. A reverting hunter contract cannot
  block slash. Verifier can replace a squatting first-filer before slash.
- Claim leaves are double-hashed. The claim root can be corrected until
  the first claim; if none is posted within 30 days of slash, holders
  fallback-claim pro rata by balance over the slash-time supply.
- Fairness inputs are dev-declared until verifier attestation against the
  token and Flap; receipt exposes the attested flag.

## Proof, local Foundry only

Not deployed. No testnet transaction exists yet. Deploy prep:
`docs/testnet-deploy.md` and `script/deploy-testnet.sh`, no keys in repo.

| Claim | Evidence |
| --- | --- |
| Bond card, fairness 92 | `testBondCardFairness92` |
| Dev allocation cap and min locks enforced | `testDevAllocCapAndMinLocksEnforced` |
| Filed at risk, appeal blocks slash, verifier confirms, fairness 41, slash pays hunter 0.5 plus holder pro rata, formula checked | `testBundleSlashPaysStoredHunterAndMerkleClaim` |
| Bond releases after lock | `testReleaseAfterLock` |
| Slash is verifier only | `testSlashVerifierOnly` |
| Reverting hunter cannot block slash, pull bounty | `testRevertingHunterCannotBlockSlash` |
| Dispute expiry fallback, bond not frozen | `testDisputeExpiryFallbackDismisses` |
| All triggers blocked mid-dispute | `testAllSlashBlockedDuringDispute` |
| Claim root replace before first claim only | `testClaimRootReplaceBeforeFirstClaimOnly` |
| Double-hashed leaves | `testDoubleHashedLeaf` |
| Claim-root timeout fallback claim | `testClaimRootTimeoutFallbackClaim` |
| Verifier replaces squatting submitter | `testVerifierReplacesSquattingSubmitter` |

Run: `forge test` (19 of 19 pass, Foundry, solc 0.8.24).

## Architecture

```mermaid
flowchart LR
  Flap[Flap Pool Launch Portal] --> Launch[Token launch plus LP lock]
  Dev[Anon dev] -->|posts bond, sealed allocation| Escrow[RugBond BondEscrow]
  Escrow --> Receipt[Fairness receipt card]
  Hunter[BundleHunter] -->|evidence (hash public, content sealed)| Verifier[Verifier]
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
- Slash triggers are objective only. Verifier Set v0 named roles:
  Verifier 1 objective graph, Verifier 2 LP and vesting, Verifier 3
  appeal reviewer. MVP contract takes one attester address set at
  deploy. Roadmap 2 of 3, then proof based verification. Dev appeal
  window is 24h after evidence filing.
- Privacy is exact: no identity beyond a wallet for dev or hunter,
  allocation sealed until reveal, evidence hash public on filing with
  content sealed. Bond, triggers and payouts are public.
- Sybil defence is imperfect. Max wallet plus bundle evidence is
  defence in depth, not a guarantee.
- Holder claim is a Merkle snapshot distribution. Only if the verifier
  never posts a claim root within 30 days of slash does the weaker
  balance-based fallback claim unlock.
- Flap Pool Launch mainnet access is gated by Flap audit and factory
  enablement. RugBond does not claim mainnet launch access today.

## Layout

- `contracts/BondEscrow.sol` bond escrow, fairness, slash, claims
- `contracts/MockToken.sol` test token
- `test/BondEscrow.t.sol` Foundry tests
- `site/index.html` landing: hero, ticket, how, proof, limits, Open app CTA
- `site/app.html` app page (`/app`): create bond, tickets, hunter, claim, demo sequence
- `site/favicon.svg` rubber stamp RB logo
- `assets/rugbond-logo.svg` logo
- `assets/rugbond-banner.svg` README banner
- `docs/flap-integration.md` Flap Pool Launch notes
- `docs/testnet-deploy.md` testnet deploy prep, not deployed
- `script/deploy-testnet.sh` deploy prep script, no keys

## Topics

`bnb-chain` `flap` `privacy` `token-launch` `bond` `anti-rug`
`bundle-detection` `fairness-receipt` `solidity` `foundry`

## License

MIT.

## About

RugBond: privacy plus accountability for anon launches on Flap.
Anon devs post bail. Rug and it is slashed.
