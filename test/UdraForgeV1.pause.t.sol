// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";

import {BaseTest} from "./BaseTest.t.sol";

contract PauseTest is BaseTest {
    function test_Pauser_CanPause() public {
        vm.prank(pauser);
        forge.pause();
        assertTrue(forge.paused());
    }

    function test_Pauser_CanUnpause() public {
        vm.prank(pauser);
        forge.pause();
        vm.prank(pauser);
        forge.unpause();
        assertFalse(forge.paused());
    }

    function test_Revert_NonPauser_CannotPause() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, PAUSER_ROLE)
        );
        forge.pause();
    }

    function test_Revert_NonPauser_CannotUnpause() public {
        vm.prank(pauser);
        forge.pause();
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, PAUSER_ROLE)
        );
        forge.unpause();
    }

    function test_Revert_NonUpgrader_CannotUpgrade() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, UPGRADER_ROLE)
        );
        forge.upgradeToAndCall(address(0), "");
    }
}
