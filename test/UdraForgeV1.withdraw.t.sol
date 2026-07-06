// SPDX-License-Identifier: MIT
pragma solidity ^0.8.33;

import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";

import {BaseTest} from "./BaseTest.t.sol";
import {UdraForgeV1} from "../src/UdraForgeV1.sol";
import {EthRejecter} from "./helpers/EthRejecter.sol";

contract UdraForgeV1WithdrawTest is BaseTest {
    function setUp() public override {
        super.setUp();
        _fundUct(alice, 100);
    }

    function test_AdminWithdraws_TransfersEth() public {
        uint256 contractBal = address(forge).balance;
        uint256 adminBefore = admin.balance;
        vm.prank(admin);
        forge.withdraw(payable(admin), contractBal);
        assertEq(address(forge).balance, 0);
        assertEq(admin.balance, adminBefore + contractBal);
    }

    function test_Revert_ZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert(UdraForgeV1.NoZeroAddress.selector);
        forge.withdraw(payable(address(0)), 1);
    }

    function test_Revert_ZeroAmount() public {
        vm.prank(admin);
        vm.expectRevert(UdraForgeV1.NoZeroAmount.selector);
        forge.withdraw(payable(admin), 0);
    }

    function test_Revert_AmountExceedsBalance() public {
        uint256 contractBal = address(forge).balance;
        vm.prank(admin);
        vm.expectRevert(UdraForgeV1.InsufficientBalance.selector);
        forge.withdraw(payable(admin), contractBal + 1);
    }

    function test_Revert_NonAdmin() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, DEFAULT_ADMIN)
        );
        forge.withdraw(payable(alice), 1);
    }

    function test_AdminWithdraws_WhilePaused() public {
        vm.prank(pauser);
        forge.pause();
        uint256 contractBal = address(forge).balance;
        vm.prank(admin);
        forge.withdraw(payable(admin), contractBal);
        assertEq(address(forge).balance, 0);
    }

    function test_Revert_WithdrawToRejecter() public {
        EthRejecter rejecter = new EthRejecter();
        uint256 contractBal = address(forge).balance;
        vm.prank(admin);
        vm.expectRevert(UdraForgeV1.FailedToSendETH.selector);
        forge.withdraw(payable(address(rejecter)), contractBal);
    }
}
