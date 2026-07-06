// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV2} from "../src/UdraForgeV2.sol";
import {ForgeV2Handler} from "./helpers/ForgeV2Handler.sol";

contract UdraForgeV2InvariantTest is BaseTest {
    UdraForgeV2 internal forgeV2;
    ForgeV2Handler internal handler;

    function setUp() public override {
        super.setUp();
        _setupIronSword();
        forgeV2 = _upgradeToV2();
        handler = new ForgeV2Handler(forgeV2);
        targetContract(address(handler));
    }

    // nextUniqueId must never drop below FIRST_UNIQUE_ID — not even after failed crafts
    function invariant_NextUniqueId_NeverBelowFirst() public view {
        assertGe(forgeV2.nextUniqueId(), FIRST_UNIQUE_ID);
    }

    // the proxy contract itself must never hold UCT — it is always minted to or burned from callers
    function invariant_ContractHoldsNoUCT() public view {
        assertEq(forgeV2.balanceOf(address(forgeV2), UCT_ID), 0);
    }

    // enhancement level must never exceed the contract-defined cap for any crafted item
    function invariant_EnhancementLevel_NeverExceedsMax() public view {
        uint256[] memory items = handler.getCraftedItems();
        for (uint256 i = 0; i < items.length; i++) {
            assertLe(forgeV2.enhancementLevel(items[i]), MAX_ENHANCE_LEVEL);
        }
    }
}
