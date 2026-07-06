// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV2} from "../src/UdraForgeV2.sol";

contract UdraForgeV2UpgradeTest is BaseTest {
    UdraForgeV2 internal forgeV2;

    function setUp() public override {
        super.setUp();
        _setupIronSword();
        // establish V1 state before upgrading
        _craftItem(alice); // item 6, nextUniqueId = 7
        _buyEnhancement(alice, 1);
        vm.prank(alice);
        forge.enhanceItem(FIRST_UNIQUE_ID); // enhancementLevel[6] = 1
        forgeV2 = _upgradeToV2();
    }

    function test_Upgrade_PreservesNextUniqueId() public view {
        assertEq(forgeV2.nextUniqueId(), FIRST_UNIQUE_ID + 1);
    }

    function test_Upgrade_PreservesActiveRecipe() public view {
        assertEq(forgeV2.activeRecipe(), IRON_SWORD);
    }

    function test_Upgrade_PreservesMaterialPrices() public view {
        assertEq(forgeV2.materialPrice(RAW_ID), RAW_PRICE);
        assertEq(forgeV2.materialPrice(METAL_ID), METAL_PRICE);
        assertEq(forgeV2.materialPrice(ANIMAL_ID), ANIMAL_PRICE);
        assertEq(forgeV2.materialPrice(CHEMICAL_ID), CHEMICAL_PRICE);
        assertEq(forgeV2.materialPrice(ENHANCEMENT_ID), ENHANCEMENT_PRICE);
    }

    function test_Upgrade_PreservesEnhancementLevel() public view {
        assertEq(forgeV2.enhancementLevel(FIRST_UNIQUE_ID), 1);
    }

    function test_Upgrade_PreservesTokenBalances() public view {
        assertEq(forgeV2.balanceOf(alice, FIRST_UNIQUE_ID), 1);
    }

    function test_Upgrade_V1FunctionsStillWork() public {
        _buyMaterialsForCraft(alice);
        vm.prank(alice);
        forge.craft(); // V2 override — EASY by default, 100% success rate
        assertEq(forgeV2.balanceOf(alice, FIRST_UNIQUE_ID + 1), 1);
        assertEq(forgeV2.nextUniqueId(), FIRST_UNIQUE_ID + 2);
    }

    function test_Upgrade_Revert_NonUpgrader() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, UPGRADER_ROLE)
        );
        forgeV2.upgradeToAndCall(address(0x1), "");
    }
}
