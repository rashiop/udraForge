// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV2} from "../src/UdraForgeV2.sol";
import {EthReentrantV2} from "./helpers/EthReentrant.sol";

contract UdraForgeV2ReentrancyTest is BaseTest {
    UdraForgeV2 internal forgeV2;

    function setUp() public override {
        super.setUp();
        forgeV2 = _upgradeToV2();
    }

    function test_BuyCurrency_ReentrantBlocked_AfterUpgrade() public {
        EthReentrantV2 attacker = new EthReentrantV2(proxy);
        vm.deal(address(attacker), 2 gwei);
        vm.prank(address(attacker));
        vm.expectRevert();
        attacker.attack{value: 2 gwei}();
    }
}
