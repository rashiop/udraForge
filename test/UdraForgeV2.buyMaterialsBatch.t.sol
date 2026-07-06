// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV1} from "../src/UdraForgeV1.sol";
import {UdraForgeV2} from "../src/UdraForgeV2.sol";

contract UdraForgeV2BuyMaterialsBatchTest is BaseTest {
    UdraForgeV2 internal forgeV2;

    function setUp() public override {
        super.setUp();
        _setupIronSword();
        forgeV2 = _upgradeToV2();
    }

    function test_BuyMaterialsBatch_BurnsSingleUCT_MintsMultiple() public {
        uint256[] memory ids = new uint256[](2);
        uint256[] memory amounts = new uint256[](2);
        ids[0] = RAW_ID;
        ids[1] = METAL_ID;
        amounts[0] = 2;
        amounts[1] = 3;

        uint256 totalCost = RAW_PRICE * 2 + METAL_PRICE * 3;
        _fundUct(alice, totalCost);

        vm.prank(alice);
        forgeV2.buyMaterialsBatch(ids, amounts);

        assertEq(forge.balanceOf(alice, UCT_ID), 0);
        assertEq(forge.balanceOf(alice, RAW_ID), 2);
        assertEq(forge.balanceOf(alice, METAL_ID), 3);
    }

    function test_BuyMaterialsBatch_SingleItem() public {
        uint256[] memory ids = new uint256[](1);
        uint256[] memory amounts = new uint256[](1);
        ids[0] = ANIMAL_ID;
        amounts[0] = 5;

        _fundUct(alice, ANIMAL_PRICE * 5);

        vm.prank(alice);
        forgeV2.buyMaterialsBatch(ids, amounts);

        assertEq(forge.balanceOf(alice, ANIMAL_ID), 5);
        assertEq(forge.balanceOf(alice, UCT_ID), 0);
    }

    function test_BuyMaterialsBatch_MaxBatch() public {
        // all 5 unique material types — maximum batch without duplicates given 5 material IDs
        uint256[] memory ids = new uint256[](5);
        uint256[] memory amounts = new uint256[](5);
        ids[0] = RAW_ID;
        amounts[0] = 2;
        ids[1] = METAL_ID;
        amounts[1] = 3;
        ids[2] = ANIMAL_ID;
        amounts[2] = 1;
        ids[3] = CHEMICAL_ID;
        amounts[3] = 4;
        ids[4] = ENHANCEMENT_ID;
        amounts[4] = 1;

        uint256 totalCost = RAW_PRICE * 2 + METAL_PRICE * 3 + ANIMAL_PRICE + CHEMICAL_PRICE * 4 + ENHANCEMENT_PRICE;
        _fundUct(alice, totalCost);

        vm.prank(alice);
        forgeV2.buyMaterialsBatch(ids, amounts);

        assertEq(forge.balanceOf(alice, RAW_ID), 2);
        assertEq(forge.balanceOf(alice, METAL_ID), 3);
        assertEq(forge.balanceOf(alice, ANIMAL_ID), 1);
        assertEq(forge.balanceOf(alice, CHEMICAL_ID), 4);
        assertEq(forge.balanceOf(alice, ENHANCEMENT_ID), 1);
        assertEq(forge.balanceOf(alice, UCT_ID), 0);
    }

    function test_BuyMaterialsBatch_Revert_LengthMismatch() public {
        uint256[] memory ids = new uint256[](2);
        uint256[] memory amounts = new uint256[](1);
        ids[0] = RAW_ID;
        ids[1] = METAL_ID;
        amounts[0] = 1;

        _fundUct(alice, 100);

        vm.prank(alice);
        vm.expectRevert(UdraForgeV2.InvalidBatch.selector);
        forgeV2.buyMaterialsBatch(ids, amounts);
    }

    function test_BuyMaterialsBatch_Revert_EmptyArray() public {
        uint256[] memory ids = new uint256[](0);
        uint256[] memory amounts = new uint256[](0);

        vm.prank(alice);
        vm.expectRevert(UdraForgeV2.InvalidBatchLength.selector);
        forgeV2.buyMaterialsBatch(ids, amounts);
    }

    function test_BuyMaterialsBatch_Revert_ExceedsMaxBatch() public {
        uint256[] memory ids = new uint256[](11);
        uint256[] memory amounts = new uint256[](11);
        for (uint256 i = 0; i < 11; i++) {
            ids[i] = RAW_ID;
            amounts[i] = 1;
        }

        vm.prank(alice);
        vm.expectRevert(UdraForgeV2.InvalidBatchLength.selector);
        forgeV2.buyMaterialsBatch(ids, amounts);
    }

    function test_BuyMaterialsBatch_Revert_ZeroAmount() public {
        uint256[] memory ids = new uint256[](2);
        uint256[] memory amounts = new uint256[](2);
        ids[0] = RAW_ID;
        ids[1] = METAL_ID;
        amounts[0] = 1;
        amounts[1] = 0;

        _fundUct(alice, 100);

        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.NoZeroAmount.selector);
        forgeV2.buyMaterialsBatch(ids, amounts);
    }

    function test_BuyMaterialsBatch_Revert_InvalidMaterial_CurrencyId() public {
        uint256[] memory ids = new uint256[](1);
        uint256[] memory amounts = new uint256[](1);
        ids[0] = UCT_ID;
        amounts[0] = 1;

        _fundUct(alice, 100);

        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.InvalidMaterial.selector);
        forgeV2.buyMaterialsBatch(ids, amounts);
    }

    function test_BuyMaterialsBatch_Revert_InvalidMaterial_UniqueItemId() public {
        uint256[] memory ids = new uint256[](1);
        uint256[] memory amounts = new uint256[](1);
        ids[0] = FIRST_UNIQUE_ID;
        amounts[0] = 1;

        _fundUct(alice, 100);

        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.InvalidMaterial.selector);
        forgeV2.buyMaterialsBatch(ids, amounts);
    }

    function test_BuyMaterialsBatch_Revert_InsufficientUCT() public {
        uint256[] memory ids = new uint256[](1);
        uint256[] memory amounts = new uint256[](1);
        ids[0] = RAW_ID;
        amounts[0] = 10;

        _fundUct(alice, RAW_PRICE * 10 - 1); // one UCT short

        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.InsufficientPayment.selector);
        forgeV2.buyMaterialsBatch(ids, amounts);
    }

    function test_BuyMaterialsBatch_Revert_DuplicateIds() public {
        uint256[] memory ids = new uint256[](2);
        uint256[] memory amounts = new uint256[](2);
        ids[0] = RAW_ID;
        ids[1] = RAW_ID;
        amounts[0] = 1;
        amounts[1] = 2;

        _fundUct(alice, RAW_PRICE * 3);

        vm.prank(alice);
        vm.expectRevert(UdraForgeV1.DuplicateMaterialIds.selector);
        forgeV2.buyMaterialsBatch(ids, amounts);
    }

    function test_BuyMaterialsBatch_Revert_Paused() public {
        uint256[] memory ids = new uint256[](1);
        uint256[] memory amounts = new uint256[](1);
        ids[0] = RAW_ID;
        amounts[0] = 1;

        _fundUct(alice, RAW_PRICE);

        vm.prank(pauser);
        forge.pause();

        vm.prank(alice);
        vm.expectRevert(Pausable.EnforcedPause.selector);
        forgeV2.buyMaterialsBatch(ids, amounts);
    }
}
