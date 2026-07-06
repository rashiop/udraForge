// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {Upgrades} from "openzeppelin-foundry-upgrades/Upgrades.sol";

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV1} from "../src/UdraForgeV1.sol";
import {UdraForgeV2} from "../src/UdraForgeV2.sol";

contract UdraForgeV2CraftTest is BaseTest {
    UdraForgeV2 internal forgeV2;

    function setUp() public override {
        super.setUp();
        _setupIronSword();
        forgeV2 = _upgradeToV2();
    }

    // finds a prevrandao value that makes the craft roll >= threshold (i.e. failure)
    // threshold: 50 for HARD, 25 for GOD_LIKE
    function _prevrandaoForFail(uint256 uniqueId, uint8 threshold) internal view returns (uint256) {
        for (uint256 i = 0; i < 10000; i++) {
            uint256 roll = uint256(keccak256(abi.encodePacked(i, alice, uniqueId, uint256(0), block.timestamp))) % 100;
            if (roll >= threshold) return i;
        }
        revert("no prevrandao found");
    }

    // ── craft() ──────────────────────────────────────────────────────────────

    function test_CraftV2_Easy_MintsItem() public {
        _buyMaterialsForCraft(alice);
        vm.prank(alice);
        forgeV2.craft();

        assertEq(forgeV2.balanceOf(alice, FIRST_UNIQUE_ID), 1);
        assertEq(forgeV2.nextUniqueId(), FIRST_UNIQUE_ID + 1);
    }

    function test_CraftV2_Medium_MintsItem() public {
        vm.prank(gameAdmin);
        forgeV2.setRecipeDifficulty(IRON_SWORD, UdraForgeV2.Difficulty.MEDIUM);

        _buyMaterialsForCraft(alice);
        vm.prank(alice);
        forgeV2.craft();

        assertEq(forgeV2.balanceOf(alice, FIRST_UNIQUE_ID), 1);
    }

    function test_CraftV2_Hard_Failure_MaterialsBurned_EmitsCraftFailed() public {
        vm.prank(gameAdmin);
        forgeV2.setRecipeDifficulty(IRON_SWORD, UdraForgeV2.Difficulty.HARD);

        _buyMaterialsForCraft(alice);

        uint256 badRandao = _prevrandaoForFail(forgeV2.nextUniqueId(), 50);
        vm.prevrandao(bytes32(badRandao));

        vm.prank(alice);
        vm.expectEmit(true, true, false, true);
        emit UdraForgeV2.CraftFailed(alice, IRON_SWORD, UdraForgeV2.Difficulty.HARD);
        forgeV2.craft();

        assertEq(forgeV2.balanceOf(alice, RAW_ID), 0);
        assertEq(forgeV2.balanceOf(alice, METAL_ID), 0);
        assertEq(forgeV2.nextUniqueId(), FIRST_UNIQUE_ID); // no item minted
    }

    function test_CraftV2_Revert_Paused() public {
        _buyMaterialsForCraft(alice);

        vm.prank(pauser);
        forge.pause();

        vm.prank(alice);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        forgeV2.craft();
    }

    function test_CraftBatch_Easy_AllSucceed() public {
        uint256 attempts = 3;
        uint256 total = (RAW_PRICE * IRON_SWORD_RAW_AMOUNT + METAL_PRICE * IRON_SWORD_METAL_AMOUNT) * attempts;
        _fundUct(alice, total);
        vm.startPrank(alice);
        forge.buyMaterial(RAW_ID, IRON_SWORD_RAW_AMOUNT * attempts);
        forge.buyMaterial(METAL_ID, IRON_SWORD_METAL_AMOUNT * attempts);
        vm.stopPrank();

        uint256 startId = forgeV2.nextUniqueId();

        vm.prank(alice);
        forgeV2.craftBatch(attempts);

        assertEq(forgeV2.nextUniqueId(), startId + attempts);
        for (uint256 i = 0; i < attempts; i++) {
            assertEq(forgeV2.balanceOf(alice, startId + i), 1);
        }
    }

    function test_CraftBatch_BurnsAllMaterialsUpfront() public {
        uint256 attempts = 2;
        uint256 total = (RAW_PRICE * IRON_SWORD_RAW_AMOUNT + METAL_PRICE * IRON_SWORD_METAL_AMOUNT) * attempts;
        _fundUct(alice, total);
        vm.startPrank(alice);
        forge.buyMaterial(RAW_ID, IRON_SWORD_RAW_AMOUNT * attempts);
        forge.buyMaterial(METAL_ID, IRON_SWORD_METAL_AMOUNT * attempts);
        vm.stopPrank();

        vm.prank(alice);
        forgeV2.craftBatch(attempts);

        assertEq(forgeV2.balanceOf(alice, RAW_ID), 0);
        assertEq(forgeV2.balanceOf(alice, METAL_ID), 0);
    }

    function test_CraftBatch_Revert_ZeroAttempts() public {
        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.MaxBatchExceeded.selector);
        forgeV2.craftBatch(0);
    }

    function test_CraftBatch_Revert_ExceedsMaxBatch() public {
        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.MaxBatchExceeded.selector);
        forgeV2.craftBatch(MAX_BATCH + 1);
    }

    function test_CraftBatch_Revert_InsufficientMaterials() public {
        // fund for 1 attempt only, then request 2
        _buyMaterialsForCraft(alice);

        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.InsufficientMaterials.selector);
        forgeV2.craftBatch(2);
    }

    function test_CraftBatch_Revert_NoActiveRecipe() public {
        // upgrade from a fresh proxy with no recipe set
        address payable freshProxy = payable(_deployV1());

        vm.startPrank(upgrader);
        Upgrades.upgradeProxy(freshProxy, "UdraForgeV2.sol:UdraForgeV2", abi.encodeCall(UdraForgeV2.initializeV2, ()));
        vm.stopPrank();
        
        UdraForgeV2 freshV2 = UdraForgeV2(freshProxy);

        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.InvalidRecipe.selector);
        freshV2.craftBatch(1);
    }

    function test_CraftBatch_Revert_Paused() public {
        _buyMaterialsForCraft(alice);

        vm.prank(pauser);
        forge.pause();

        vm.prank(alice);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        forgeV2.craftBatch(1);
    }
}
