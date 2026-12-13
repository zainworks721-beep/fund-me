// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {FundMe} from "../src/FundMe.sol";

contract RejectingOwner {
    receive() external payable {
        revert("Rejecting ETH");
    }
}

contract ReentrantOwner {
    FundMe public target;
    bool public attemptedReentry;

    constructor(FundMe _target) {
        target = _target;
    }

    function executeWithdraw() external {
        target.withdraw();
    }

    receive() external payable {
        if (!attemptedReentry) {
            attemptedReentry = true;
            target.withdraw();
        }
    }
}

contract FundMeTest is Test {
    FundMe public fundMe;

    address public owner = makeAddr("owner");
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");

    function setUp() public {
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);

        vm.prank(owner);
        fundMe = new FundMe();
    }

    function test_UserCanContributeETH() public {
        vm.expectEmit(true, false, false, true);
        emit FundMe.Funded(alice, 1 ether);

        vm.prank(alice);
        fundMe.fund{value: 1 ether}();

        assertEq(fundMe.contributions(alice), 1 ether);
        assertEq(fundMe.getContribution(alice), 1 ether);
        assertEq(address(fundMe).balance, 1 ether);
    }

    function test_MultipleUsersContributionsRecordedCorrectly() public {
        vm.prank(alice);
        fundMe.fund{value: 1.5 ether}();

        vm.prank(bob);
        fundMe.fund{value: 2.5 ether}();

        vm.prank(alice);
        fundMe.fund{value: 0.5 ether}();

        assertEq(fundMe.contributions(alice), 2 ether);
        assertEq(fundMe.contributions(bob), 2.5 ether);
    }

    function test_TotalContributionsAreCorrect() public {
        vm.prank(alice);
        fundMe.fund{value: 1 ether}();

        vm.prank(bob);
        fundMe.fund{value: 3 ether}();

        assertEq(fundMe.totalContributions(), 4 ether);
        assertEq(address(fundMe).balance, 4 ether);
    }

    function test_ZeroContributionReverts() public {
        vm.prank(alice);
        vm.expectRevert(FundMe.ZeroContribution.selector);
        fundMe.fund{value: 0}();
    }

    function test_NonOwnerCannotWithdraw() public {
        vm.prank(alice);
        fundMe.fund{value: 1 ether}();

        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, alice));
        fundMe.withdraw();
    }

    function test_OwnerCanWithdrawAllFundsAndPreservesAccounting() public {
        vm.prank(alice);
        fundMe.fund{value: 2 ether}();

        vm.prank(bob);
        fundMe.fund{value: 3 ether}();

        uint256 ownerBalanceBefore = owner.balance;

        vm.expectEmit(true, false, false, true);
        emit FundMe.Withdrawn(owner, 5 ether);

        vm.prank(owner);
        fundMe.withdraw();

        assertEq(owner.balance, ownerBalanceBefore + 5 ether);
        assertEq(address(fundMe).balance, 0);
        // Historical accounting must remain intact after withdrawal.
        assertEq(fundMe.contributions(alice), 2 ether);
        assertEq(fundMe.contributions(bob), 3 ether);
        assertEq(fundMe.totalContributions(), 5 ether);
    }

    function test_ContractBalanceUpdatesCorrectly() public {
        assertEq(address(fundMe).balance, 0);

        vm.prank(alice);
        fundMe.fund{value: 1.25 ether}();
        assertEq(address(fundMe).balance, 1.25 ether);

        vm.prank(bob);
        fundMe.fund{value: 0.75 ether}();
        assertEq(address(fundMe).balance, 2 ether);

        vm.prank(owner);
        fundMe.withdraw();
        assertEq(address(fundMe).balance, 0);
    }

    function test_FailedWithdrawalsRevertSafely_NoFunds() public {
        vm.prank(owner);
        vm.expectRevert(FundMe.NoFundsToWithdraw.selector);
        fundMe.withdraw();
    }

    function test_FailedWithdrawalsRevertSafely_RejectingRecipient() public {
        RejectingOwner rejectingOwner = new RejectingOwner();

        vm.prank(owner);
        fundMe.transferOwnership(address(rejectingOwner));

        vm.prank(alice);
        fundMe.fund{value: 1 ether}();

        vm.prank(address(rejectingOwner));
        vm.expectRevert(FundMe.WithdrawalFailed.selector);
        fundMe.withdraw();

        // Funds remain safely in contract on failed transfer.
        assertEq(address(fundMe).balance, 1 ether);
    }

    function test_ReentrancyAttackRevertsSafely() public {
        ReentrantOwner reentrantOwner = new ReentrantOwner(fundMe);

        vm.prank(owner);
        fundMe.transferOwnership(address(reentrantOwner));

        vm.prank(alice);
        fundMe.fund{value: 2 ether}();

        // Reentrant second call fails ReentrancyGuard, causing outer call{value} to return false.
        vm.expectRevert(FundMe.WithdrawalFailed.selector);
        reentrantOwner.executeWithdraw();

        assertEq(address(fundMe).balance, 2 ether);
    }
}
