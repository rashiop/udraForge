// SPDX-License-Identifier: MIT
// Compatible with OpenZeppelin Contracts ^5.6.0
pragma solidity ^0.8.33;

import {UdraForgeV1} from "./UdraForgeV1.sol";

// TASK
// v GE-10: V2 Upgrade Feature – Add buyMaterialsBatch(ids[], amounts[]) to purchase multiple materials in one transaction with single currency burn. State persists from V1; tests confirm balances, recipes, and prices remain after upgrade.

// NOTE: @custom:oz-upgrades-from UdraForgeV1
// tells OZ validator which contract it upgrades from so it can diff the storage layouts
// - Every V1 slot still exists in V2 at the same position
// - No new slots inserted between existing V1 slots - only appended
// - No V1 state variable type-changed
// more on: https://docs.openzeppelin.com/upgrades-plugins/writing-upgradeable#validating-initializers

// NOTE: @custom:oz-upgrades-unsafe-allow missing-initializer
// tells OZ validator "I know there's no standalone initializer here — that's intentional
//  cus V1's initialize() already called all parent inits."
// The storage layout diff (@custom:oz-upgrades-from) still runs normally. The annotation is explicitly documented for this upgrade pattern where a V2 reinitializer has nothing to call.

/// @custom:oz-upgrades-from UdraForgeV1
/// @custom:oz-upgrades-unsafe-allow missing-initializer
contract UdraForgeV2 is UdraForgeV1 {
    enum Difficulty {
        EASY, // 0 — no failure chance (default for V1 recipes)
        MEDIUM, // 1 — no failure chance
        HARD, // 2 — 50% failure chance
        GOD_LIKE // 3 — 75% failure chance
    }

    uint256 private constant HARD_ROLL_THRESHOLD = 50;
    uint256 private constant GOD_LIKE_ROLL_THRESHOLD = 25;

    // ===============================
    //  State variables, appends only
    // ===============================
    /// map recipe names to difficulty level; default to EASY (0) if not set
    mapping(bytes32 => Difficulty) public recipeDifficulty; // x + 5

    event CraftFailed(address indexed crafter, bytes32 indexed recipeKey, Difficulty difficulty);
    event EnhancedBatch(address indexed enhancer, uint256[] itemIds, uint256[] newLevels);
    event MaterialsBatchPurchased(address indexed buyer, uint256[] materialIds, uint256[] amounts, uint256 totalCost);
    event RecipeDifficultySet(bytes32 indexed recipeKey, Difficulty level);

    error DuplicateItemIds();
    error InvalidBatch();
    error InvalidBatchLength();

    function initializeV2() external reinitializer(2) {
        // No new state to initialize — all V2 storage defaults to 0 (Difficulty.EASY).
        // Required to activate the V2 upgrade and pass OZ validation.
    }

    /// ===============================
    ///  User functions
    /// ===============================
    function craft() external virtual override whenNotPaused {
        if (activeRecipe == bytes32(0)) revert InvalidRecipe();

        Recipe memory recipe = _recipes[activeRecipe];
        _checkMaterials(msg.sender, recipe.materialIds, recipe.materialAmounts);

        _burnBatch(msg.sender, recipe.materialIds, recipe.materialAmounts);

        if (_rollCraftSuccess(activeRecipe, 0)) {
            uint256 newItemId = nextUniqueId++;
            _mint(msg.sender, newItemId, 1, "");
            emit Crafted(msg.sender, newItemId, activeRecipe);
        } else {
            emit CraftFailed(msg.sender, activeRecipe, recipeDifficulty[activeRecipe]);
        }
    }

    /// @notice Craft multiple items in one tx, each with its own recipe and difficulty roll
    /// @dev Materials are burned regardless of roll outcome
    function craftBatch(uint256 attempts) external whenNotPaused {
        if (activeRecipe == bytes32(0)) revert InvalidRecipe();
        if (attempts == 0 || attempts > MAX_BATCH) revert MaxBatchExceeded();

        Recipe memory recipe = _recipes[activeRecipe];
        uint256 totalMaterials = recipe.materialIds.length;
        uint256[] memory totalMaterialsRequired = new uint256[](totalMaterials);
        for (uint256 i = 0; i < totalMaterials; ++i) {
            uint256 requiredAmount = recipe.materialAmounts[i] * attempts;
            totalMaterialsRequired[i] = requiredAmount;
        }
        _checkMaterials(msg.sender, recipe.materialIds, totalMaterialsRequired);
        _burnBatch(msg.sender, recipe.materialIds, totalMaterialsRequired);

        for (uint256 i = 0; i < attempts; ++i) {
            if (_rollCraftSuccess(activeRecipe, i)) {
                uint256 newItemId = nextUniqueId++;
                _mint(msg.sender, newItemId, 1, "");
                emit Crafted(msg.sender, newItemId, activeRecipe);
            } else {
                emit CraftFailed(msg.sender, activeRecipe, recipeDifficulty[activeRecipe]);
            }
        }
    }

    /// Roll success based on recipe difficulty; EASY/MEDIUM always succeed, HARD 50% success, GOD_LIKE 25% success. Uses block.prevrandao, msg.sender, nextUniqueId, salt, and block.timestamp for randomness. Salt parameter ensures varied rolls within `craftBatch`
    /// @dev For simplicity, this uses on-chain pseudo-randomness which is manipulable by miners. In production, consider using Off-chain randomness or Verifiable Random Functions (VRFs) for secure randomness.
    function _rollCraftSuccess(bytes32 recipeKey, uint256 salt) internal view returns (bool) {
        Difficulty difficulty = recipeDifficulty[recipeKey];
        if (difficulty <= Difficulty.MEDIUM) return true;

        uint256 roll = uint256(
            keccak256(abi.encodePacked(block.prevrandao, msg.sender, nextUniqueId, salt, block.timestamp))
        ) % 100;

        if (difficulty == Difficulty.HARD) return roll < HARD_ROLL_THRESHOLD;
        return roll < GOD_LIKE_ROLL_THRESHOLD;
    }

    /// @notice Enhance multiple items in one tx, burning one enhancement token per item. Each item’s enhancement level increments by 1. Emit EnhancedBatch with new levels.
    function enhanceBatch(uint256[] calldata itemIds) external whenNotPaused {
        uint256 length = itemIds.length;
        if (length == 0 || length > MAX_BATCH) revert InvalidBatchLength();

        for (uint256 i = 0; i < length; ++i) {
            if (itemIds[i] < FIRST_UNIQUE_ID) revert InvalidItem();
            if (balanceOf(msg.sender, itemIds[i]) < 1) revert InsufficientMaterials();
            if (enhancementLevel[itemIds[i]] >= MAX_ENHANCEMENT_LEVEL) revert MaxLevelReached();
            for (uint256 j = i + 1; j < length; ++j) {
                if (itemIds[i] == itemIds[j]) revert DuplicateItemIds();
            }
        }

        _burn(msg.sender, ENHANCEMENT_ID, length);

        uint256[] memory newLevels = new uint256[](length);
        for (uint256 i = 0; i < length; ++i) {
            uint256 itemLevel = enhancementLevel[itemIds[i]] + 1;
            enhancementLevel[itemIds[i]] = itemLevel;
            newLevels[i] = itemLevel;
        }

        emit EnhancedBatch(msg.sender, itemIds, newLevels);
    }

    /// @notice Purchase multiple materials in one transaction with single currency burn
    function buyMaterialsBatch(uint256[] calldata ids, uint256[] calldata amounts) external whenNotPaused {
        uint256 length = ids.length;
        if (length != amounts.length) revert InvalidBatch();
        if (length == 0 || length > MAX_BATCH) revert InvalidBatchLength();

        uint256 totalPrice;
        for (uint256 i = 0; i < length; ++i) {
            if (amounts[i] == 0) revert NoZeroAmount();
            _isValidMaterial(ids[i]);
            uint256 price = materialPrice[ids[i]];
            if (price == 0) revert InvalidMaterial();
            totalPrice += price * amounts[i];
            for (uint256 j = i + 1; j < length; ++j) {
                if (ids[i] == ids[j]) revert DuplicateMaterialIds();
            }
        }
        if (balanceOf(msg.sender, UCT_ID) < totalPrice) revert InsufficientPayment();

        _burn(msg.sender, UCT_ID, totalPrice);
        _mintBatch(msg.sender, ids, amounts, "");

        emit MaterialsBatchPurchased(msg.sender, ids, amounts, totalPrice);
    }

    /// ===============================
    ///  Admin functions
    /// ===============================
    function setRecipeDifficulty(bytes32 recipe, Difficulty level) external onlyRole(GAME_ADMIN_ROLE) {
        if (_recipes[recipe].materialIds.length == 0) revert InvalidRecipe();
        recipeDifficulty[recipe] = level;

        emit RecipeDifficultySet(recipe, level);
    }
}
