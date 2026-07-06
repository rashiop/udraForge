// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Test} from "forge-std/Test.sol";
import {UdraForgeV1} from "../../src/UdraForgeV1.sol";

/// Invariant handler for UdraForgeV1.
/// All actions go through a single `actor` address to keep balances predictable for assertions.
contract ForgeV1Handler is Test {
    UdraForgeV1 internal forge;
    address internal actor = makeAddr("handler_actor");

    uint256[] internal _craftedItems;

    constructor(UdraForgeV1 _forge) {
        forge = _forge;
    }

    function getCraftedItems() external view returns (uint256[] memory) {
        return _craftedItems;
    }

    function _buyUct(uint256 uct) internal {
        uint256 eth = uct * forge.UCT_RATE();
        vm.deal(actor, eth);
        vm.prank(actor);
        forge.buyCurrency{value: eth}(uct);
    }

    function handleCraft() external {
        // buy exact materials for one IRON_SWORD craft (2 RAW + 3 METAL)
        uint256 uct = forge.materialPrice(forge.RAW_ID()) * 2 + forge.materialPrice(forge.METAL_ID()) * 3;
        _buyUct(uct);

        vm.startPrank(actor);
        forge.buyMaterial(forge.RAW_ID(), 2);
        forge.buyMaterial(forge.METAL_ID(), 3);
        vm.stopPrank();

        uint256 newId = forge.nextUniqueId();
        vm.prank(actor);
        forge.craft();

        _craftedItems.push(newId);
    }

    function handleEnhance(uint256 seed) external {
        if (_craftedItems.length == 0) return;
        uint256 itemId = _craftedItems[bound(seed, 0, _craftedItems.length - 1)];
        if (forge.enhancementLevel(itemId) >= forge.MAX_ENHANCEMENT_LEVEL()) return;

        // Pre-compute the ID before pranking: evaluating forge.ENHANCEMENT_ID() as a call arg
        // would consume a vm.prank before the actual state-changing call.
        uint256 enhId = forge.ENHANCEMENT_ID();
        uint256 uct = forge.materialPrice(enhId);
        _buyUct(uct);

        vm.startPrank(actor);
        forge.buyMaterial(enhId, 1);
        forge.enhanceItem(itemId);
        vm.stopPrank();
    }
}
