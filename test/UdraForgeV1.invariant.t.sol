// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {BaseTest} from "./BaseTest.t.sol";
import {ForgeV1Handler} from "./helpers/ForgeV1Handler.sol";

contract UdraForgeV1InvariantTest is BaseTest {
    ForgeV1Handler internal handler;

    function setUp() public override {
        super.setUp();
        _setupIronSword();
        handler = new ForgeV1Handler(forge);
        targetContract(address(handler));
    }

    // nextUniqueId must never drop below FIRST_UNIQUE_ID (= 6)
    function invariant_NextUniqueId_NeverBelowFirst() public view {
        assertGe(forge.nextUniqueId(), FIRST_UNIQUE_ID);
    }

    // the proxy contract itself must never hold UCT — it is always minted to or burned from callers
    function invariant_ContractHoldsNoUCT() public view {
        assertEq(forge.balanceOf(address(forge), UCT_ID), 0);
    }

    // enhancement level must never exceed the contract-defined cap for any crafted item
    function invariant_EnhancementLevel_NeverExceedsMax() public view {
        uint256[] memory items = handler.getCraftedItems();
        for (uint256 i = 0; i < items.length; i++) {
            assertLe(forge.enhancementLevel(items[i]), MAX_ENHANCE_LEVEL);
        }
    }
}
