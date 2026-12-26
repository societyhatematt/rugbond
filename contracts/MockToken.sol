// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;
contract MockToken {
    mapping(address=>uint256) public balanceOf; uint256 public totalSupply;
    constructor(uint256 supply){ totalSupply=supply; balanceOf[msg.sender]=supply; }
    function transfer(address to,uint256 a) external returns(bool){ balanceOf[msg.sender]-=a; balanceOf[to]+=a; return true; }
}
