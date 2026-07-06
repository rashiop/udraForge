# UdraForge

Upgradeable ERC-1155 game economy for the UdraUniverse. Manages currency, materials, crafting, and item enhancement — all on-chain. Deployed on Sepolia.

## Overview

UdraForge is a UUPS-proxy ERC-1155 contract where players buy in-game currency (UCT) with ETH, use it to purchase materials, and burn materials to craft unique items. V2 adds batch purchasing, probabilistic crafting difficulty, and batch enhancement.

### Token Model

| ID | Token | Type | Description |
|----|-------|------|-------------|
| 0 | UCT (UdraCurrencyToken) | Fungible | In-game currency — 1 gwei per unit |
| 1 | Raw | Fungible | Crafting material |
| 2 | Metal | Fungible | Crafting material |
| 3 | Animal | Fungible | Crafting material |
| 4 | Chemical | Fungible | Crafting material |
| 5 | Enhancement | Fungible | Consumed to enhance crafted items |
| 6+ | Crafted Items | Non-fungible (supply 1) | Unique items minted via crafting |

### Economy Flow

```
ETH → buyCurrency → UCT → buyMaterial → Materials → craft → Unique Item → enhanceItem
```

---

## Architecture

### Technologies

| Category | Technology |
|----------|------------|
| Language | Solidity ^0.8.33 |
| Framework | Foundry |
| Libraries | OpenZeppelin Contracts Upgradeable ^5.x |
| Proxy | UUPS (ERC-1967) |
| Testnet | Sepolia |

### Key Design Choices

- **UUPS single proxy** — V2 inherits V1; no code duplication; V1 bug fixes propagate automatically
- **`receive()` auto-converts ETH** — sending ETH directly mints UCT; sub-gwei dust reverts
- **Fixed-price currency** — 1 gwei per UCT; overpayment refunded; ETH held in contract, withdrawn by admin
- **Append-only storage** — V1 slots are frozen; V2 adds `recipeDifficulty` mapping at the next slot
- **`ReentrancyGuardTransient`** — EIP-1153 TSTORE/TLOAD on ETH flows; no storage slots consumed

### Project Structure

```
src/
├── UdraForgeV1.sol              # V1 implementation — currency, materials, craft, enhance, withdraw
└── UdraForgeV2.sol              # V2 — inherits V1, adds batch purchase, craft difficulty, batch enhance

script/
├── DeployV1.s.sol               # Deploy proxy + V1 implementation
└── UpgradeV2.s.sol              # Upgrade proxy to V2
plan/
├── PRD.md                       # Full product requirements
├── test.md                      # Test strategy
├── deploy.md                    # Deployment runbook
test/
├── BaseTest.t.sol               # Shared fixture — all constants, helpers
├── helpers/
│   ├── EthRejecter.sol          # Rejects ETH — tests failed refund path
│   ├── EthReentrant.sol         # Reentrancy attacker contracts (V1 + V2)
│   ├── ForgeV1Handler.sol       # Invariant handler for V1
│   └── ForgeV2Handler.sol       # Invariant handler for V2
├── UdraForgeV1.t.sol            # Initialize tests
├── UdraForgeV1.buyCurrency.t.sol
├── UdraForgeV1.buyMaterial.t.sol
├── UdraForgeV1.craftItem.t.sol
├── UdraForgeV1.craftRecipe.t.sol
├── UdraForgeV1.enhanceItem.t.sol
├── UdraForgeV1.withdraw.t.sol
├── UdraForgeV1.setMaterialPrice.t.sol
├── UdraForgeV1.pause.t.sol
├── UdraForgeV1.reentrancy.t.sol
├── UdraForgeV1.fuzz.t.sol
├── UdraForgeV1.invariant.t.sol
├── UdraForgeV2.upgrade.t.sol
├── UdraForgeV2.buyMaterialsBatch.t.sol
├── UdraForgeV2.craft.t.sol
├── UdraForgeV2.enhanceBatch.t.sol
├── UdraForgeV2.setRecipeDifficulty.t.sol
├── UdraForgeV2.reentrancy.t.sol
├── UdraForgeV2.fuzz.t.sol
└── UdraForgeV2.invariant.t.sol
```

---

## Contracts

### UdraForgeV1.sol

#### `initialize` Parameters

