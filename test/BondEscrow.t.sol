// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "../contracts/BondEscrow.sol";
import "../contracts/MockToken.sol";
interface Vm { function deal(address,uint256) external; function prank(address) external; function warp(uint256) external; }
contract BondEscrowTest {
    Vm vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    BondEscrow esc; MockToken tok;
    address dev = address(0xD1); address verifier = address(0xBE);
    address hunter = address(0xB0); address holder = address(0xC0);
    address other = address(0xC1); address fresh = address(0xC2);
    function setUp() public {
        esc = new BondEscrow(verifier); tok = new MockToken(1000);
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
        require(hunter.balance - hunterBefore == 0.5 ether, "stored hunter 10%");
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
        require(address(esc).balance == 5 ether, "other launch bond untouched");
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
}
