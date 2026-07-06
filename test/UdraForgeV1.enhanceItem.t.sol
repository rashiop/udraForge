// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV1} from "../src/UdraForgeV1.sol";

contract UdraForgeV1EnhanceItemTest is BaseTest {
    uint256 internal itemId;

    function setUp() public override {
        super.setUp();
        _setupIronSword();
        itemId = _craftItem(alice);
        _buyEnhancement(alice, 1);
    }

    function test_EnhanceItem_IncrementsLevel() public {
        vm.prank(alice);
        forge.enhanceItem(itemId);
        assertEq(forge.balanceOf(alice, ENHANCEMENT_ID), 0);
        assertEq(forge.enhancementLevel(itemId), 1);
    }

    function test_EnhanceItem_Revert_InvalidItem() public {
        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.InvalidItem.selector);
        forge.enhanceItem(FIRST_UNIQUE_ID - 1);
    }

    function test_EnhanceItem_CallerDoesNotOwnItem_Revert_InsufficientMaterials() public {
        _buyEnhancement(bob, 1);
        vm.prank(bob);
        vm.expectRevert(UdraForgeV1.InsufficientMaterials.selector);
        forge.enhanceItem(itemId);
    }

    function test_EnhanceItem_NoEnhancementMaterial_Revert_InsufficientMaterials() public {
        // Drain the one enhancement token from setUp
        vm.prank(alice);
        forge.enhanceItem(itemId);

        uint256 newItemId = _craftItem(alice);
        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.InsufficientMaterials.selector);
        forge.enhanceItem(newItemId);
    }

    function test_EnhanceItem_Revert_MaxLevelReached() public {
        // enhancementLevel is at storage slot 2
        uint256 slot = uint256(keccak256(abi.encode(uint256(itemId), uint256(2))));
        vm.store(address(proxy), bytes32(slot), bytes32(uint256(MAX_ENHANCE_LEVEL)));

        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.MaxLevelReached.selector);
        forge.enhanceItem(itemId);
    }

    function test_EnhanceItem_Revert_Paused() public {
        vm.prank(pauser);
        forge.pause();
        vm.prank(alice);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        forge.enhanceItem(itemId);
    }
}
