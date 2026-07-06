// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Script, console2} from "forge-std/Script.sol";
import {Attack} from "../src/Ethernaut16.sol";

contract Ethernaut16Script is Script {
    Attack public attack;

    function setUp() public {}

    function run() public {
        uint256 deployerPk = vm.envUint("PRIVATE_KEY");

        vm.startBroadcast(deployerPk);

        attack = new Attack();

        vm.stopBroadcast();

        console2.log("Attack deployed at:", address(attack));
    }
}
