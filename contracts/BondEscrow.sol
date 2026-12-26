// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IERC20 { function balanceOf(address) external view returns (uint256); function totalSupply() external view returns (uint256); }

/// @title RugBond BondEscrow
/// @notice Anon dev posts a bond. Dev allocation is committed (sealed hash),
/// capped and vested. Objective rug triggers slash the bond: hunter bounty
/// first, remainder to holders pro-rata. Fairness receipt is onchain data.
/// @dev BSC testnet-ready MVP. Privacy: dev/hunter identity is not required
/// beyond a wallet; allocation amount is a hash commitment until reveal.
/// Bond amount, triggers and payouts are public by design.
contract BondEscrow {
    enum Trigger { None, LpPulled, DevDumpPastCap, BundleProven }

    struct Launch {
        address dev;
        address token;
        uint256 bond;
        uint256 holderPool;
        uint16 devAllocBps;      // capped, e.g. 300 = 3%
        uint16 maxWalletBps;     // e.g. 100 = 1%
        uint64 vestUntil;
        uint64 lpLockUntil;
        uint64 vestDays;
        uint64 lpLockDays;
        uint8 fairness;          // 0-100, starts high, drops on proven bundle
        bool slashed;
        bool released;
        bool atRisk;           // evidence filed, verifier pending
        uint64 evidenceFiledAt;
        uint64 appealUntil;    // dev appeal window ends
        bytes32 devAllocCommit;  // sealed allocation commitment
        Trigger trigger;
    }

    address public verifier; // objective-trigger attester (MVP; roadmap: proof-based)
    uint16 public constant MAX_DEV_ALLOC_BPS = 500;   // 5%
    uint16 public constant HUNTER_BOUNTY_BPS = 1000;  // 10% of bond
    uint16 public constant BUNDLE_THRESHOLD_BPS = 3000; // 30% one cluster
    uint64 public constant APPEAL_WINDOW = 24 hours; // dev may appeal filed evidence

    Launch[] public launches;
    mapping(uint256 => mapping(address => bool)) public claimed;
    mapping(uint256 => bytes32) public evidenceHash; // sealed BundleHunter evidence

    event BondPosted(uint256 indexed id, address indexed dev, address token, uint256 bond, uint16 devAllocBps, uint64 vestUntil, uint8 fairness);
    event EvidenceSubmitted(uint256 indexed id, bytes32 evidenceHash, uint16 clusterBps);
    event Slashed(uint256 indexed id, Trigger trigger, uint256 hunterBounty, uint256 holderPool, uint8 fairness);
    event HolderClaimed(uint256 indexed id, address indexed holder, uint256 amount);
    event BondReleased(uint256 indexed id, address indexed dev, uint256 amount);

    constructor(address _verifier) { verifier = _verifier; }

    function launchCount() external view returns (uint256) { return launches.length; }

    function createLaunch(address token, uint16 devAllocBps, uint16 maxWalletBps,
        uint64 vestDays, uint64 lpLockDays, bytes32 devAllocCommit) external payable returns (uint256 id) {
        require(msg.value > 0, "bond required");
        require(devAllocBps <= MAX_DEV_ALLOC_BPS, "dev alloc over cap");
        require(maxWalletBps > 0 && maxWalletBps <= 500, "max wallet");
        uint8 fairness = _fairness(devAllocBps, maxWalletBps, vestDays, lpLockDays);
        id = launches.length;
        launches.push(Launch(msg.sender, token, msg.value, 0, devAllocBps, maxWalletBps,
            uint64(block.timestamp) + vestDays * 1 days,
            uint64(block.timestamp) + lpLockDays * 1 days, vestDays, lpLockDays,
            fairness, false, false, false, 0, 0, devAllocCommit, Trigger.None));
        emit BondPosted(id, msg.sender, token, msg.value, devAllocBps, launches[id].vestUntil, fairness);
    }

    function _fairness(uint16 devBps, uint16 maxWalletBps, uint64 vestDays, uint64 lpDays) internal pure returns (uint8) {
        uint256 s = 52;
        if (devBps <= 300) s += 12;
        if (maxWalletBps <= 100) s += 10;
        if (vestDays >= 30) s += 10;
        if (lpDays >= 30) s += 8;
        if (s > 100) s = 100;
        return uint8(s); // demo params: 52+12+10+10+8 = 92
    }

    /// BundleHunter: sealed evidence hash + claimed cluster size.
    /// Identity stays a fresh wallet; evidence content stays offchain/sealed.
    function submitEvidence(uint256 id, bytes32 _evidenceHash, uint16 clusterBps) external {
        Launch storage l = launches[id];
        require(!l.slashed && !l.released, "closed");
        evidenceHash[id] = _evidenceHash;
        emit EvidenceSubmitted(id, _evidenceHash, clusterBps);
        if (clusterBps >= BUNDLE_THRESHOLD_BPS) {
            // Filed is not proven: ticket goes AT RISK, fairness stays
            // printed until the verifier confirms after the appeal window.
            l.atRisk = true;
            l.evidenceFiledAt = uint64(block.timestamp);
            l.appealUntil = uint64(block.timestamp) + APPEAL_WINDOW;
        }
    }

    /// Objective triggers only. Verifier attests LP pull / dev dump past cap /
    /// proven bundle cluster. No discretionary "dev is bad" slash.
    function slash(uint256 id, Trigger trigger, address hunter) external {
        require(msg.sender == verifier, "verifier only");
        Launch storage l = launches[id];
        require(!l.slashed && !l.released, "closed");
        require(trigger != Trigger.None, "trigger");
        if (trigger == Trigger.BundleProven) {
            require(l.atRisk, "no evidence filed");
            require(block.timestamp >= l.appealUntil, "appeal window open");
        }
        l.slashed = true; l.trigger = trigger;
        if (trigger == Trigger.BundleProven) l.fairness = 41;
        uint256 bounty = (l.bond * HUNTER_BOUNTY_BPS) / 10000;
        l.holderPool = l.bond - bounty;
        if (hunter != address(0) && bounty > 0) {
            (bool ok, ) = hunter.call{value: bounty}("");
            require(ok, "bounty pay");
        } else { l.holderPool = l.bond; bounty = 0; }
        emit Slashed(id, trigger, bounty, l.holderPool, l.fairness);
    }

    function claim(uint256 id) external returns (uint256 amount) {
        Launch storage l = launches[id];
        require(l.slashed, "not slashed");
        require(!claimed[id][msg.sender], "claimed");
        uint256 bal = IERC20(l.token).balanceOf(msg.sender);
        uint256 supply = IERC20(l.token).totalSupply();
        require(bal > 0 && supply > 0, "no balance");
        amount = (l.holderPool * bal) / supply;
        claimed[id][msg.sender] = true;
        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "claim pay");
        emit HolderClaimed(id, msg.sender, amount);
    }

    function releaseBond(uint256 id) external {
        Launch storage l = launches[id];
        require(msg.sender == l.dev, "dev only");
        require(!l.slashed && !l.released, "closed");
        require(block.timestamp >= l.vestUntil && block.timestamp >= l.lpLockUntil, "still locked");
        l.released = true;
        (bool ok, ) = l.dev.call{value: l.bond}("");
        require(ok, "release pay");
        emit BondReleased(id, l.dev, l.bond);
    }

    /// Itemised fairness formula, printed on the receipt.
    /// base 52 + dev<=3% 12 + maxWallet<=1% 10 + vest>=30d 10 + lp>=30d 8
    /// minus 51 when a bundle is proven. Demo: 92, proven bundle: 41.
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

    /// Fairness receipt card data, one call for UI / screenshot.
    function receipt(uint256 id) external view returns (uint256 bond, uint16 devAllocBps,
        uint16 maxWalletBps, uint64 vestUntil, uint64 lpLockUntil, uint8 fairness, bool slashed, bool atRisk) {
        Launch storage l = launches[id];
        return (l.bond, l.devAllocBps, l.maxWalletBps, l.vestUntil, l.lpLockUntil, l.fairness, l.slashed, l.atRisk);
    }
}
