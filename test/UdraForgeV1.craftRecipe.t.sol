// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV1} from "../src/UdraForgeV1.sol";

contract UdraForgeV1CraftRecipeTest is BaseTest {
    uint256[] internal _ids;
    uint256[] internal _amounts;

    function setUp() public override {
        super.setUp();
        _ids = new uint256[](2);
        _amounts = new uint256[](2);
        _ids[0] = RAW_ID;
        _ids[1] = METAL_ID;
        _amounts[0] = 2;
        _amounts[1] = 3;
    }

    function test_CraftRecipe_StoresRecipe_Activates_EmitsEvent() public {
        bytes32 name = keccak256("TEST");
        vm.prank(gameAdmin);
        vm.expectEmit(true, false, false, false);
        emit UdraForgeV1.CraftRecipe(name, _ids, _amounts);
        forge.craftRecipe(name, _ids, _amounts, true);
        assertEq(forge.activeRecipe(), name);
    }

    function test_CraftRecipe_Revert_InvalidRecipeName() public {
        vm.prank(gameAdmin);
        vm.expectRevert(UdraForgeV1.InvalidRecipeName.selector);
        forge.craftRecipe(bytes32(0), _ids, _amounts, true);
    }

    function test_CraftRecipe_Revert_LengthMismatch() public {
        uint256[] memory short = new uint256[](1);
        short[0] = 2;
        vm.prank(gameAdmin);
        vm.expectRevert(UdraForgeV1.InvalidRecipe.selector);
        forge.craftRecipe(keccak256("X"), _ids, short, false);
    }

    function test_CraftRecipe_Revert_ZeroAmount() public {
        uint256[] memory ids = new uint256[](1);
        uint256[] memory amounts = new uint256[](1);
        ids[0] = RAW_ID;
        amounts[0] = 0;
        vm.prank(gameAdmin);
        vm.expectRevert(UdraForgeV1.NoZeroAmount.selector);
        forge.craftRecipe(keccak256("X"), ids, amounts, false);
    }

    function test_CraftRecipe_Revert_ExceedsMaxBatch() public {
        uint256 n = MAX_BATCH + 1;
        uint256[] memory ids = new uint256[](n);
        uint256[] memory amounts = new uint256[](n);
        vm.prank(gameAdmin);
        vm.expectRevert(UdraForgeV1.MaxBatchExceeded.selector);
        forge.craftRecipe(keccak256("X"), ids, amounts, false);
    }

    function test_CraftRecipe_Revert_DuplicateMaterialIds() public {
        uint256[] memory ids = new uint256[](2);
        uint256[] memory amounts = new uint256[](2);
        ids[0] = RAW_ID;
        ids[1] = RAW_ID;
        amounts[0] = 1;
        amounts[1] = 1;
        vm.prank(gameAdmin);
        vm.expectRevert(UdraForgeV1.DuplicateMaterialIds.selector);
        forge.craftRecipe(keccak256("X"), ids, amounts, false);
    }

    function test_CraftRecipe_Revert_InvalidMaterialId() public {
        uint256[] memory ids = new uint256[](1);
        uint256[] memory amounts = new uint256[](1);
        ids[0] = UCT_ID;
        amounts[0] = 1;
        vm.prank(gameAdmin);
        vm.expectRevert(UdraForgeV1.InvalidMaterial.selector);
        forge.craftRecipe(keccak256("X"), ids, amounts, false);
    }

    function test_CraftRecipe_Revert_NonAdmin() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, GAME_ADMIN_ROLE)
        );
        forge.craftRecipe(keccak256("X"), _ids, _amounts, false);
    }

    function test_CraftRecipe_WorksWhilePaused() public {
        vm.prank(pauser);
        forge.pause();
        vm.prank(gameAdmin);
        forge.craftRecipe(keccak256("PAUSED_RECIPE"), _ids, _amounts, true);
        assertEq(forge.activeRecipe(), keccak256("PAUSED_RECIPE"));
    }
}
