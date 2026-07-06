// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

import {BaseTest} from "./BaseTest.t.sol";

contract UdraForgeV1Test is BaseTest {
    function test_Initialize_SetsConfig() public view {
        // role
        assertTrue(forge.hasRole(PAUSER_ROLE, pauser));
        assertTrue(forge.hasRole(UPGRADER_ROLE, upgrader));
        assertTrue(forge.hasRole(GAME_ADMIN_ROLE, gameAdmin));
        assertTrue(forge.hasRole(DEFAULT_ADMIN, admin));
        // uniqueId
        assertEq(forge.nextUniqueId(), FIRST_UNIQUE_ID);
        // prices
        assertEq(forge.materialPrice(RAW_ID), RAW_PRICE);
        assertEq(forge.materialPrice(METAL_ID), METAL_PRICE);
        assertEq(forge.materialPrice(ANIMAL_ID), ANIMAL_PRICE);
        assertEq(forge.materialPrice(CHEMICAL_ID), CHEMICAL_PRICE);
        assertEq(forge.materialPrice(ENHANCEMENT_ID), ENHANCEMENT_PRICE);
    }

    function test_Initialize_Revert_Twice() public {
        vm.expectRevert(Initializable.InvalidInitialization.selector);
        forge.initialize(admin, pauser, upgrader, gameAdmin, TOKEN_URI, ADMIN_DELAY);
    }
}

