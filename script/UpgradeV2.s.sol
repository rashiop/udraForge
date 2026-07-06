// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Script, console} from "forge-std/Script.sol";
import {Upgrades} from "openzeppelin-foundry-upgrades/Upgrades.sol";
import {UdraForgeV2} from "../src/UdraForgeV2.sol";

contract UpgradeV2 is Script {
    function run() external {
        address proxy = vm.envAddress("PROXY_ADDRESS");

        vm.startBroadcast();

        Upgrades.upgradeProxy(proxy, "UdraForgeV2.sol:UdraForgeV2", abi.encodeCall(UdraForgeV2.initializeV2, ()));

        vm.stopBroadcast();

        address impl = Upgrades.getImplementationAddress(proxy);
        console.log("Proxy:             ", proxy);
        console.log("New implementation:", impl);
    }
}
