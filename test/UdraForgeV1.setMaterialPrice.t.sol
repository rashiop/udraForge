// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV1} from "../src/UdraForgeV1.sol";

contract UdraForgeV1SetMaterialPriceTest is BaseTest {
    function test_SetMaterialPrice_UpdatesPrice_emitsEvent() public {
        vm.prank(gameAdmin);
        vm.expectEmit(true, false, false, true);
        emit UdraForgeV1.MaterialPriceSet(RAW_ID, 99);
        forge.setMaterialPrice(RAW_ID, 99);
        assertEq(forge.materialPrice(RAW_ID), 99);
    }

    function test_SetMaterialPrice_Revert_NoZeroAmount() public {
        vm.prank(gameAdmin);
        vm.expectRevert(UdraForgeV1.NoZeroAmount.selector);
        forge.setMaterialPrice(RAW_ID, 0);
    }

    function test_SetMaterialPrice_Revert_InvalidMaterial() public {
        vm.prank(gameAdmin);
        vm.expectRevert(UdraForgeV1.InvalidMaterial.selector);
        forge.setMaterialPrice(UCT_ID, 10);
    }

    function test_SetMaterialPrice_Revert_NonAdmin() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, GAME_ADMIN_ROLE)
        );
        forge.setMaterialPrice(RAW_ID, 10);
    }

    function test_SetMaterialPrice_WorksWhilePaused() public {
        vm.prank(pauser);
        forge.pause();
        vm.prank(gameAdmin);
        forge.setMaterialPrice(RAW_ID, 99);
        assertEq(forge.materialPrice(RAW_ID), 99);
    }
}
