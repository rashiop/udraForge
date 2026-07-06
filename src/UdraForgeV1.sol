// SPDX-License-Identifier: MIT
// Compatible with OpenZeppelin Contracts ^5.6.0
pragma solidity ^0.8.33;

import {
    AccessControlDefaultAdminRulesUpgradeable
} from "@openzeppelin/contracts-upgradeable/access/extensions/AccessControlDefaultAdminRulesUpgradeable.sol";
import {ERC1155Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC1155/ERC1155Upgradeable.sol";
import {
    ERC1155PausableUpgradeable
} from "@openzeppelin/contracts-upgradeable/token/ERC1155/extensions/ERC1155PausableUpgradeable.sol";
import {ReentrancyGuardTransient} from "@openzeppelin/contracts/utils/ReentrancyGuardTransient.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";

// TASK
// v GE-1	Proxy & Upgradeability – Deploy behind a UUPS proxy with OZ upgradeable contracts. Initialize once, set roles (DEFAULT_ADMIN_ROLE, PAUSER_ROLE, UPGRADER_ROLE, GAME_ADMIN_ROLE), base URI, currency ID 0, material IDs starting from 1, and nextUniqueId for crafted items.
// v GE-2	Pause Control – Role-gated pause/unpause. Paused state blocks currency buys, material purchases, and crafting.
// v GE-3	Currency Acquisition – fixed-price ETH sale. use BuyCurrency(amount) mints fungible token ID 0 for ETH at fixed price per unit. Checks price match, not paused. ETH stays in contract. Emit CurrencyBought.
// v GE-4	Admin Withdrawals – withdraw(to, amount) lets admin pull ETH. Checks CEI pattern, not paused, non-zero address, enough balance. Uses nonReentrant. Emit Withdrawn.
// v GE-5	Material Pricing & Storage – Maintain materialPrice[id] in currency units. Role-gated updates via setMaterialPrice. Emit MaterialPriceSet.
// v GE-6	Material Purchase – buyMaterial(id, amount) burns caller’s currency, mints materials. Checks not paused, valid material, enough currency. Emit MaterialPurchased.
// v GE-7	Craft Recipes – Store active recipe mapping material IDs → required quantities. Role-gated setRecipe sets one active recipe. Emit RecipeSet.
// v GE-8	Crafting Items – craft() burns recipe materials from caller, mints new unique ID with supply 1, increments nextUniqueId. Checks not paused, has materials, unique ID unused. Emit Crafted.
// v GE-9	Security & Best Practices – All value paths follow checks-effects-interactions, nonReentrant on ETH transfers, no tx.origin, no unbounded loops in state-changing code.
// [ON V2] GE-10	V2 Upgrade Feature – Add buyMaterialsBatch(ids[], amounts[]) to purchase multiple materials in one transaction with single currency burn. State persists from V1; tests confirm balances, recipes, and prices remain after upgrade.

contract UdraForgeV1 is
    Initializable,
    ERC1155Upgradeable,
    AccessControlDefaultAdminRulesUpgradeable,
    ERC1155PausableUpgradeable,
    UUPSUpgradeable,
    ReentrancyGuardTransient
{
    struct Recipe {
        uint256[] materialIds;
        uint256[] materialAmounts;
    }

    uint256 public constant UCT_RATE = 1 gwei; // 1 UCT = 0.000000001 ETH
    uint256 public constant UCT_ID = 0;
    uint256 public constant RAW_ID = 1;
    uint256 public constant METAL_ID = 2;
    uint256 public constant ANIMAL_ID = 3;
    uint256 public constant CHEMICAL_ID = 4;
    uint256 public constant ENHANCEMENT_ID = 5;
    uint256 public constant FIRST_UNIQUE_ID = 6;
    uint256 public constant MAX_BATCH = 10;
    uint256 public constant MAX_ENHANCEMENT_LEVEL = 99;

    uint256 public constant RAW_PRICE = 10;
    uint256 public constant METAL_PRICE = 20;
    uint256 public constant ANIMAL_PRICE = 15;
    uint256 public constant CHEMICAL_PRICE = 25;
    uint256 public constant ENHANCEMENT_PRICE = 50;
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");
    bytes32 public constant GAME_ADMIN_ROLE = keccak256("GAME_ADMIN_ROLE");

    // ===============================
    //  State variables, appends only
    // ===============================
    uint256 public nextUniqueId;
    bytes32 public activeRecipe;
    mapping(uint256 => uint256) public enhancementLevel;
    mapping(uint256 => uint256) public materialPrice;
    mapping(bytes32 => Recipe) internal _recipes;

    event CurrencyBought(address indexed buyer, uint256 amount);
    event Crafted(address indexed crafter, uint256 indexed itemId, bytes32 indexed recipeName);
    event CraftRecipe(bytes32 indexed recipeName, uint256[] materialIds, uint256[] materialAmounts);
    event Enhanced(address indexed enhancer, uint256 indexed itemId, uint256 newLevel);
    event MaterialPriceSet(uint256 indexed materialId, uint256 price);
    event MaterialPurchased(address indexed buyer, uint256 indexed materialId, uint256 amount);
    event RecipeSet(bytes32 indexed recipeName);
    event Withdrawn(address indexed to, uint256 amount);

    error DuplicateMaterialIds();
    error FailedToSendETH();
    error InvalidItem();
    error InvalidRecipe();
    error InvalidRecipeName();
    error InvalidMaterial();
    error InsufficientBalance();
    error InsufficientMaterials();
    error InsufficientPayment();
    error MaxBatchExceeded();
    error MaxLevelReached();
    error NeedExactAmount();
    error NoActiveRecipeYet();
    error NoZeroAddress();
    error NoZeroAmount();
    error UseBuyCurrency();

    modifier isValidMaterial(uint256 materialId) {
        _isValidMaterial(materialId);
        _;
    }

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(
        address defaultAdmin,
        address pauser,
        address upgrader,
        address gameAdmin,
        string calldata initialURI,
        uint48 initialDelay
    ) external initializer {
        __ERC1155_init(initialURI);
        __ERC1155Pausable_init();
        __AccessControlDefaultAdminRules_init(initialDelay, defaultAdmin);

        _grantRole(PAUSER_ROLE, pauser);
        _grantRole(UPGRADER_ROLE, upgrader);
        _grantRole(GAME_ADMIN_ROLE, gameAdmin);

        materialPrice[RAW_ID] = RAW_PRICE;
        materialPrice[METAL_ID] = METAL_PRICE;
        materialPrice[ANIMAL_ID] = ANIMAL_PRICE;
        materialPrice[CHEMICAL_ID] = CHEMICAL_PRICE;
        materialPrice[ENHANCEMENT_ID] = ENHANCEMENT_PRICE;

        // Must be set here, not at declaration cus constructor runs on the implementation not proxy
        // thus proxy would read slot default (0 = UCT_ID) & corrupting UCT
        nextUniqueId = FIRST_UNIQUE_ID;
    }

    function _isValidMaterial(uint256 materialId) internal pure {
        if (materialId < RAW_ID || materialId > ENHANCEMENT_ID) revert InvalidMaterial();
    }

    /// GE-3: Currency Acquisition – fixed-price ETH sale buyCurrency(amount) mints fungible token ID 0 for ETH at fixed price per unit. Checks price match, not paused. ETH stays in contract. Emit CurrencyBought.
    function buyCurrency(uint256 amount) external payable {
        _buyCurrency(amount);
    }

    /// @dev Callers must send msg.value == amount * UCT_RATE exactly. No refund is issued.
    /// Contract callers that cannot receive ETH or that send inexact values will revert with NeedExactAmount.
    function _buyCurrency(uint256 amount) internal nonReentrant whenNotPaused {
        if (amount == 0) revert NoZeroAmount();
        if (msg.value != amount * UCT_RATE) revert NeedExactAmount();

        _mint(msg.sender, UCT_ID, amount, "");

        emit CurrencyBought(msg.sender, amount);
    }

    /// GE-6: Material Purchase – buyMaterial(id, amount) burns caller’s currency, mints materials. Checks not paused, valid material, enough currency. Emit MaterialPurchased.
    function buyMaterial(uint256 materialId, uint256 amount) external whenNotPaused isValidMaterial(materialId) {
        if (amount == 0) revert NoZeroAmount();
        uint256 price = materialPrice[materialId];
        if (price == 0) revert InvalidMaterial();
        uint256 totalPrice = price * amount;
        if (balanceOf(msg.sender, UCT_ID) < totalPrice) revert InsufficientPayment();

        _burn(msg.sender, UCT_ID, totalPrice);
        _mint(msg.sender, materialId, amount, "");

        emit MaterialPurchased(msg.sender, materialId, amount);
    }

    /// GE-8: Crafting Items – craft() burns recipe materials from caller, mints new unique ID with supply 1, increments nextUniqueId. Checks not paused, has materials, unique ID unused. Emit Crafted.
    function craft() external virtual whenNotPaused {
        if (activeRecipe == bytes32(0)) revert InvalidRecipe();

        Recipe memory recipe = _recipes[activeRecipe];
        _checkMaterials(msg.sender, recipe.materialIds, recipe.materialAmounts);
        _burnBatch(msg.sender, recipe.materialIds, recipe.materialAmounts);

        uint256 newItemId = nextUniqueId++;
        _mint(msg.sender, newItemId, 1, "");

        emit Crafted(msg.sender, newItemId, activeRecipe);
    }

    function _checkMaterials(address account, uint256[] memory materialIds, uint256[] memory amounts) internal view {
        uint256 length = materialIds.length;
        for (uint256 i = 0; i < length; ++i) {
            if (balanceOf(account, materialIds[i]) < amounts[i]) {
                revert InsufficientMaterials();
            }
        }
    }

    function enhanceItem(uint256 itemId) external whenNotPaused {
        if (itemId < FIRST_UNIQUE_ID) revert InvalidItem();
        if (balanceOf(msg.sender, ENHANCEMENT_ID) < 1) revert InsufficientMaterials();
        if (balanceOf(msg.sender, itemId) < 1) revert InsufficientMaterials();
        if (enhancementLevel[itemId] >= MAX_ENHANCEMENT_LEVEL) revert MaxLevelReached();

        _burn(msg.sender, ENHANCEMENT_ID, 1);
        uint256 itemLevel = enhancementLevel[itemId] + 1;
        enhancementLevel[itemId] = itemLevel;

        emit Enhanced(msg.sender, itemId, itemLevel);
    }

    function getActiveRecipe()
        external
        view
        returns (bytes32 recipeName, uint256[] memory materialIds, uint256[] memory materialAmounts)
    {
        if (activeRecipe == bytes32(0)) revert NoActiveRecipeYet();

        Recipe memory recipe = _recipes[activeRecipe];
        return (activeRecipe, recipe.materialIds, recipe.materialAmounts);
    }

    function getEnhancementLevel(uint256 itemId) external view returns (uint256) {
        return enhancementLevel[itemId];
    }

    receive() external payable {
        if (msg.value % UCT_RATE != 0) revert NeedExactAmount();
        uint256 amount = msg.value / UCT_RATE;
        _buyCurrency(amount);
    }

    fallback() external payable {
        revert UseBuyCurrency();
    }

    /// GE-4: Admin Withdrawals – withdraw(to, amount) lets admin pull ETH. Checks CEI pattern, not paused, non-zero address, enough balance. Uses nonReentrant. Emit Withdrawn.
    function withdraw(address payable to, uint256 amount) external onlyRole(DEFAULT_ADMIN_ROLE) nonReentrant {
        if (to == address(0)) revert NoZeroAddress();
        if (amount == 0) revert NoZeroAmount();
        if (address(this).balance < amount) revert InsufficientBalance();

        (bool ok,) = to.call{value: amount}("");
        if (!ok) revert FailedToSendETH();

        // Options for emit:
        // - CEI pattern on "E" (before call): Consensys, Trail of Bits; Logic: emit includes in event
        // - result-oriented (after call): Solidity-by-Example, Cyfrin, module 7 PR feedback. Logic: events should describe what happened, not what you intend to do
        // I choose the latter for clearer semantics, and to avoid emitting events when the transfer fails.
        emit Withdrawn(to, amount);
    }

    /// GE-5: Material Pricing & Storage – Maintain materialPrice[id] in currency units. Role-gated updates via setMaterialPrice. Emit MaterialPriceSet.
    function setMaterialPrice(uint256 materialId, uint256 price)
        external
        onlyRole(GAME_ADMIN_ROLE)
        isValidMaterial(materialId)
    {
        if (price == 0) revert NoZeroAmount();

        materialPrice[materialId] = price;

        emit MaterialPriceSet(materialId, price);
    }

    /// GE-7: Craft Recipes – Store active recipe mapping material IDs → required quantities. Role-gated setRecipe sets one active recipe. Emit RecipeSet.
    function craftRecipe(
        bytes32 recipeName,
        uint256[] calldata materialIds,
        uint256[] calldata amounts,
        bool activateRecipe
    ) external onlyRole(GAME_ADMIN_ROLE) {
        if (recipeName == bytes32(0)) revert InvalidRecipeName();
        if (materialIds.length != amounts.length) revert InvalidRecipe();
        if (materialIds.length == 0 || materialIds.length > MAX_BATCH) revert MaxBatchExceeded();

        uint256 length = materialIds.length;
        for (uint256 i = 0; i < length; ++i) {
            if (amounts[i] == 0) revert NoZeroAmount();
            uint256 materialId = materialIds[i];
            _isValidMaterial(materialId);
            for (uint256 j = i + 1; j < length; ++j) {
                if (materialId == materialIds[j]) revert DuplicateMaterialIds();
            }
        }

        _recipes[recipeName] = Recipe({materialIds: materialIds, materialAmounts: amounts});
        if (activateRecipe) _activateRecipe(recipeName);

        emit CraftRecipe(recipeName, materialIds, amounts);
    }

    function setRecipe(bytes32 recipeName) external onlyRole(GAME_ADMIN_ROLE) {
        _activateRecipe(recipeName);
    }

    function _activateRecipe(bytes32 recipeName) internal {
        if (_recipes[recipeName].materialIds.length == 0) revert InvalidRecipe();
        activeRecipe = recipeName;
        emit RecipeSet(recipeName);
    }

    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }

    function unpause() external onlyRole(PAUSER_ROLE) {
        _unpause();
    }

    function _authorizeUpgrade(address newImplementation) internal override onlyRole(UPGRADER_ROLE) {}

    // The following functions are overrides required by Solidity.
    function _update(address from, address to, uint256[] memory ids, uint256[] memory values)
        internal
        override(ERC1155Upgradeable, ERC1155PausableUpgradeable)
    {
        super._update(from, to, ids, values);
    }

    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(ERC1155Upgradeable, AccessControlDefaultAdminRulesUpgradeable)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }
}