| Parameter | Type | Description |
|-----------|------|-------------|
| `admin` | `address` | `DEFAULT_ADMIN_ROLE` — withdraw, manage roles |
| `pauser` | `address` | `PAUSER_ROLE` — pause/unpause |
| `upgrader` | `address` | `UPGRADER_ROLE` — authorize upgrade |
| `gameAdmin` | `address` | `GAME_ADMIN_ROLE` — manage recipes and prices |
| `tokenUri` | `string` | ERC-1155 metadata URI (supports `{id}` substitution) |
| `adminTransferDelay` | `uint48` | Delay before `DEFAULT_ADMIN_ROLE` transfer completes |

#### Roles

| Role | Permissions |
|------|-------------|
| `DEFAULT_ADMIN_ROLE` | `withdraw`, manage roles, two-step transfer with configurable delay |
| `PAUSER_ROLE` | `pause`, `unpause` |
| `UPGRADER_ROLE` | `_authorizeUpgrade` |
| `GAME_ADMIN_ROLE` | `craftRecipe`, `setRecipe`, `setMaterialPrice`, `setRecipeDifficulty` (V2) |

#### User Functions

| Function | Modifiers | Description |
|----------|-----------|-------------|
| `buyCurrency(uint256 amount)` | `nonReentrant`, `whenNotPaused` | Send ETH at 1 gwei/UCT; excess refunded |
| `buyMaterial(uint256 id, uint256 amount)` | `whenNotPaused` | Burn UCT, mint material |
| `craft()` | `whenNotPaused` | Burn recipe materials, mint unique item |
| `enhanceItem(uint256 itemId)` | `whenNotPaused` | Burn 1 enhancement, increment item level |
| `receive()` | — | Auto-converts ETH to UCT |
| `fallback()` | — | Reverts with `UseBuyCurrency` |

#### Admin Functions

| Function | Access | Description |
|----------|--------|-------------|
| `withdraw(address to, uint256 amount)` | `DEFAULT_ADMIN_ROLE`, `nonReentrant` | Pull ETH from contract |
| `craftRecipe(bytes32 name, uint256[] ids, uint256[] amounts, bool activate)` | `GAME_ADMIN_ROLE` | Define and optionally activate a recipe |
| `setRecipe(bytes32 name)` | `GAME_ADMIN_ROLE` | Switch active recipe |
| `setMaterialPrice(uint256 id, uint256 price)` | `GAME_ADMIN_ROLE` | Update material price in UCT |
| `pause()` / `unpause()` | `PAUSER_ROLE` | Block/restore user functions |

#### Events

```solidity
event CurrencyBought(address indexed buyer, uint256 amount);
event MaterialPurchased(address indexed buyer, uint256 indexed materialId, uint256 amount);
event Crafted(address indexed crafter, uint256 indexed itemId, bytes32 indexed recipeName);
event Enhanced(address indexed enhancer, uint256 indexed itemId, uint256 newLevel);
event Withdrawn(address indexed to, uint256 amount);
event MaterialPriceSet(uint256 indexed materialId, uint256 price);
event CraftRecipe(bytes32 indexed recipeName, uint256[] materialIds, uint256[] materialAmounts);
event RecipeSet(bytes32 indexed recipeName);
```

#### Custom Errors

```solidity
error InsufficientPayment();
error InvalidMaterial();
error InsufficientMaterials();
error InvalidRecipe();
error InvalidRecipeName();
error InvalidItem();
error MaxLevelReached();
error MaxBatchExceeded();
error NoZeroAddress();
error NoZeroAmount();
error InsufficientBalance();
error FailedToSendETH();
error UseBuyCurrency();
error DuplicateMaterialIds();
```

---

### UdraForgeV2.sol

Inherits all V1 functionality. Adds probabilistic crafting, batch operations, and per-recipe difficulty.

#### V2-only Functions

| Function | Access | Description |
|----------|--------|-------------|
| `buyMaterialsBatch(uint256[] ids, uint256[] amounts)` | `whenNotPaused` | Single UCT burn for multiple materials (GE-10) |
| `craft()` | `whenNotPaused` | Overrides V1 — adds difficulty roll; materials burned on failure |
| `craftBatch(uint256 attempts)` | `whenNotPaused` | Batch craft — burns all materials upfront, rolls per attempt |
| `enhanceBatch(uint256[] itemIds)` | `whenNotPaused` | Batch enhance — single enhancement burn per item |
| `setRecipeDifficulty(bytes32 recipe, Difficulty level)` | `GAME_ADMIN_ROLE` | Set crafting difficulty for a recipe |

#### Difficulty Enum

| Value | Name | Success Rate |
|-------|------|-------------|
| 0 | `EASY` | 100% (default) |
| 1 | `MEDIUM` | 100% |
| 2 | `HARD` | 50% |
| 3 | `GOD_LIKE` | 25% |

Difficulty defaults to `EASY` for all V1 recipes — no migration needed.

