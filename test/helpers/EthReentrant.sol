// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {UdraForgeV1} from "../../src/UdraForgeV1.sol";
import {UdraForgeV2} from "../../src/UdraForgeV2.sol";

/// Attack helper: re-enters buyCurrency on ETH refund to test ReentrancyGuardTransient.
contract EthReentrantV1 {
    UdraForgeV1 public target;

    constructor(address payable _target) {
        target = UdraForgeV1(_target);
    }

    function attack() external payable {
        target.buyCurrency{value: msg.value}(1);
    }

    receive() external payable {
        if (address(target).balance >= 1 gwei) {
            target.buyCurrency{value: 1 gwei}(1);
        }
    }
}

contract EthReentrantV2 {
    UdraForgeV2 public target;

    constructor(address payable _target) {
        target = UdraForgeV2(_target);
    }

    function attack() external payable {
        target.buyCurrency{value: msg.value}(1);
    }

    receive() external payable {
        if (address(target).balance >= 1 gwei) {
            target.buyCurrency{value: 1 gwei}(1);
        }
    }
}
