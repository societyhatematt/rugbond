// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
import "../contracts/BondEscrow.sol";
import "../contracts/MockToken.sol";
interface Vm { function deal(address,uint256) external; function prank(address) external; function warp(uint256) external; }
contract BondEscrowTest {
    Vm vm = Vm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    BondEscrow esc; MockToken tok;
    address dev = address(0xD1); address verifier = address(0xBE); address hunter = address(0xB0); address holder = address(0xC0);
    function setUp() public {
        esc = new BondEscrow(verifier); tok = new MockToken(1000);
        tok.transfer(holder, 100); // holder 10%
        vm.deal(dev, 10 ether);
    }
    function _launch() internal returns (uint256) {
        vm.prank(dev);
        return esc.createLaunch{value: 5 ether}(address(tok), 300, 100, 30, 30, keccak256("sealed-3pct"));
    }
    function testBondCardFairness92() public {
        uint256 id = _launch();
        (uint256 bond, uint16 devBps, uint16 maxW,, , uint8 fair, bool slashed, bool atRisk) = esc.receipt(id);
        require(bond == 5 ether && devBps == 300 && maxW == 100 && fair == 92 && !slashed && !atRisk, "card");
    }
    function testDevAllocCapEnforced() public {
        vm.prank(dev);
        try esc.createLaunch{value: 1 ether}(address(tok), 900, 100, 30, 30, bytes32(0)) { revert("should fail"); } catch {}
    }
    function testBundleEvidenceDropsFairnessAndSlashPays() public {
        uint256 id = _launch();
        esc.submitEvidence(id, keccak256("sealed-cluster"), 3800);
        (,,,,, uint8 fair,, bool atRisk) = esc.receipt(id);
        require(fair == 92 && atRisk, "filed is at risk, not proven");
        // slash blocked during appeal window
        vm.prank(verifier);
        try esc.slash(id, BondEscrow.Trigger.BundleProven, hunter) { revert("appeal"); } catch {}
        vm.warp(block.timestamp + 25 hours);
        uint256 hunterBefore = hunter.balance;
        vm.prank(verifier);
        esc.slash(id, BondEscrow.Trigger.BundleProven, hunter);
        require(hunter.balance - hunterBefore == 0.5 ether, "hunter 10%");
        uint256 holderBefore = holder.balance;
        vm.prank(holder);
        uint256 amt = esc.claim(id);
        require(amt == 0.45 ether, "holder 10% of 4.5");
        require(holder.balance - holderBefore == amt, "paid");
        (,,,,, uint8 fairAfter,,) = esc.receipt(id);
        require(fairAfter == 41, "fairness 41 after verifier confirms");
        (uint8 base, uint8 devPts,,,, uint8 penalty, uint8 total) = esc.fairnessBreakdown(id);
        require(base == 52 && devPts == 12 && penalty == 51 && total == 41, "formula");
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
        try esc.slash(id, BondEscrow.Trigger.LpPulled, hunter) { revert("should fail"); } catch {}
    }
}