#### V2 Annotations

```solidity
/// @custom:oz-upgrades-from UdraForgeV1          // diff storage layout against V1
/// @custom:oz-upgrades-unsafe-allow missing-initializer  // parent inits already called in V1
```

#### V2 Events

```solidity
event CraftFailed(address indexed crafter, bytes32 indexed recipeKey, Difficulty difficulty);
event EnhancedBatch(address indexed enhancer, uint256[] itemIds, uint256[] newLevels);
event MaterialsBatchPurchased(address indexed buyer, uint256[] materialIds, uint256[] amounts, uint256 totalCost);
event RecipeDifficultySet(bytes32 indexed recipeKey, Difficulty level);
```

---

## Storage Layout

```
// V1 (frozen — never modify)
Slot X:    uint256                        nextUniqueId
Slot X+1:  bytes32                        activeRecipe
Slot X+2:  mapping(uint256 => uint256)    enhancementLevel
Slot X+3:  mapping(uint256 => uint256)    materialPrice
Slot X+4:  mapping(bytes32 => Recipe)     _recipes

// V2 (appended — never insert before X+5)
Slot X+5:  mapping(bytes32 => Difficulty) recipeDifficulty
```

---

## Deployment

### Environment Variables

```bash
PRIVATE_KEY=0x...
ETHERSCAN_API_KEY=...
SEPOLIA_RPC_URL=https://...
TOKEN_URI=https://metadata.example.com/{id}.json
ADMIN_DELAY=0
PROXY_ADDRESS=   # set after V1 deploys, required for UpgradeV2
```

### Deploy V1

```bash
forge clean && forge build
forge script script/DeployV1.s.sol:DeployV1 \
  --rpc-url $SEPOLIA_RPC_URL \
  --private-key $PRIVATE_KEY \
  --broadcast --verify \
  --etherscan-api-key $ETHERSCAN_API_KEY -vvvv
```

### Upgrade to V2

```bash
forge clean && forge build
forge script script/UpgradeV2.s.sol:UpgradeV2 \
  --rpc-url $SEPOLIA_RPC_URL \
  --private-key $PRIVATE_KEY \
  --broadcast --verify \
  --etherscan-api-key $ETHERSCAN_API_KEY -vvvv
```

> `forge clean && forge build` is required before the upgrade script. OZ's storage-layout validator reads build-info and rejects incremental builds.

### Deployed Addresses (Sepolia)

Deployer: `0x405A10A6c4b207946d81a541DAdc76586719390d`

