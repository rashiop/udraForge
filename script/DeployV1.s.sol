// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {Script, console} from "forge-std/Script.sol";
import {Upgrades} from "openzeppelin-foundry-upgrades/Upgrades.sol";

import {UdraForgeV1} from "../src/UdraForgeV1.sol";

contract DeployV1 is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        string memory tokenURI = vm.envString("TOKEN_URI");
        uint48 adminDelay = uint48(vm.envUint("ADMIN_DELAY"));

        vm.startBroadcast();

        bytes memory initData =
            abi.encodeCall(UdraForgeV1.initialize, (deployer, deployer, deployer, deployer, tokenURI, adminDelay));

        address proxy = Upgrades.deployUUPSProxy("UdraForgeV1.sol:UdraForgeV1", initData);

        vm.stopBroadcast();

        address impl = Upgrades.getImplementationAddress(proxy);
        console.log("Proxy:         ", proxy);
        console.log("Implementation:", impl);
    }
}
