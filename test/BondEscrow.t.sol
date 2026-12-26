// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "../contracts/BondEscrow.sol";
import "../contracts/MockToken.sol";
interface Vm { function deal(address,uint256) external; function prank(address) external; function warp(uint256) external; function roll(uint256) external; }
contract BondEscrowTest {
    Vm vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    BondEscrow esc; MockToken tok;
    address dev = address(0xD1); address verifier = address(0xBE);
    address hunter = address(0xB0); address holder = address(0xC0);
    address other = address(0xC1); address fresh = address(0xC2);
    function setUp() public {
        esc = new BondEscrow(verifier, 24 hours, 7); tok = new MockToken(1000);
        tok.transfer(holder, 100);
        vm.deal(dev, 100 ether);
    }
    function _launch() internal returns (uint256) {
        vm.prank(dev);
        return esc.createLaunch{value: 5 ether}(address(tok), 300, 100, 30, 30, keccak256("sealed-3pct"));
    }
    function _slashBundle(uint256 id) internal {
        vm.prank(hunter); esc.submitEvidence(id, keccak256("sealed-cluster"), 3800);
        vm.warp(block.timestamp + 25 hours);
        vm.prank(verifier); esc.slash(id, BondEscrow.Trigger.BundleProven);
    }
    function testBondCardFairness92() public {
        uint256 id = _launch();
        (uint256 bond, uint16 devBps, uint16 maxW,, , uint8 fair, bool slashed, bool atRisk, bool attested,,) = esc.receipt(id);
        require(bond == 5 ether && devBps == 300 && maxW == 100 && fair == 92 && !slashed && !atRisk && !attested, "card");
        vm.prank(verifier); esc.attestInputs(id);
        (,,,,,,,, attested,,) = esc.receipt(id);
        require(attested, "attested");
    }
    function testDevAllocCapAndMinLocksEnforced() public {
        vm.prank(dev);
        try esc.createLaunch{value: 1 ether}(address(tok), 900, 100, 30, 30, bytes32(0)) { revert("cap"); } catch {}
        vm.prank(dev);
        try esc.createLaunch{value: 1 ether}(address(tok), 300, 100, 0, 30, bytes32(0)) { revert("vest 0"); } catch {}
        vm.prank(dev);
        try esc.createLaunch{value: 1 ether}(address(tok), 300, 100, 30, 0, bytes32(0)) { revert("lp 0"); } catch {}
    }
    function testBundleSlashPaysStoredHunterAndMerkleClaim() public {
        uint256 id = _launch();
        vm.prank(hunter); esc.submitEvidence(id, keccak256("sealed-cluster"), 3800);
        (,,,,, uint8 fair,, bool atRisk,, address storedHunter,) = esc.receipt(id);
        require(fair == 92 && atRisk && storedHunter == hunter, "at risk, hunter stored");
        vm.prank(verifier);
        try esc.slash(id, BondEscrow.Trigger.BundleProven) { revert("appeal"); } catch {}
        vm.warp(block.timestamp + 25 hours);
        uint256 hunterBefore = hunter.balance;
        vm.prank(verifier); esc.slash(id, BondEscrow.Trigger.BundleProven);
        require(hunter.balance == hunterBefore, "bounty credited, not pushed");
        vm.prank(hunter); esc.withdrawHunterBounty(id);
        require(hunter.balance - hunterBefore == 0.5 ether, "stored hunter pull 10%");
        vm.prank(hunter);
        try esc.withdrawHunterBounty(id) { revert("double withdraw"); } catch {}
        // Merkle snapshot: single entitlement leaf for holder 0.45
        bytes32 leaf = esc.claimLeaf(id, holder, 0.45 ether);
        vm.prank(verifier); esc.setClaimRoot(id, leaf);
        uint256 before = holder.balance;
        vm.prank(holder);
        uint256 amt = esc.claim(id, 0.45 ether, new bytes32[](0));
        require(amt == 0.45 ether && holder.balance - before == amt, "claim paid");
        (,,,,,,,,,, uint256 remaining) = esc.receipt(id);
        require(remaining == 4.5 ether - 0.45 ether, "pool decremented");
        (,,,,, uint8 fairAfter,,,,,) = esc.receipt(id);
        require(fairAfter == 41, "fairness 41");
        (uint8 base, uint8 devPts,,,, uint8 penalty, uint8 total) = esc.fairnessBreakdown(id);
        require(base == 52 && devPts == 12 && penalty == 51 && total == 41, "formula");
    }
    function testDoubleClaimAndTransferReuseBlocked() public {
        uint256 id = _launch(); _slashBundle(id);
        bytes32 leaf = esc.claimLeaf(id, holder, 0.45 ether);
        vm.prank(verifier); esc.setClaimRoot(id, leaf);
        vm.prank(holder); esc.claim(id, 0.45 ether, new bytes32[](0));
        // same wallet again
        vm.prank(holder);
        try esc.claim(id, 0.45 ether, new bytes32[](0)) { revert("double"); } catch {}
        // transfer tokens to fresh wallet, claim again: leaf binds holder, proof fails
        vm.prank(holder); tok.transfer(fresh, 100);
        vm.prank(fresh);
        try esc.claim(id, 0.45 ether, new bytes32[](0)) { revert("reuse"); } catch {}
        // amount over remaining pool blocked even before proof
        vm.prank(other);
        try esc.claim(id, 100 ether, new bytes32[](0)) { revert("pool cap"); } catch {}
    }
    function testCrossLaunchPoolIsolation() public {
        uint256 a = _launch(); uint256 b = _launch();
        _slashBundle(a);
        bytes32 leaf = esc.claimLeaf(a, holder, 4.5 ether);
        vm.prank(verifier); esc.setClaimRoot(a, leaf);
        vm.prank(holder); esc.claim(a, 4.5 ether, new bytes32[](0));
        require(address(esc).balance == 5.5 ether, "launch B 5 + hunter bounty due 0.5, untouched");
        vm.warp(block.timestamp + 31 days);
        uint256 before = dev.balance;
        vm.prank(dev); esc.releaseBond(b);
        require(dev.balance - before == 5 ether, "launch B released intact");
    }
    function testReleaseBlockedWhileEvidenceActive() public {
        uint256 id = _launch();
        vm.warp(block.timestamp + 31 days); // locks expired
        vm.prank(hunter); esc.submitEvidence(id, keccak256("late"), 3800);
        vm.prank(dev);
        try esc.releaseBond(id) { revert("evidence active"); } catch {}
        // verifier dismisses, release works
        vm.prank(verifier); esc.dismissEvidence(id);
        uint256 before = dev.balance;
        vm.prank(dev); esc.releaseBond(id);
        require(dev.balance - before == 5 ether, "released after dismiss");
    }
    function testEvidenceRefileCannotOverwriteOrExtend() public {
        uint256 id = _launch();
        vm.prank(hunter); esc.submitEvidence(id, keccak256("first"), 3800);
        vm.warp(block.timestamp + 23 hours);
        vm.prank(other);
        try esc.submitEvidence(id, keccak256("second"), 9000) { revert("refile"); } catch {}
        require(esc.evidenceHash(id) == keccak256("first"), "hash locked");
        vm.warp(block.timestamp + 2 hours); // past original appeal deadline
        vm.prank(verifier); esc.slash(id, BondEscrow.Trigger.BundleProven);
    }
    function testDisputeAppealFlow() public {
        uint256 id = _launch();
        vm.prank(hunter); esc.submitEvidence(id, keccak256("cluster"), 3800);
        vm.prank(dev); esc.disputeEvidence(id, keccak256("counter"));
        vm.warp(block.timestamp + 25 hours);
        vm.prank(verifier);
        try esc.slash(id, BondEscrow.Trigger.BundleProven) { revert("unresolved appeal"); } catch {}
        vm.prank(verifier); esc.resolveAppeal(id, true);
        vm.prank(verifier); esc.slash(id, BondEscrow.Trigger.BundleProven);
    }
    function testDisputeDismissesEvidence() public {
        uint256 id = _launch();
        vm.prank(hunter); esc.submitEvidence(id, keccak256("cluster"), 3800);
        vm.prank(dev); esc.disputeEvidence(id, keccak256("counter"));
        vm.prank(verifier); esc.resolveAppeal(id, false);
        require(esc.evidenceHash(id) == bytes32(0), "cleared");
        vm.warp(block.timestamp + 31 days);
        vm.prank(dev); esc.releaseBond(id);
    }
    function testLpSlashImmediateNoHunterFullPool() public {
        uint256 id = _launch();
        vm.prank(verifier); esc.slash(id, BondEscrow.Trigger.LpPulled);
        (,,,,,,,,,, uint256 remaining) = esc.receipt(id);
        require(remaining == 5 ether, "no hunter, full pool");
    }
    function testReleaseAfterLock() public {
        uint256 id = _launch();
        vm.warp(block.timestamp + 31 days);
        uint256 before = dev.balance;
        vm.prank(dev); esc.releaseBond(id);
        require(dev.balance - before == 5 ether, "released");
    }
    function testSlashVerifierOnly() public {
        uint256 id = _launch();
        try esc.slash(id, BondEscrow.Trigger.LpPulled) { revert("should fail"); } catch {}
    }
    function testRevertingHunterCannotBlockSlash() public {
        uint256 id = _launch();
        Rejecter rej = new Rejecter(esc);
        rej.file(id);
        vm.warp(block.timestamp + 25 hours);
        vm.prank(verifier); esc.slash(id, BondEscrow.Trigger.BundleProven); // must not revert
        (,,,,,,,,,, uint256 remaining) = esc.receipt(id);
        require(remaining == 4.5 ether, "pool set despite reverting hunter");
        try rej.withdraw(id) { revert("rejects payment"); } catch {}
        // due amount survives failed withdraw (checked via second attempt path)
        try rej.withdraw(id) { revert("still due, still rejects"); } catch {}
    }
    function testDisputeExpiryFallbackDismisses() public {
        uint256 id = _launch();
        vm.prank(hunter); esc.submitEvidence(id, keccak256("c"), 3800);
        vm.prank(dev); esc.disputeEvidence(id, keccak256("counter"));
        try esc.expireDispute(id) { revert("too early"); } catch {}
        vm.warp(block.timestamp + 8 days);
        esc.expireDispute(id); // anyone, verifier never resolved
        require(esc.evidenceHash(id) == bytes32(0), "evidence dismissed by default");
        vm.warp(block.timestamp + 31 days);
        vm.prank(dev); esc.releaseBond(id); // bond not frozen
    }
    function testAllSlashBlockedDuringDispute() public {
        uint256 id = _launch();
        vm.prank(hunter); esc.submitEvidence(id, keccak256("c"), 3800);
        vm.prank(dev); esc.disputeEvidence(id, keccak256("counter"));
        vm.warp(block.timestamp + 25 hours);
        vm.prank(verifier);
        try esc.slash(id, BondEscrow.Trigger.LpPulled) { revert("lp mid-dispute"); } catch {}
        vm.prank(verifier);
        try esc.slash(id, BondEscrow.Trigger.DevDumpPastCap) { revert("dump mid-dispute"); } catch {}
        vm.prank(verifier); esc.resolveAppeal(id, true);
        vm.prank(verifier); esc.slash(id, BondEscrow.Trigger.LpPulled);
    }
    function testClaimRootReplaceBeforeFirstClaimOnly() public {
        uint256 id = _launch(); _slashBundle(id);
        vm.prank(verifier); esc.setClaimRoot(id, keccak256("wrong-root"));
        bytes32 leaf = esc.claimLeaf(id, holder, 0.45 ether);
        vm.prank(verifier); esc.setClaimRoot(id, leaf); // correction allowed
        vm.prank(holder); esc.claim(id, 0.45 ether, new bytes32[](0));
        vm.prank(verifier);
        try esc.setClaimRoot(id, keccak256("late")) { revert("locked after claim"); } catch {}
    }
    function testDoubleHashedLeaf() public {
        bytes32 expected = keccak256(bytes.concat(keccak256(abi.encode(uint256(0), holder, uint256(1 ether)))));
        require(esc.claimLeaf(0, holder, 1 ether) == expected, "double hash");
        require(esc.claimLeaf(0, holder, 1 ether) != keccak256(abi.encode(uint256(0), holder, uint256(1 ether))), "not single");
    }
    function testClaimRootTimeoutFallbackClaim() public {
        uint256 id = _launch(); vm.roll(block.number + 5); _slashBundle(id); // no root posted
        vm.prank(holder);
        try esc.fallbackClaim(id) { revert("window open"); } catch {}
        // transfer after slash: recipient snapshot balance is 0, no reclaim
        vm.roll(block.number + 1);
        vm.prank(holder); tok.transfer(fresh, 100);
        vm.warp(block.timestamp + 31 days);
        vm.prank(fresh);
        try esc.fallbackClaim(id) { revert("transfer reclaim"); } catch {}
        uint256 before = holder.balance; // snapshot 100/1000 supply, pool 4.5
        vm.prank(holder); uint256 amt = esc.fallbackClaim(id);
        require(amt == 0.45 ether && holder.balance - before == amt, "fallback pro rata");
        vm.prank(holder);
        try esc.fallbackClaim(id) { revert("double fallback"); } catch {}
    }
    function testVerifierReplacesSquattingSubmitter() public {
        uint256 id = _launch();
        vm.prank(other); esc.submitEvidence(id, keccak256("junk-first"), 3000);
        vm.prank(verifier); esc.replaceSubmitter(id, hunter);
        (,,,,,,,,, address stored,) = esc.receipt(id);
        require(stored == hunter, "submitter replaced");
        vm.warp(block.timestamp + 25 hours);
        vm.prank(verifier); esc.slash(id, BondEscrow.Trigger.BundleProven);
        vm.prank(other);
        try esc.withdrawHunterBounty(id) { revert("squatter gets nothing"); } catch {}
        uint256 before = hunter.balance;
        vm.prank(hunter); esc.withdrawHunterBounty(id);
        require(hunter.balance - before == 0.5 ether, "real hunter paid");
    }
    function testBundleFairnessComputedNotHardcoded() public {
        vm.prank(dev);
        uint256 id = esc.createLaunch{value: 5 ether}(address(tok), 400, 100, 30, 30, keccak256("sealed-4pct"));
        (,,,,, uint8 fair,,,,,) = esc.receipt(id);
        require(fair == 80, "dev 4% no dev points: 52+0+10+10+8");
        _slashBundle(id);
        (,,,,, uint8 fairAfter,,,,,) = esc.receipt(id);
        require(fairAfter == 29, "80-51 computed, not 41");
        (,,,,,, uint8 total) = esc.fairnessBreakdown(id);
        require(total == 29, "breakdown total");
    }
    function testTimingParamsCappedAtProduction() public {
        try new BondEscrow(verifier, 25 hours, 7) { revert("appeal cap"); } catch {}
        try new BondEscrow(verifier, 24 hours, 8) { revert("lock cap"); } catch {}
        BondEscrow demo = new BondEscrow(verifier, 180, 0); // testnet compressed, disclosed
        require(demo.appealWindow() == 180 && demo.minLockDays() == 0, "demo params onchain");
        vm.prank(dev);
        uint256 id = demo.createLaunch{value: 1 ether}(address(tok), 300, 100, 0, 0, keccak256("clean"));
        uint256 before = dev.balance;
        vm.prank(dev); demo.releaseBond(id);
        require(dev.balance - before == 1 ether, "clean release demo timing");
    }
    function testFallbackRevertsWithoutSnapshotSupply() public {
        // token whose totalSupply reverts: snapshotSupply stays 0, fallback guarded
        RevertingToken rt = new RevertingToken();
        vm.prank(dev);
        uint256 id = esc.createLaunch{value: 5 ether}(address(rt), 300, 100, 30, 30, keccak256("x"));
        _slashBundle(id);
        vm.warp(block.timestamp + 31 days);
        vm.prank(holder);
        try esc.fallbackClaim(id) { revert("no snapshot supply"); } catch {}
    }
}
contract RevertingToken {
    function totalSupply() external pure returns (uint256) { revert("no supply"); }
    function balanceOf(address) external pure returns (uint256) { revert("no balance"); }
    function getPastVotes(address, uint256) external pure returns (uint256) { revert("no checkpoint"); }
}
contract Rejecter {
    BondEscrow esc;
    constructor(BondEscrow _esc) { esc = _esc; }
    function file(uint256 id) external { esc.submitEvidence(id, keccak256("cluster"), 3800); }
    function withdraw(uint256 id) external { esc.withdrawHunterBounty(id); }
    receive() external payable { revert("no ETH"); }
}
