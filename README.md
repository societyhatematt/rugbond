# RugBond

![Solidity](https://img.shields.io/badge/Solidity-0.8.24-16130E) ![Foundry](https://img.shields.io/badge/tests-22%2F22%20Foundry-16130E) ![BNB Chain](https://img.shields.io/badge/BNB%20Chain-testnet%20deployed-F0B90B) ![Flap](https://img.shields.io/badge/Flap-Pool%20Launch-B3261E) [![forge](https://github.com/societyhatematt/rugbond/actions/workflows/forge.yml/badge.svg)](https://github.com/societyhatematt/rugbond/actions/workflows/forge.yml) ![License](https://img.shields.io/badge/license-MIT-blue)

**Anon devs post bail. Rug and it is slashed.**

Live: https://userugbond.vercel.app · App: https://userugbond.vercel.app/app

Built for the Flap track, Privacy-Powered Token Launches ($5,000), in the BNB Privacy Hackathon. Deadline 16 January 2027, 00:59 WAT.

## Look

![RugBond banner: bail ticket stamp and fairness receipt](assets/rugbond-banner.svg)

![RugBond logo](assets/rugbond-logo.svg)

Nobody trusts an anon launch. RugBond makes trust a number. The dev
posts a bond in escrow, allocation percent printed, terms commitment-sealed, capped and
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

BondEscrow is deployed on BSC testnet (chain 97) at
[`0x0F7aBa1A7b440c70E343050bC87026B05cf95f87`](https://testnet.bscscan.com/address/0x0F7aBa1A7b440c70E343050bC87026B05cf95f87) with a full slash and clean-release
loop linked in Proof below. It is not audited and holds no real funds. Dev and hunter identity stays sealed. Allocation percent is printed;
its salted terms are bound by the commitment hash. Bond, triggers and payouts stay public. RugBond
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
7. Read `contracts/BondEscrow.sol`. Run `forge test`. Confirm 22 of 22
   pass, including cap enforced and verifier only slash.
8. Read `docs/flap-integration.md` for the Flap Pool Launch path and
   the mainnet factory enablement limit, stated plainly.

Steps 1 to 8 do not sign a transaction or spend BNB. The real testnet
loop is linked in Proof below.

## How it works

| Step | Mechanism |
| --- | --- |
| Post bond | Dev escrows BNB in `BondEscrow`. Demo dev allocation is 3 percent printed on the ticket, under the 5 percent cap, salted terms bound by a sealed hash commitment, vested 30 days. Ticket shows token name, ticker and commitment hash. |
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
- Bond cannot release while evidence is active or in appeal. Production
  minimum vest and LP lock are 7 days, zero-day locks revert at that
  setting.
- First evidence filing locks hash, submitter, cluster and appeal deadline.
  Refiling cannot overwrite or extend. Hunter bounty pays the stored
  submitter, never an address supplied at slash time.
- Dev may dispute once in the 24h bundle appeal window; verifier resolves
  before slash. No trigger slashes while a dispute is open, LP-pull and
  dev-dump included. If the verifier never resolves within 72h of the
  dispute, anyone can expire it: unproven evidence is dismissed by
  default and the bond cannot freeze forever.
- Hunter bounty is pull-payment (`withdrawHunterBounty`), credited at
  slash to the stored submitter. A reverting hunter contract cannot
  block slash. Verifier can replace a squatting first-filer before slash.
- Claim leaves are double-hashed. The claim root can be corrected until
  the first claim; if none is posted within 30 days of slash, holders
  fallback-claim pro rata by snapshot balance at the slash block
  (ERC20Votes `getPastVotes` checkpoint) over slash-time supply.
  Transferring after slash cannot create a second entitlement.
  Fallback assumption, exact: most launch tokens are standard ERC20s
  with no `getPastVotes`, so fallback reverts for them, and on real
  ERC20Votes tokens a holder who never delegated reads 0. Standard
  ERC20 and non-delegated holders rely strictly on the verifier
  posting the Merkle claim root; if the verifier never posts it, that
  pool stays stranded in this MVP. Mainnet roadmap: a bonded fallback
  root guarantee, verifier bond at risk if no root is posted by the
  deadline, plus a permissionless bonded root poster with a challenge
  window, before real funds rely on this.
- Bundle fairness is computed (score minus 51, floored at 0), never
  hardcoded to 41. A dev at 4 percent scores 80 and drops to 29.
- Timing parameters are capped in the constructor at production values
  (appeal at most 24h, min lock at most 7 days). The testnet demo
  instance compresses both, 180s appeal and 0 day min lock, readable
  onchain as `appealWindow` and `minLockDays`. Production deploys
  24h and 7.
- Fairness inputs are dev-declared until verifier attestation against the
  token and Flap; receipt exposes the attested flag.

## Proof

### BSC testnet, chain 97

BondEscrow: [`0x0F7aBa1A7b440c70E343050bC87026B05cf95f87`](https://testnet.bscscan.com/address/0x0F7aBa1A7b440c70E343050bC87026B05cf95f87) · MockToken:
[`0x32F7feDfE5497cd9625F148E765Ba368F03352E6`](https://testnet.bscscan.com/address/0x32F7feDfE5497cd9625F148E765Ba368F03352E6) · Verifier attester (Verifier Set v0,
one named address, roadmap 2 of 3):
[`0x59AB82282cc8F6af4CB9dD597a04c33Aa718Dcff`](https://testnet.bscscan.com/address/0x59AB82282cc8F6af4CB9dD597a04c33Aa718Dcff)

Testnet demo timing, disclosed: `appealWindow` 180s and `minLockDays` 0
on this instance so the full loop runs in minutes. The constructor caps
both at production values, 24h appeal and 7 day min lock. The slash
launch itself used 30 day vest and LP lock, dev 3 percent, max wallet
1 percent, fairness 92 to 41. Bonds are small testnet amounts, 0.02 and
0.01 tBNB. Hunter and holder are separate funded testnet wallets.

| Step | Transaction |
| --- | --- |
| Deploy MockToken | [0x237779c001c55ef0...](https://testnet.bscscan.com/tx/0x237779c001c55ef0a096857f2a68a14cea0627e388dd75261f7eba4c15b81c5b) |
| Deploy BondEscrow | [0xc79528c4dc5a9301...](https://testnet.bscscan.com/tx/0xc79528c4dc5a93017bc301afb964d077a9c54f9eecb3e9a73c6ae463364d6343) |
| Create bonded launch 0, 0.02 tBNB | [0x3d3427082a6a20eb...](https://testnet.bscscan.com/tx/0x3d3427082a6a20eb5cc17ae2d79cf90d01c8bfb57e7e48d28697727394266811) |
| Verifier attests inputs | [0x1f53552f78cdeec2...](https://testnet.bscscan.com/tx/0x1f53552f78cdeec204ffcf986b8466b23aa5994e839c6ee24e166f007e04ee05) |
| Hunter files bundle evidence, 38 percent | [0xa7c217ca52472301...](https://testnet.bscscan.com/tx/0xa7c217ca52472301de4263e0f465c1fc62ac1f0eab358f25353e453fe1dea0c7) |
| Dev disputes in appeal window | [0xa6cdd6270121ffc9...](https://testnet.bscscan.com/tx/0xa6cdd6270121ffc9e6fdfd81712c66f83689ea99b6f84d00d20c153eb233c4c8) |
| Verifier resolves, evidence stands | [0x3cf4dc017e5ff93a...](https://testnet.bscscan.com/tx/0x3cf4dc017e5ff93a25ba948f52915911ec57379a22ce3f154612806afbca21f4) |
| Slash, BundleProven, fairness 41 | [0x677e194aef995813...](https://testnet.bscscan.com/tx/0x677e194aef995813091e2b137c1dd9fa63e91be8c4db6f5da2447185f430366f) |
| Hunter withdraws 10 percent bounty | [0xbddd05799ce7c605...](https://testnet.bscscan.com/tx/0xbddd05799ce7c60507c8a564a3bf84f127cc77fdd7197759c87ae3dd5d724089) |
| Verifier sets Merkle claim root | [0x14f24a574215737b...](https://testnet.bscscan.com/tx/0x14f24a574215737b3a41379b968f9c3976ce896f5d4538833964f13f17cc303c) |
| Holder claims 0.018 tBNB pool | [0x39d6f0fc99869006...](https://testnet.bscscan.com/tx/0x39d6f0fc998690065445b45038d7b007eae52c8161f140e8960df83d31a16854) |
| Create clean launch 1, 0.01 tBNB | [0x5400142343880505...](https://testnet.bscscan.com/tx/0x54001423438805052cdac74072b0c710c1ca9e91ef169be1fb5a0058b36f07c9) |
| Clean release to dev | [0x8915fb43e08fefd3...](https://testnet.bscscan.com/tx/0x8915fb43e08fefd3488091ce3fc2f72916e4191c1de31d5a1f8f2e91d2f9398d) |

Count reconciled: **13 transactions total = 2 deploys + 11 loop actions**. A 12-tx count excludes the MockToken deploy. Source is Match verified on [Sourcify](https://sourcify.dev/server/v2/contract/97/0x0F7aBa1A7b440c70E343050bC87026B05cf95f87) (creation and runtime `match`, not `exact_match`: bytecode matches, metadata hash differs). BscScan and BSCTrace source verification both need an explorer API key we do not have, so there is no explorer source claim; BscScan links here are address and transaction proof only. RPC reads checked: `verifier()` returns the attester below, `appealWindow()` 180, `minLockDays()` 0, `launchCount()` 2, `receipt(0)` fairness 41 and slashed.

Disclosure: one team key was deployer, dev, attester, verifier and slasher in this testnet loop. Hunter and holder were separate wallets. This proves the mechanism, not independent verification. Verifier Set v0 is team-operated; roadmap is 2-of-3 separately held keys. The browser app is simulated and separate from this real testnet loop.

Evidence hash, public since filing: `0x39830a3c67a443faef9d961bf47bdb4cfccaeaa69bc92951f14058e695307dc5`

### Foundry, 22 of 22

CI: [![forge](https://github.com/societyhatematt/rugbond/actions/workflows/forge.yml/badge.svg)](https://github.com/societyhatematt/rugbond/actions/workflows/forge.yml)
runs `forge test` plus the app-flow regression test on every push. Run locally: `forge test`
(22 of 22 pass, Foundry, solc 0.8.24).

| Test | Result |
| --- | --- |
| `testBondCardFairness92` | pass |
| `testDevAllocCapAndMinLocksEnforced` | pass |
| `testBundleSlashPaysStoredHunterAndMerkleClaim` | pass |
| `testDoubleClaimAndTransferReuseBlocked` | pass |
| `testCrossLaunchPoolIsolation` | pass |
| `testReleaseBlockedWhileEvidenceActive` | pass |
| `testEvidenceRefileCannotOverwriteOrExtend` | pass |
| `testDisputeAppealFlow` | pass |
| `testDisputeDismissesEvidence` | pass |
| `testLpSlashImmediateNoHunterFullPool` | pass |
| `testReleaseAfterLock` | pass |
| `testSlashVerifierOnly` | pass |
| `testRevertingHunterCannotBlockSlash` | pass |
| `testDisputeExpiryFallbackDismisses` | pass |
| `testAllSlashBlockedDuringDispute` | pass |
| `testClaimRootReplaceBeforeFirstClaimOnly` | pass |
| `testDoubleHashedLeaf` | pass |
| `testClaimRootTimeoutFallbackClaim` | pass |
| `testVerifierReplacesSquattingSubmitter` | pass |
| `testBundleFairnessComputedNotHardcoded` | pass |
| `testTimingParamsCappedAtProduction` | pass |
| `testFallbackRevertsWithoutSnapshotSupply` | pass |

## Architecture

```mermaid
flowchart TD
  Flap["Flap Pool Launch Portal"] --> Launch["Token launch + LP lock"]
  Dev["Anon dev"] -->|"posts bond + commitment"| Escrow["RugBond BondEscrow"]
  Escrow --> Receipt["Fairness receipt card"]
  Hunter["BundleHunter"] -->|"evidence, hash public"| Verifier["Verifier"]
  Verifier -->|"objective trigger"| Slash["Slash bond"]
  Slash -->|"10 percent"| Hunter
  Slash -->|"90 percent pro rata"| Holders["Holders"]
  Escrow -->|"no rug, locks expired"| Dev
```

Flap integration notes: `docs/flap-integration.md`. Portal
`0x000042108465206185A077Edc3F3fd2b49060000` on BNB Chain and BNB
Chain testnet. Mainnet Launcher and Vault Factory must be audited and
enabled by Flap before a mainnet RugBond factory can launch there.
Testnet and preview come first and the demo says so.

## Honest limits

- Testnet prototype, not audited, no real funds. The site demo is
  simulated in the browser; the testnet loop above is real chain 97
  transactions with small tBNB bonds and compressed demo timing.
- Slash triggers are objective only. Verifier Set v0 named roles:
  Verifier 1 objective graph, Verifier 2 LP and vesting, Verifier 3
  appeal reviewer. MVP contract takes one attester address set at
  deploy, on testnet [`0x59AB82282cc8F6af4CB9dD597a04c33Aa718Dcff`](https://testnet.bscscan.com/address/0x59AB82282cc8F6af4CB9dD597a04c33Aa718Dcff).
  Roadmap 2 of 3, then proof based verification. Dev appeal window is
  24h after evidence filing in production, dispute resolution 72h,
  slash pauses while a dispute is open.
- Privacy is exact: no identity beyond a wallet for dev or hunter,
  allocation percent printed with salted terms commitment-sealed, evidence hash public on filing with
  content sealed. Bond, triggers and payouts are public.
- Sybil defence is imperfect. Max wallet plus bundle evidence is
  defence in depth, not a guarantee.
- Holder claim is a Merkle snapshot distribution. Only if the verifier
  never posts a claim root within 30 days of slash does the snapshot
  checkpoint fallback claim unlock, and only for delegated holders of
  ERC20Votes-style checkpoint tokens. Standard ERC20 tokens have no
  `getPastVotes` and non-delegated holders read 0, so they rely
  strictly on the verifier Merkle root, with the pool stranded if it
  is never posted. Bonded fallback root guarantee (verifier bond at
  risk, permissionless bonded root poster, challenge window) is
  mainnet roadmap, not in this MVP.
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
- `docs/testnet-deploy.md` testnet deployment record
- `script/deploy-testnet.sh` deploy script, production timing, no keys

## Topics

`bnb-chain` `flap` `privacy` `token-launch` `bond` `anti-rug`
`bundle-detection` `fairness-receipt` `solidity` `foundry`

## License

MIT.

## About

RugBond: privacy plus accountability for anon launches on Flap.
Anon devs post bail. Rug and it is slashed.
