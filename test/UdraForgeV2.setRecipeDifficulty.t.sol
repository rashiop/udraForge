// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV1} from "../src/UdraForgeV1.sol";
import {UdraForgeV2} from "../src/UdraForgeV2.sol";

contract UdraForgeV2SetRecipeDifficultyTest is BaseTest {
    UdraForgeV2 internal forgeV2;

    function setUp() public override {
        super.setUp();
        _setupIronSword();
        forgeV2 = _upgradeToV2();
    }

    function test_SetRecipeDifficulty_DefaultsToEasy() public view {
        assertEq(uint256(forgeV2.recipeDifficulty(IRON_SWORD)), uint256(UdraForgeV2.Difficulty.EASY));
    }

    function test_SetRecipeDifficulty_StoresDifficulty() public {
        vm.prank(gameAdmin);
        forgeV2.setRecipeDifficulty(IRON_SWORD, UdraForgeV2.Difficulty.HARD);

        assertEq(uint256(forgeV2.recipeDifficulty(IRON_SWORD)), uint256(UdraForgeV2.Difficulty.HARD));
    }

    function test_SetRecipeDifficulty_EmitsEvent() public {
        vm.prank(gameAdmin);
        vm.expectEmit(true, false, false, true);
        emit UdraForgeV2.RecipeDifficultySet(IRON_SWORD, UdraForgeV2.Difficulty.GOD_LIKE);
        forgeV2.setRecipeDifficulty(IRON_SWORD, UdraForgeV2.Difficulty.GOD_LIKE);
    }

    function test_SetRecipeDifficulty_Revert_RecipeNotExist() public {
        bytes32 unknown = keccak256("UNKNOWN");

        vm.prank(gameAdmin);
        vm.expectRevert(UdraForgeV1.InvalidRecipe.selector);
        forgeV2.setRecipeDifficulty(unknown, UdraForgeV2.Difficulty.HARD);
    }

    function test_SetRecipeDifficulty_Revert_NonGameAdmin() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, GAME_ADMIN_ROLE)
        );
        forgeV2.setRecipeDifficulty(IRON_SWORD, UdraForgeV2.Difficulty.HARD);
    }

    function test_SetRecipeDifficulty_WorksWhilePaused() public {
        vm.prank(pauser);
        forge.pause();

        vm.prank(gameAdmin);
        forgeV2.setRecipeDifficulty(IRON_SWORD, UdraForgeV2.Difficulty.MEDIUM);

        assertEq(uint256(forgeV2.recipeDifficulty(IRON_SWORD)), uint256(UdraForgeV2.Difficulty.MEDIUM));
    }
}
