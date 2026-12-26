// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
/// Test token with ERC20Votes-style balance checkpoints, so fallback
/// claims can read snapshot balances at the slash block.
contract MockToken {
    mapping(address=>uint256) public balanceOf; uint256 public totalSupply;
    struct Checkpoint { uint256 blockNumber; uint256 balance; }
    mapping(address=>Checkpoint[]) internal _checkpoints;
    constructor(uint256 supply){ totalSupply=supply; balanceOf[msg.sender]=supply; _write(msg.sender); }
    function _write(address a) internal {
        Checkpoint[] storage c = _checkpoints[a];
        if (c.length > 0 && c[c.length-1].blockNumber == block.number) c[c.length-1].balance = balanceOf[a];
        else c.push(Checkpoint(block.number, balanceOf[a]));
    }
    function transfer(address to,uint256 a) external returns(bool){
        balanceOf[msg.sender]-=a; balanceOf[to]+=a; _write(msg.sender); _write(to); return true;
    }
    function getPastVotes(address account, uint256 blockNumber) external view returns (uint256) {
        Checkpoint[] storage c = _checkpoints[account];
        uint256 bal = 0;
        for (uint256 i = 0; i < c.length; i++) {
            if (c[i].blockNumber <= blockNumber) bal = c[i].balance; else break;
        }
        return bal;
    }
}
