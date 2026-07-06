// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV1} from "../src/UdraForgeV1.sol";

contract UdraForgeV1CraftTest is BaseTest {
    function test_Craft_MintItem() public {
        _setupIronSword();

        _buyMaterialsForCraft(alice);
        vm.prank(alice);
        forge.craft();

        assertEq(forge.balanceOf(alice, RAW_ID), 0);
        assertEq(forge.balanceOf(alice, METAL_ID), 0);
        assertEq(forge.balanceOf(alice, FIRST_UNIQUE_ID), 1);
        assertEq(forge.nextUniqueId(), FIRST_UNIQUE_ID + 1);
    }

    function test_Craft_MintUniqueItems() public {
        _setupIronSword();

        for (uint256 i = 0; i < 3; ++i) {
            _buyMaterialsForCraft(alice);
            vm.prank(alice);
            forge.craft();
            assertEq(forge.balanceOf(alice, FIRST_UNIQUE_ID + i), 1);
        }
        assertEq(forge.nextUniqueId(), FIRST_UNIQUE_ID + 3);
    }

    function test_Craft_Revert_InvalidRecipe() public {
        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.InvalidRecipe.selector);
        forge.craft();
    }

    function test_Craft_Revert_InsufficientMaterials() public {
        _setupIronSword();

        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.InsufficientMaterials.selector);
        forge.craft();
    }

    function test_Craft_Revert_Paused() public {
        _setupIronSword();
        _buyMaterialsForCraft(alice);

        vm.prank(pauser);
        forge.pause();

        vm.prank(alice);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        forge.craft();
    }
}