| Contract | Address |
|----------|---------|
| Proxy (ERC-1967) | [0xB03c78d1d8A92cF5e033221205eCd4EBEc63F34F](https://sepolia.etherscan.io/address/0xB03c78d1d8A92cF5e033221205eCd4EBEc63F34F) |
| UdraForgeV1 (impl) | [0xf2b5c9010c009df80297b47c8c20098287fb3b40](https://sepolia.etherscan.io/address/0xf2b5c9010c009df80297b47c8c20098287fb3b40) |
| UdraForgeV2 (impl) | [0xee9fdb85abfd20506d61daaf456fbaf6fe539d8f](https://sepolia.etherscan.io/address/0xee9fdb85abfd20506d61daaf456fbaf6fe539d8f) |

---

## Testing

### Run Tests

```bash
# Full clean run (required when upgrade tests are present)
forge clean && forge build && forge test -vvv

# Specific contract
forge test --match-contract UdraForgeV1BuyCurrencyTest -vvv

# Fuzz tests
forge test --match-contract UdraForgeV1FuzzTest -vvv
```

### Test Coverage

#### V1

| File | Tests | Focus |
|------|-------|-------|
| `UdraForgeV1.t.sol` | 2 | Initialize — roles, nextUniqueId, prices, double-init revert |
| `UdraForgeV1.buyCurrency.t.sol` | 7 | Exact pay, overpay refund, underpay revert, receive(), fallback(), pause |
| `UdraForgeV1.buyMaterial.t.sol` | 5 | Burns UCT, mints material, invalid IDs, insufficient UCT, pause |
| `UdraForgeV1.craftItem.t.sol` | 5 | Mints unique ID, sequential IDs, no recipe, no materials, pause |
| `UdraForgeV1.craftRecipe.t.sol` | 9 | All validation paths, duplicate IDs, max batch, admin access |
| `UdraForgeV1.enhanceItem.t.sol` | 6 | Level increment, invalid item, not owner, no material, max level (vm.store), pause |
| `UdraForgeV1.withdraw.t.sol` | 7 | Happy path, zero address, zero amount, insufficient balance, non-admin, ETH rejecter, works while paused |
| `UdraForgeV1.setMaterialPrice.t.sol` | 5 | Updates price, zero price revert, invalid material, non-admin, works while paused |
| `UdraForgeV1.pause.t.sol` | 5 | Pause/unpause, non-pauser revert, admin config unaffected |
| `UdraForgeV1.reentrancy.t.sol` | 1 | `EthReentrantV1` attacker blocked by `ReentrancyGuardTransient` |
| `UdraForgeV1.fuzz.t.sol` | 5 | buyCurrency mint + refund, buyMaterial UCT burn, setMaterialPrice, craft ID increment |
| `UdraForgeV1.invariant.t.sol` | 3 | nextUniqueId ≥ FIRST_UNIQUE_ID, contract holds no UCT, enhancement level ≤ cap |

**V1 subtotal: 60 tests**

#### V2

| File | Tests | Focus |
|------|-------|-------|
| `UdraForgeV2.upgrade.t.sol` | 6 | State persistence after upgrade — nextUniqueId, recipe, prices, levels, balances, V1 functions still work, role gate on upgradeToAndCall |
| `UdraForgeV2.buyMaterialsBatch.t.sol` | 11 | Single UCT burn, multi-material mint, all 5 types, duplicate IDs revert, length mismatch, empty array, zero amount, invalid IDs, insufficient UCT, paused |
| `UdraForgeV2.craft.t.sol` | 10 | EASY/MEDIUM always mint, HARD failure emits CraftFailed + burns materials, paused, craftBatch all-succeed, materials burned upfront, zero attempts, exceeds max, insufficient materials, paused, no recipe |
| `UdraForgeV2.enhanceBatch.t.sol` | 9 | Multi-item increment, single item, exact burn count, empty array, exceeds max, invalid item ID, not owner, max level (vm.store), duplicate IDs, paused |
| `UdraForgeV2.setRecipeDifficulty.t.sol` | 5 | Default EASY, stores difficulty, emits event, non-existent recipe revert, non-game-admin revert, works while paused |
| `UdraForgeV2.reentrancy.t.sol` | 1 | `EthReentrantV2` blocked after upgrade — confirms guard survives the proxy upgrade |
| `UdraForgeV2.fuzz.t.sol` | 5 | buyMaterialsBatch single + two materials, craftBatch EASY always mints all, enhanceBatch increments all, setRecipeDifficulty stores any valid value |
| `UdraForgeV2.invariant.t.sol` | 3 | nextUniqueId ≥ FIRST_UNIQUE_ID, contract holds no UCT, enhancement level ≤ cap |

**V2 subtotal: 49 tests**

**Total: 109 tests** (+ fuzz runs × 256 each)

### Notable Test Details

- **`test_EnhanceItem_Revert_MaxLevelReached`** — uses `vm.store` to write `enhancementLevel` directly to proxy storage at the correct mapping slot, bypassing the 99-iteration loop
- **`testFuzz_BuyCurrency_Overpayment_RefundsExcess`** — fuzzes both `amount` and `extraGwei`; verifies `alice.balance == extra` after every call
- **`test_BuyCurrency_ReentrantBlocked`** — `EthReentrantV1` calls `buyCurrency` from its `receive()`; `ReentrancyGuardTransient` reverts the re-entry
- **`test_CraftV2_Hard_Failure_MaterialsBurned_EmitsCraftFailed`** — uses `vm.prevrandao` to force a failing roll; asserts materials are gone and `nextUniqueId` unchanged

---

## Security

| Feature | Implementation |
|---------|----------------|
| Reentrancy | `ReentrancyGuardTransient` (TSTORE/TLOAD) on `buyCurrency` and `withdraw` |
| Checks-effects-interactions | UCT mint before refund in `_buyCurrency`; materials burned before mint in `craft` |
| No `tx.origin` | All access control via `msg.sender` and AccessControl roles |
| Role separation | `GAME_ADMIN_ROLE` cannot withdraw; `DEFAULT_ADMIN_ROLE` cannot set recipes |
| Admin transfer delay | `AccessControlDefaultAdminRules` — configurable delay on admin role transfer |
| Upgrade authorization | `UPGRADER_ROLE` gates `_authorizeUpgrade`; in production held by multisig |
| Storage safety | `@custom:oz-upgrades-from` annotation on V2 — OZ validator diffs layouts before every upgrade tx |
| Pause protection | All user-facing functions gated by `whenNotPaused`; admin config is not |
| Batch limits | `MAX_BATCH = 10` on all array inputs — no unbounded loops |
