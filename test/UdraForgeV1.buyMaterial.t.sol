// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV1} from "../src/UdraForgeV1.sol";

contract UdraForgeV1BuyMaterialTest is BaseTest {
    function test_BuyMaterial_MintsMaterial() public {
        uint256 amount = 3;
        _fundUct(alice, RAW_PRICE * amount);
        vm.prank(alice);
        forge.buyMaterial(RAW_ID, amount);
        assertEq(forge.balanceOf(alice, UCT_ID), 0);
        assertEq(forge.balanceOf(alice, RAW_ID), amount);
    }

    function test_BuyMaterial_Revert_ZeroAmount() public {
        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.NoZeroAmount.selector);
        forge.buyMaterial(RAW_ID, 0);
    }

    function test_BuyMaterial_Revert_InvalidMaterial_CurrencyItemId() public {
        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.InvalidMaterial.selector);
        forge.buyMaterial(UCT_ID, 1);
    }

    function test_BuyMaterial_Revert_InvalidMaterial_UniqueItemId() public {
        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.InvalidMaterial.selector);
        forge.buyMaterial(FIRST_UNIQUE_ID, 1);
    }

    function test_BuyMaterial_Revert_InsufficientPayment() public {
        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.InsufficientPayment.selector);
        forge.buyMaterial(RAW_ID, 1);
    }

    function test_BuyMaterial_Revert_Paused() public {
        _fundUct(alice, RAW_PRICE);
        vm.prank(pauser);
        forge.pause();
        vm.prank(alice);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        forge.buyMaterial(RAW_ID, 1);
    }
}
