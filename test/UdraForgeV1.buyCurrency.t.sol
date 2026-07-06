// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV1} from "../src/UdraForgeV1.sol";

contract UdraForgeV1BuyCurrencyTest is BaseTest {
    function test_BuyCurrency_ExactPayment() public {
        uint256 amount = 100;
        uint256 cost = amount * UCT_RATE;

        vm.deal(alice, cost);
        vm.prank(alice);
        forge.buyCurrency{value: cost}(amount);

        assertEq(forge.balanceOf(alice, UCT_ID), amount);
    }

    function test_BuyCurrency_Revert_ZeroAmount() public {
        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.NoZeroAmount.selector);
        forge.buyCurrency{value: 0}(0);
    }

    function test_BuyCurrency_Revert_NeedExactAmount_Underpayment() public {
        vm.deal(alice, 1);
        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.NeedExactAmount.selector);
        forge.buyCurrency{value: 1}(100);
    }

    function test_BuyCurrency_Revert_NeedExactAmount_Overpayment() public {
        uint256 amount = 10;
        uint256 cost = amount * UCT_RATE;
        uint256 extra = 5 gwei;

        vm.deal(alice, cost + extra);
        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.NeedExactAmount.selector);
        forge.buyCurrency{value: cost + extra}(amount);
    }

    function test_Receive_RoutesToBuyCurrency() public {
        uint256 amount = 5;
        uint256 cost = amount * UCT_RATE;

        vm.deal(alice, cost);
        vm.prank(alice);

        (bool ok,) = proxy.call{value: cost}("");

        assertTrue(ok);
        assertEq(forge.balanceOf(alice, UCT_ID), amount);
    }

    function test_Receive_Revert_NeedExactAmount_Underpayment() public {
        vm.deal(alice, 1 gwei);
        vm.prank(alice);

        (bool ok,) = proxy.call{value: 0.5 gwei}("");
        assertFalse(ok);
    }

    function test_Receive_Revert_NeedExactAmount_Overpayment() public {
        vm.deal(alice, 2 gwei);
        vm.prank(alice);
        (bool ok,) = proxy.call{value: 1.5 gwei}("");
        assertFalse(ok);
    }

    function test_Fallback_Revert_UseBuyCurrency() public {
        // non-empty calldata routes to fallback(), which reverts with UseBuyCurrency
        vm.deal(alice, 1 gwei);
        vm.prank(alice);

        (bool ok,) = proxy.call{value: 1 gwei}("hehe");
        assertFalse(ok);
    }

    function test_BuyCurrency_Revert_Paused() public {
        vm.prank(pauser);
        forge.pause();

        vm.deal(alice, 1 gwei);
        vm.prank(alice);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        forge.buyCurrency{value: 1 gwei}(1);
    }
}
