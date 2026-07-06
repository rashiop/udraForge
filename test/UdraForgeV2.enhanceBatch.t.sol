// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV1} from "../src/UdraForgeV1.sol";
import {UdraForgeV2} from "../src/UdraForgeV2.sol";

contract UdraForgeV2EnhanceBatchTest is BaseTest {
    UdraForgeV2 internal forgeV2;

    function setUp() public override {
        super.setUp();
        _setupIronSword();
        forgeV2 = _upgradeToV2();
    }

    function test_EnhanceBatch_IncrementsAllLevels() public {
        uint256 item1 = _craftItem(alice);
        uint256 item2 = _craftItem(alice);
        _buyEnhancement(alice, 2);

        uint256[] memory items = new uint256[](2);
        items[0] = item1;
        items[1] = item2;

        vm.prank(alice);
        forgeV2.enhanceBatch(items);

        assertEq(forgeV2.enhancementLevel(item1), 1);
        assertEq(forgeV2.enhancementLevel(item2), 1);
        assertEq(forge.balanceOf(alice, ENHANCEMENT_ID), 0);
    }

    function test_EnhanceBatch_SingleItem() public {
        uint256 item = _craftItem(alice);
        _buyEnhancement(alice, 1);

        uint256[] memory items = new uint256[](1);
        items[0] = item;

        vm.prank(alice);
        forgeV2.enhanceBatch(items);

        assertEq(forgeV2.enhancementLevel(item), 1);
        assertEq(forge.balanceOf(alice, ENHANCEMENT_ID), 0);
    }

    function test_EnhanceBatch_BurnsOneEnhancementPerItem() public {
        uint256 item1 = _craftItem(alice);
        uint256 item2 = _craftItem(alice);
        uint256 item3 = _craftItem(alice);
        _buyEnhancement(alice, 5); // buy extra to verify exact burn amount

        uint256[] memory items = new uint256[](3);
        items[0] = item1;
        items[1] = item2;
        items[2] = item3;

        vm.prank(alice);
        forgeV2.enhanceBatch(items);

        assertEq(forge.balanceOf(alice, ENHANCEMENT_ID), 2); // 5 − 3 = 2
    }

    function test_EnhanceBatch_Revert_EmptyArray() public {
        uint256[] memory items = new uint256[](0);

        vm.prank(alice);
        vm.expectRevert(UdraForgeV2.InvalidBatchLength.selector);
        forgeV2.enhanceBatch(items);
    }

    function test_EnhanceBatch_Revert_ExceedsMaxBatch() public {
        uint256[] memory items = new uint256[](MAX_BATCH + 1);
        for (uint256 i = 0; i < MAX_BATCH + 1; i++) {
            items[i] = FIRST_UNIQUE_ID + i;
        }

        vm.prank(alice);
        vm.expectRevert(UdraForgeV2.InvalidBatchLength.selector);
        forgeV2.enhanceBatch(items);
    }

    function test_EnhanceBatch_Revert_InvalidItemId() public {
        _buyEnhancement(alice, 1);

        uint256[] memory items = new uint256[](1);
        items[0] = ENHANCEMENT_ID; // material ID, not a crafted item

        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.InvalidItem.selector);
        forgeV2.enhanceBatch(items);
    }

    function test_EnhanceBatch_Revert_NotOwner() public {
        uint256 item = _craftItem(alice);
        _buyEnhancement(bob, 1); // bob has enhancement token but not the item

        uint256[] memory items = new uint256[](1);
        items[0] = item;

        vm.prank(bob);
        vm.expectRevert(UdraForgeV1.InsufficientMaterials.selector);
        forgeV2.enhanceBatch(items);
    }

    function test_EnhanceBatch_Revert_MaxLevelReached() public {
        uint256 item1 = _craftItem(alice);
        uint256 item2 = _craftItem(alice);
        _buyEnhancement(alice, 2);

        // force item2 to max level via vm.store — enhancementLevel is at storage slot 2
        uint256 slot = uint256(keccak256(abi.encode(uint256(item2), uint256(2))));
        vm.store(address(proxy), bytes32(slot), bytes32(uint256(MAX_ENHANCE_LEVEL)));

        uint256[] memory items = new uint256[](2);
        items[0] = item1; // passes validation
        items[1] = item2; // at max — reverts

        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.MaxLevelReached.selector);
        forgeV2.enhanceBatch(items);
    }

    function test_EnhanceBatch_Revert_DuplicateIds() public {
        uint256 item = _craftItem(alice);
        _buyEnhancement(alice, 2);

        uint256[] memory items = new uint256[](2);
        items[0] = item;
        items[1] = item;

        vm.prank(alice);
        vm.expectRevert(UdraForgeV2.DuplicateItemIds.selector);
        forgeV2.enhanceBatch(items);
    }

    function test_EnhanceBatch_Revert_Paused() public {
        uint256 item = _craftItem(alice);
        _buyEnhancement(alice, 1);

        vm.prank(pauser);
        forge.pause();

        uint256[] memory items = new uint256[](1);
        items[0] = item;

        vm.prank(alice);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        forgeV2.enhanceBatch(items);
    }
}
