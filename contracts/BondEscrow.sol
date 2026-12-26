// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title RugBond BondEscrow
/// @notice Anon dev posts a bond. Dev allocation is committed (hash),
/// capped and vested. Objective rug triggers slash the bond: the stored
/// evidence submitter (hunter) is paid first, remainder to holders via a
/// Merkle snapshot distribution. Fairness receipt is onchain data.
/// @dev Audit-hardened MVP, not deployed with real funds.
/// Privacy, exact: evidence CONTENT stays offchain/sealed; its HASH is
/// public the moment it is filed (anyone can read evidenceHash). Dev and
/// hunter need no identity beyond a wallet. Bond, triggers, payouts public.
/// Fairness inputs (dev %, max wallet, vest, LP lock) are dev-declared at
/// createLaunch and only count as verified once the verifier attests them
/// against the token/Flap via attestInputs(); receipt() exposes the flag.
/// Appeal rules per trigger:
///  - BundleProven: evidence filed -> 24h appeal window. Dev may dispute
///    once with a counter-hash. Verifier resolves the dispute; slash only
///    after the window AND (no dispute OR dispute rejected).
///  - LpPulled / DevDumpPastCap: objective, funds already moving, slash is
///    immediate with no appeal window. Bounty still only to the stored
///    evidence submitter, if one filed.
contract BondEscrow {
    enum Trigger { None, LpPulled, DevDumpPastCap, BundleProven }

    struct Launch {
        address dev;
        address token;
        uint256 bond;
        uint256 holderPool;           // initial holder pool set at slash
        uint256 holderPoolRemaining;  // decremented on every claim, per launch
        uint256 snapshotSupply;       // token supply recorded at slash
        bytes32 claimRoot;            // Merkle root of holder entitlements
        address hunter;               // stored evidence submitter, paid directly
        uint16 clusterBps;
        uint16 devAllocBps;
        uint16 maxWalletBps;
        uint64 vestUntil;
        uint64 lpLockUntil;
        uint64 vestDays;
        uint64 lpLockDays;
        uint8 fairness;
        bool slashed;
        bool released;
        bool atRisk;
        bool inputsAttested;          // verifier checked declared inputs onchain
        bool appealed;
        bool appealResolved;
        bool appealUpheld;            // true = evidence stands, slash may proceed
        uint64 evidenceFiledAt;
        uint64 appealUntil;
        bytes32 devAllocCommit;
        bytes32 appealHash;
        Trigger trigger;
    }

    address public verifier;
    uint16 public constant MAX_DEV_ALLOC_BPS = 500;
    uint16 public constant HUNTER_BOUNTY_BPS = 1000;
    uint16 public constant BUNDLE_THRESHOLD_BPS = 3000;
    uint64 public constant APPEAL_WINDOW = 24 hours;
    uint64 public constant MIN_LOCK_DAYS = 7;

    Launch[] public launches;
    mapping(uint256 => mapping(address => bool)) public claimed;
    mapping(uint256 => bytes32) public evidenceHash; // public on filing

    event BondPosted(uint256 indexed id, address indexed dev, address token, uint256 bond, uint16 devAllocBps, uint64 vestUntil, uint8 fairness);
    event InputsAttested(uint256 indexed id);
    event EvidenceSubmitted(uint256 indexed id, address indexed hunter, bytes32 evidenceHash, uint16 clusterBps, uint64 appealUntil);
    event EvidenceDisputed(uint256 indexed id, bytes32 appealHash);
    event AppealResolved(uint256 indexed id, bool evidenceStands);
    event EvidenceDismissed(uint256 indexed id);
    event Slashed(uint256 indexed id, Trigger trigger, address hunter, uint256 hunterBounty, uint256 holderPool, uint8 fairness);
    event ClaimRootSet(uint256 indexed id, bytes32 root, uint256 holderPool);
    event HolderClaimed(uint256 indexed id, address indexed holder, uint256 amount, uint256 poolRemaining);
    event BondReleased(uint256 indexed id, address indexed dev, uint256 amount);

    constructor(address _verifier) {
        require(_verifier != address(0), "verifier");
        verifier = _verifier;
    }
    modifier onlyVerifier() { require(msg.sender == verifier, "verifier only"); _; }

    function launchCount() external view returns (uint256) { return launches.length; }

    function createLaunch(address token, uint16 devAllocBps, uint16 maxWalletBps,
        uint64 vestDays, uint64 lpLockDays, bytes32 devAllocCommit) external payable returns (uint256 id) {
        require(msg.value > 0, "bond required");
        require(token != address(0), "token");
        require(devAllocBps > 0 && devAllocBps <= MAX_DEV_ALLOC_BPS, "dev alloc over cap");
        require(maxWalletBps > 0 && maxWalletBps <= 500, "max wallet");
        require(vestDays >= MIN_LOCK_DAYS, "vest too short");
        require(lpLockDays >= MIN_LOCK_DAYS, "lp lock too short");
        uint8 fairness = _fairness(devAllocBps, maxWalletBps, vestDays, lpLockDays);
        id = launches.length;
        Launch storage l = launches.push();
        l.dev = msg.sender; l.token = token; l.bond = msg.value;
        l.devAllocBps = devAllocBps; l.maxWalletBps = maxWalletBps;
        l.vestUntil = uint64(block.timestamp) + vestDays * 1 days;
        l.lpLockUntil = uint64(block.timestamp) + lpLockDays * 1 days;
        l.vestDays = vestDays; l.lpLockDays = lpLockDays;
        l.fairness = fairness; l.devAllocCommit = devAllocCommit;
        emit BondPosted(id, msg.sender, token, msg.value, devAllocBps, l.vestUntil, fairness);
    }

    /// Verifier attests declared fairness inputs match token/Flap onchain.
    /// Until then the fairness score is provisional (dev-declared).
    function attestInputs(uint256 id) external onlyVerifier {
        Launch storage l = launches[id];
        require(!l.slashed && !l.released, "closed");
        l.inputsAttested = true;
        emit InputsAttested(id);
    }

    function _fairness(uint16 devBps, uint16 maxWalletBps, uint64 vestDays, uint64 lpDays) internal pure returns (uint8) {
        uint256 s = 52;
        if (devBps <= 300) s += 12;
        if (maxWalletBps <= 100) s += 10;
        if (vestDays >= 30) s += 10;
        if (lpDays >= 30) s += 8;
        if (s > 100) s = 100;
        return uint8(s);
    }

    /// BundleHunter files evidence. First filing locks the record: hash,
    /// submitter, cluster and appeal deadline cannot be overwritten or
    /// extended by refiling. Hash is public immediately; content sealed.
    function submitEvidence(uint256 id, bytes32 _evidenceHash, uint16 clusterBps) external {
        Launch storage l = launches[id];
        require(!l.slashed && !l.released, "closed");
        require(evidenceHash[id] == bytes32(0) && !l.atRisk, "evidence locked");
        require(_evidenceHash != bytes32(0), "hash");
        require(clusterBps >= BUNDLE_THRESHOLD_BPS && clusterBps <= 10000, "cluster below threshold");
        evidenceHash[id] = _evidenceHash;
        l.hunter = msg.sender;
        l.clusterBps = clusterBps;
        l.atRisk = true;
        l.evidenceFiledAt = uint64(block.timestamp);
        l.appealUntil = uint64(block.timestamp) + APPEAL_WINDOW;
        emit EvidenceSubmitted(id, msg.sender, _evidenceHash, clusterBps, l.appealUntil);
    }

    /// Dev disputes filed evidence once, inside the appeal window.
    function disputeEvidence(uint256 id, bytes32 counterHash) external {
        Launch storage l = launches[id];
        require(msg.sender == l.dev, "dev only");
        require(l.atRisk && !l.slashed && !l.released, "no evidence");
        require(!l.appealed, "already appealed");
        require(block.timestamp < l.appealUntil, "appeal window closed");
        require(counterHash != bytes32(0), "hash");
        l.appealed = true;
        l.appealHash = counterHash;
        emit EvidenceDisputed(id, counterHash);
    }

    /// Verifier resolves a dispute. evidenceStands=false dismisses the
    /// evidence entirely (record cleared, bond releasable on schedule).
    function resolveAppeal(uint256 id, bool evidenceStands) external onlyVerifier {
        Launch storage l = launches[id];
        require(l.atRisk && l.appealed && !l.appealResolved, "no open appeal");
        l.appealResolved = true;
        l.appealUpheld = evidenceStands;
        emit AppealResolved(id, evidenceStands);
        if (!evidenceStands) _dismiss(id, l);
    }

    /// Verifier may dismiss unproven/griefing evidence with no dispute.
    function dismissEvidence(uint256 id) external onlyVerifier {
        Launch storage l = launches[id];
        require(l.atRisk && !l.slashed && !l.released, "no evidence");
        _dismiss(id, l);
    }

    function _dismiss(uint256 id, Launch storage l) internal {
        evidenceHash[id] = bytes32(0);
        l.hunter = address(0); l.clusterBps = 0; l.atRisk = false;
        l.evidenceFiledAt = 0; l.appealUntil = 0;
        l.appealed = false; l.appealResolved = false; l.appealUpheld = false;
        l.appealHash = bytes32(0);
        emit EvidenceDismissed(id);
    }

    /// Objective triggers only. Bounty pays the STORED submitter, never an
    /// address supplied at slash time. See appeal rules in contract notice.
    function slash(uint256 id, Trigger trigger) external onlyVerifier {
        Launch storage l = launches[id];
        require(!l.slashed && !l.released, "closed");
        require(trigger != Trigger.None, "trigger");
        if (trigger == Trigger.BundleProven) {
            require(l.atRisk, "no evidence filed");
            require(block.timestamp >= l.appealUntil, "appeal window open");
            require(!l.appealed || (l.appealResolved && l.appealUpheld), "appeal unresolved");
        }
        l.slashed = true; l.trigger = trigger; l.atRisk = false;
        if (trigger == Trigger.BundleProven) l.fairness = 41;
        uint256 bounty = l.hunter == address(0) ? 0 : (l.bond * HUNTER_BOUNTY_BPS) / 10000;
        l.holderPool = l.bond - bounty;
        l.holderPoolRemaining = l.holderPool;
        // Snapshot supply at slash for entitlement computation offchain.
        try IERC20Like(l.token).totalSupply() returns (uint256 s) { l.snapshotSupply = s; } catch {}
        address hunter = l.hunter;
        emit Slashed(id, trigger, hunter, bounty, l.holderPool, l.fairness);
        if (bounty > 0) {
            (bool ok, ) = hunter.call{value: bounty}("");
            require(ok, "bounty pay");
        }
    }

    /// Verifier publishes Merkle root of holder entitlements computed from
    /// balances at slash time: leaf = keccak256(abi.encode(id, holder, amount)).
    /// Snapshot distribution stops claim-transfer-claim draining: entitlement
    /// is bound to the snapshot holder and amount, pool decrements per claim
    /// and can never exceed this launch's holderPool.
    function setClaimRoot(uint256 id, bytes32 root) external onlyVerifier {
        Launch storage l = launches[id];
        require(l.slashed, "not slashed");
        require(l.claimRoot == bytes32(0), "root locked");
        require(root != bytes32(0), "root");
        l.claimRoot = root;
        emit ClaimRootSet(id, root, l.holderPool);
    }

    function claimLeaf(uint256 id, address holder, uint256 amount) public pure returns (bytes32) {
        return keccak256(abi.encode(id, holder, amount));
    }

    function claim(uint256 id, uint256 amount, bytes32[] calldata proof) external returns (uint256) {
        Launch storage l = launches[id];
        require(l.slashed, "not slashed");
        require(l.claimRoot != bytes32(0), "no claim root");
        require(!claimed[id][msg.sender], "claimed");
        require(amount > 0 && amount <= l.holderPoolRemaining, "exceeds pool");
        bytes32 node = claimLeaf(id, msg.sender, amount);
        for (uint256 i = 0; i < proof.length; i++) {
            bytes32 p = proof[i];
            node = node < p ? keccak256(abi.encodePacked(node, p)) : keccak256(abi.encodePacked(p, node));
        }
        require(node == l.claimRoot, "bad proof");
        claimed[id][msg.sender] = true;
        l.holderPoolRemaining -= amount;
        emit HolderClaimed(id, msg.sender, amount, l.holderPoolRemaining);
        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "claim pay");
        return amount;
    }

    function releaseBond(uint256 id) external {
        Launch storage l = launches[id];
        require(msg.sender == l.dev, "dev only");
        require(!l.slashed && !l.released, "closed");
        require(!l.atRisk && evidenceHash[id] == bytes32(0), "evidence active");
        require(block.timestamp >= l.vestUntil && block.timestamp >= l.lpLockUntil, "still locked");
        l.released = true;
        uint256 amount = l.bond;
        emit BondReleased(id, l.dev, amount);
        (bool ok, ) = l.dev.call{value: amount}("");
        require(ok, "release pay");
    }

    function fairnessBreakdown(uint256 id) external view returns (uint8 base, uint8 devPts,
        uint8 maxWalletPts, uint8 vestPts, uint8 lpPts, uint8 bundlePenalty, uint8 total) {
        Launch storage l = launches[id];
        base = 52;
        devPts = l.devAllocBps <= 300 ? 12 : 0;
        maxWalletPts = l.maxWalletBps <= 100 ? 10 : 0;
        vestPts = l.vestDays >= 30 ? 10 : 0;
        lpPts = l.lpLockDays >= 30 ? 8 : 0;
        bundlePenalty = (l.slashed && l.trigger == Trigger.BundleProven) ? 51 : 0;
        total = l.fairness;
    }

    function receipt(uint256 id) external view returns (uint256 bond, uint16 devAllocBps,
        uint16 maxWalletBps, uint64 vestUntil, uint64 lpLockUntil, uint8 fairness,
        bool slashed, bool atRisk, bool inputsAttested, address hunter, uint256 holderPoolRemaining) {
        Launch storage l = launches[id];
        return (l.bond, l.devAllocBps, l.maxWalletBps, l.vestUntil, l.lpLockUntil,
            l.fairness, l.slashed, l.atRisk, l.inputsAttested, l.hunter, l.holderPoolRemaining);
    }
}

interface IERC20Like { function totalSupply() external view returns (uint256); }
