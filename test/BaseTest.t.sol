// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Test} from "forge-std/Test.sol";
import {Upgrades} from "openzeppelin-foundry-upgrades/Upgrades.sol";

import {UdraForgeV1} from "../src/UdraForgeV1.sol";
import {UdraForgeV2} from "../src/UdraForgeV2.sol";

abstract contract BaseTest is Test {
    string internal constant TOKEN_URI = "ipfs://QmR958kuaMyUsnncdKVU7qFpgcKQp9YmMZnCLiXe5yMwsm/{id}.json";
    uint48 internal constant ADMIN_DELAY = 0;

    // tokens / materials
    uint256 internal constant UCT_ID = 0;
    uint256 internal constant RAW_ID = 1;
    uint256 internal constant METAL_ID = 2;
    uint256 internal constant ANIMAL_ID = 3;
    uint256 internal constant CHEMICAL_ID = 4;
    uint256 internal constant ENHANCEMENT_ID = 5;
    uint256 internal constant FIRST_UNIQUE_ID = 6;

    // prices / limits
    uint256 internal constant UCT_RATE = 1 gwei;
    uint256 internal constant RAW_PRICE = 10;
    uint256 internal constant METAL_PRICE = 20;
    uint256 internal constant ANIMAL_PRICE = 15;
    uint256 internal constant CHEMICAL_PRICE = 25;
    uint256 internal constant ENHANCEMENT_PRICE = 50;
    uint256 internal constant MAX_BATCH = 10;
    uint256 internal constant MAX_ENHANCE_LEVEL = 99;

    // roles
    bytes32 internal constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 internal constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");
    bytes32 internal constant GAME_ADMIN_ROLE = keccak256("GAME_ADMIN_ROLE");
    bytes32 internal constant DEFAULT_ADMIN = bytes32(0);

    // recipes
    bytes32 internal constant IRON_SWORD = keccak256("IRON_SWORD");
    uint256 internal constant IRON_SWORD_RAW_AMOUNT = 2;
    uint256 internal constant IRON_SWORD_METAL_AMOUNT = 3;

    // addresses
    address internal admin = makeAddr("admin");
    address internal pauser = makeAddr("pauser");
    address internal upgrader = makeAddr("upgrader");
    address internal gameAdmin = makeAddr("gameAdmin");
    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");

    // contracts
    UdraForgeV1 internal forge;
    address payable internal proxy;

    function setUp() public virtual {
        proxy = payable(_deployV1());
        forge = UdraForgeV1(proxy);
    }

    function _deployV1() internal returns (address payable proxyAddr) {
        bytes memory initData =
            abi.encodeCall(UdraForgeV1.initialize, (admin, pauser, upgrader, gameAdmin, TOKEN_URI, ADMIN_DELAY));
        proxyAddr = payable(Upgrades.deployUUPSProxy("UdraForgeV1.sol:UdraForgeV1", initData));
    }

    function _upgradeToV2() internal returns (UdraForgeV2 forgeV2) {
        vm.startPrank(upgrader);
        Upgrades.upgradeProxy(proxy, "UdraForgeV2.sol:UdraForgeV2", abi.encodeCall(UdraForgeV2.initializeV2, ()));
        vm.stopPrank();
        forgeV2 = UdraForgeV2(proxy);
    }

    function _setupIronSword() internal {
        uint256[] memory ids = new uint256[](2);
        uint256[] memory amounts = new uint256[](2);
        ids[0] = RAW_ID;
        ids[1] = METAL_ID;
        amounts[0] = IRON_SWORD_RAW_AMOUNT;
        amounts[1] = IRON_SWORD_METAL_AMOUNT;
        vm.prank(gameAdmin);
        forge.craftRecipe(IRON_SWORD, ids, amounts, true);
    }

    function _fundUct(address user, uint256 uct) internal {
        uint256 eth = uct * UCT_RATE;
        vm.deal(user, eth);
        vm.prank(user);
        forge.buyCurrency{value: eth}(uct);
    }

    function _buyMaterialsForCraft(address user) internal {
        uint256 total = RAW_PRICE * IRON_SWORD_RAW_AMOUNT + METAL_PRICE * IRON_SWORD_METAL_AMOUNT;
        _fundUct(user, total);
        vm.startPrank(user);
        forge.buyMaterial(RAW_ID, IRON_SWORD_RAW_AMOUNT);
        forge.buyMaterial(METAL_ID, IRON_SWORD_METAL_AMOUNT);
        vm.stopPrank();
    }

    function _craftItem(address user) internal returns (uint256 itemId) {
        itemId = forge.nextUniqueId();
        _buyMaterialsForCraft(user);
        vm.prank(user);
        forge.craft();
    }

    function _buyEnhancement(address user, uint256 amount) internal {
        _fundUct(user, ENHANCEMENT_PRICE * amount);
        vm.prank(user);
        forge.buyMaterial(ENHANCEMENT_ID, amount);
    }
}
