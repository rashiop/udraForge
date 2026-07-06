// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV2} from "../src/UdraForgeV2.sol";

contract UdraForgeV2FuzzTest is BaseTest {
    UdraForgeV2 internal forgeV2;

    function setUp() public override {
        super.setUp();
        _setupIronSword();
        forgeV2 = _upgradeToV2();
    }

    // buyMaterialsBatch: any valid single-material call
    // UCT burned == price * amount
    function testFuzz_BuyMaterialsBatch_Single_BurnsExact(uint8 materialIdSeed, uint32 amount) public {
        uint256 materialId = bound(materialIdSeed, RAW_ID, ENHANCEMENT_ID);
        amount = uint32(bound(amount, 1, 100));

        uint256 totalCost = forgeV2.materialPrice(materialId) * amount;
        _fundUct(alice, totalCost);

        uint256[] memory ids = new uint256[](1);
        uint256[] memory amounts = new uint256[](1);
        ids[0] = materialId;
        amounts[0] = amount;

        vm.prank(alice);
        forgeV2.buyMaterialsBatch(ids, amounts);

        assertEq(forge.balanceOf(alice, UCT_ID), 0);
        assertEq(forge.balanceOf(alice, materialId), amount);
    }

    // buyMaterialsBatch: two materials
    // UCT burned == sum of prices * amounts
    function testFuzz_BuyMaterialsBatch_Two_BurnsExactTotal(uint8 seed1, uint32 amount1, uint8 seed2, uint32 amount2)
        public
    {
        uint256 id1 = bound(seed1, RAW_ID, ENHANCEMENT_ID);
        uint256 id2 = bound(seed2, RAW_ID, ENHANCEMENT_ID);
        vm.assume(id1 != id2);
        amount1 = uint32(bound(amount1, 1, 50));
        amount2 = uint32(bound(amount2, 1, 50));

        uint256 totalCost = forgeV2.materialPrice(id1) * amount1 + forgeV2.materialPrice(id2) * amount2;
        _fundUct(alice, totalCost);

        uint256[] memory ids = new uint256[](2);
        uint256[] memory amts = new uint256[](2);
        ids[0] = id1;
        ids[1] = id2;
        amts[0] = amount1;
        amts[1] = amount2;

        vm.prank(alice);
        forgeV2.buyMaterialsBatch(ids, amts);

        assertEq(forge.balanceOf(alice, UCT_ID), 0);
    }

    // craftBatch EASY: any attempts in [1, MAX_BATCH]
    // all items minted, nextUniqueId += attempts
    function testFuzz_CraftBatch_EasyAlwaysMintsAll(uint8 attempts) public {
        attempts = uint8(bound(attempts, 1, MAX_BATCH));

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

    // enhanceBatch: any count in [1, 5]
    // level++
    // total ENHANCEMENT_ID burned == count
    function testFuzz_EnhanceBatch_IncrementsAllByOne(uint8 count) public {
        count = uint8(bound(count, 1, 5));

        uint256[] memory items = new uint256[](count);
        for (uint256 i = 0; i < count; i++) {
            items[i] = _craftItem(alice);
        }
        _buyEnhancement(alice, count);

        uint256[] memory levelsBefore = new uint256[](count);
        for (uint256 i = 0; i < count; i++) {
            levelsBefore[i] = forgeV2.enhancementLevel(items[i]);
        }

        vm.prank(alice);
        forgeV2.enhanceBatch(items);

        for (uint256 i = 0; i < count; i++) {
            assertEq(forgeV2.enhancementLevel(items[i]), levelsBefore[i] + 1);
        }
        assertEq(forge.balanceOf(alice, ENHANCEMENT_ID), 0);
    }

    // setRecipeDifficulty: any valid Difficulty → stored correctly
    function testFuzz_SetRecipeDifficulty_StoresDifficulty(uint8 diffSeed) public {
        UdraForgeV2.Difficulty diff = UdraForgeV2.Difficulty(bound(diffSeed, 0, 3));

        vm.prank(gameAdmin);
        forgeV2.setRecipeDifficulty(IRON_SWORD, diff);

        assertEq(uint8(forgeV2.recipeDifficulty(IRON_SWORD)), uint8(diff));
    }
}
