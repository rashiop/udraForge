// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV1} from "../src/UdraForgeV1.sol";

contract UdraForgeV1FuzzTest is BaseTest {
    function setUp() public override {
        super.setUp();
        _setupIronSword();
    }

    // buyCurrency: any amount ≥ 1 → UCT balance == amount, ETH cost == amount * UCT_RATE
    function testFuzz_BuyCurrency_MintsExactAmount(uint64 amount) public {
        amount = uint64(bound(amount, 1, 10_000));
        uint256 cost = uint256(amount) * UCT_RATE;

        vm.deal(alice, cost);
        vm.prank(alice);
        forge.buyCurrency{value: cost}(amount);

        assertEq(forge.balanceOf(alice, UCT_ID), amount);
        assertEq(alice.balance, 0);
    }

    // buyCurrency: any overpayment → reverts NeedExactAmount
    function testFuzz_BuyCurrency_Overpayment_Reverts(uint32 amount, uint32 extraGwei) public {
        amount = uint32(bound(amount, 1, 1_000));
        extraGwei = uint32(bound(extraGwei, 1, 1_000));
        uint256 cost = uint256(amount) * UCT_RATE;
        uint256 extra = uint256(extraGwei) * UCT_RATE;

        vm.deal(alice, cost + extra);
        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.NeedExactAmount.selector);
        forge.buyCurrency{value: cost + extra}(amount);
    }

    // buyMaterial: any valid materialId, any amount ≥ 1 → UCT burned = price * amount
    function testFuzz_BuyMaterial_BurnsExactUCT(uint8 materialIdSeed, uint32 amount) public {
        uint256 materialId = bound(materialIdSeed, RAW_ID, ENHANCEMENT_ID);
        amount = uint32(bound(amount, 1, 100));

        uint256 totalCost = forge.materialPrice(materialId) * amount;
        _fundUct(alice, totalCost);

        vm.prank(alice);
        forge.buyMaterial(materialId, amount);

        assertEq(forge.balanceOf(alice, UCT_ID), 0);
        assertEq(forge.balanceOf(alice, materialId), amount);
    }

    // setMaterialPrice: any valid materialId, any price > 0 → stored correctly
    function testFuzz_SetMaterialPrice_StoresPrice(uint8 materialIdSeed, uint128 price) public {
        uint256 materialId = bound(materialIdSeed, RAW_ID, ENHANCEMENT_ID);
        price = uint128(bound(price, 1, type(uint128).max));

        vm.prank(gameAdmin);
        forge.setMaterialPrice(materialId, price);

        assertEq(forge.materialPrice(materialId), price);
    }

    // craft: N crafts → nextUniqueId increases by exactly N, each item has supply 1
    function testFuzz_Craft_IncrementsUniqueId(uint8 crafts) public {
        crafts = uint8(bound(crafts, 1, 5));
        uint256 startId = forge.nextUniqueId();

        for (uint256 i = 0; i < crafts; i++) {
            _buyMaterialsForCraft(alice);
            vm.prank(alice);
            forge.craft();
            assertEq(forge.balanceOf(alice, startId + i), 1);
        }

        assertEq(forge.nextUniqueId(), startId + crafts);
    }
}
