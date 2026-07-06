// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {BaseTest} from "./BaseTest.t.sol";
import {EthReentrantV1} from "./helpers/EthReentrant.sol";

contract UdraForgeV1ReentrancyTest is BaseTest {
    function test_BuyCurrency_ReentrantBlocked() public {
        EthReentrantV1 attacker = new EthReentrantV1(proxy);
        vm.deal(address(attacker), 2 gwei);
        vm.prank(address(attacker));
        vm.expectRevert();
        attacker.attack{value: 2 gwei}();
    }
}
