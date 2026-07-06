// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Test} from "forge-std/Test.sol";
import {UdraForgeV2} from "../../src/UdraForgeV2.sol";

/// Invariant handler for UdraForgeV2.
/// All actions go through a single `actor` address to keep balances predictable.
/// Uses EASY difficulty throughout so all crafts succeed deterministically.
contract ForgeV2Handler is Test {
    UdraForgeV2 internal forgeV2;
    address internal actor = makeAddr("handler_actor");

    uint256[] internal _craftedItems;

    constructor(UdraForgeV2 _forgeV2) {
        forgeV2 = _forgeV2;
    }

    function getCraftedItems() external view returns (uint256[] memory) {
        return _craftedItems;
    }

    function _buyUct(uint256 uct) internal {
        uint256 eth = uct * forgeV2.UCT_RATE();
        vm.deal(actor, eth);
        vm.prank(actor);
        forgeV2.buyCurrency{value: eth}(uct);
    }

    // single craft via V2 override
    // default easy, 100% success rate, so no need for randomness here
    function handleCraft() external {
        uint256 uct = forgeV2.materialPrice(forgeV2.RAW_ID()) * 2 + forgeV2.materialPrice(forgeV2.METAL_ID()) * 3;
        _buyUct(uct);
        vm.startPrank(actor);
        forgeV2.buyMaterial(forgeV2.RAW_ID(), 2);
        forgeV2.buyMaterial(forgeV2.METAL_ID(), 3);
        vm.stopPrank();

        uint256 newId = forgeV2.nextUniqueId();
        vm.prank(actor);
        forgeV2.craft();
        _craftedItems.push(newId);
    }

    // default easy, 100% success rate, so no need for randomness here
    function handleCraftBatch(uint8 attempts) external {
        attempts = uint8(bound(attempts, 1, forgeV2.MAX_BATCH()));

        uint256 uct =
            (forgeV2.materialPrice(forgeV2.RAW_ID()) * 2 + forgeV2.materialPrice(forgeV2.METAL_ID()) * 3) * attempts;
        _buyUct(uct);
        vm.startPrank(actor);
        forgeV2.buyMaterial(forgeV2.RAW_ID(), 2 * attempts);
        forgeV2.buyMaterial(forgeV2.METAL_ID(), 3 * attempts);
        vm.stopPrank();

        uint256 startId = forgeV2.nextUniqueId();
        vm.prank(actor);
        forgeV2.craftBatch(attempts);

        for (uint256 i = 0; i < attempts; i++) {
            _craftedItems.push(startId + i);
        }
    }

    // single-item enhancement
    function handleEnhance(uint256 seed) external {
        if (_craftedItems.length == 0) return;
        uint256 itemId = _craftedItems[bound(seed, 0, _craftedItems.length - 1)];
        if (forgeV2.enhancementLevel(itemId) >= forgeV2.MAX_ENHANCEMENT_LEVEL()) return;

        uint256 enhId = forgeV2.ENHANCEMENT_ID();
        uint256 uct = forgeV2.materialPrice(enhId);
        _buyUct(uct);

        vm.startPrank(actor);
        forgeV2.buyMaterial(enhId, 1);
        forgeV2.enhanceItem(itemId);
        vm.stopPrank();
    }

    // batch enhancement — picks up to MAX_BATCH eligible items (not at max level)
    function handleEnhanceBatch(uint8 countSeed) external {
        if (_craftedItems.length == 0) return;

        uint256 maxBatch = forgeV2.MAX_BATCH();
        uint256[] memory temp = new uint256[](maxBatch);
        uint256 found = 0;
        for (uint256 i = 0; i < _craftedItems.length && found < maxBatch; i++) {
            if (forgeV2.enhancementLevel(_craftedItems[i]) < forgeV2.MAX_ENHANCEMENT_LEVEL()) {
                temp[found++] = _craftedItems[i];
            }
        }
        if (found == 0) return;

        uint256 count = bound(countSeed, 1, found);
        uint256[] memory items = new uint256[](count);
        for (uint256 i = 0; i < count; i++) {
            items[i] = temp[i];
        }

        // Pre-compute enhancement ID before pranking for the same reason as handleEnhance.
        uint256 enhId = forgeV2.ENHANCEMENT_ID();
        uint256 uct = forgeV2.materialPrice(enhId) * count;
        _buyUct(uct);
        vm.startPrank(actor);
        forgeV2.buyMaterial(enhId, count);
        forgeV2.enhanceBatch(items);
        vm.stopPrank();
    }
}
