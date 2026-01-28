// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {PaymentSplitter} from "../src/PaymentSplitter.sol";

contract PaymentSplitterTest is Test {
    PaymentSplitter public splitter;

    address payee1 = makeAddr("payee1");
    address payee2 = makeAddr("payee2");
    address payee3 = makeAddr("payee3");
    address sender = makeAddr("sender");

    function setUp() public {
        address[] memory payees = new address[](3);
        payees[0] = payee1;
        payees[1] = payee2;
        payees[2] = payee3;

        uint256[] memory shares = new uint256[](3);
        shares[0] = 50; // 50%
        shares[1] = 30; // 30%
        shares[2] = 20; // 20%

        splitter = new PaymentSplitter(payees, shares);
        vm.deal(sender, 100 ether);
    }

    /*//////////////////////////////////////////////////////////////
                          CONSTRUCTOR TESTS
    //////////////////////////////////////////////////////////////*/

    function test_ConstructorSetsPayeesAndShares() public view {
        assertEq(splitter.totalShares(), 100);
        assertEq(splitter.payeeCount(), 3);
        assertEq(splitter.shares(payee1), 50);
        assertEq(splitter.shares(payee2), 30);
        assertEq(splitter.shares(payee3), 20);
        assertEq(splitter.payee(0), payee1);
        assertEq(splitter.payee(1), payee2);
        assertEq(splitter.payee(2), payee3);
    }

    function test_RevertWhen_NoPayees() public {
        address[] memory emptyPayees = new address[](0);
        uint256[] memory emptyShares = new uint256[](0);

        vm.expectRevert(PaymentSplitter.NoPayees.selector);
        new PaymentSplitter(emptyPayees, emptyShares);
    }

    function test_RevertWhen_ArrayLengthMismatch() public {
        address[] memory payees = new address[](2);
        payees[0] = payee1;
        payees[1] = payee2;

        uint256[] memory shares = new uint256[](1);
        shares[0] = 50;

        vm.expectRevert(PaymentSplitter.ArrayLengthMismatch.selector);
        new PaymentSplitter(payees, shares);
    }

    function test_RevertWhen_DuplicatePayee() public {
        address[] memory payees = new address[](2);
        payees[0] = payee1;
        payees[1] = payee1;

        uint256[] memory shares = new uint256[](2);
        shares[0] = 50;
        shares[1] = 50;

        vm.expectRevert(abi.encodeWithSelector(PaymentSplitter.PayeeAlreadyExists.selector, payee1));
        new PaymentSplitter(payees, shares);
    }

    function test_RevertWhen_ZeroAddressPayee() public {
        address[] memory payees = new address[](1);
        payees[0] = address(0);

        uint256[] memory shares = new uint256[](1);
        shares[0] = 50;

        vm.expectRevert(abi.encodeWithSelector(PaymentSplitter.InvalidPayee.selector, address(0)));
        new PaymentSplitter(payees, shares);
    }

    function test_RevertWhen_ZeroShares() public {
        address[] memory payees = new address[](1);
        payees[0] = payee1;

        uint256[] memory shares = new uint256[](1);
        shares[0] = 0;

        vm.expectRevert(PaymentSplitter.InvalidShares.selector);
        new PaymentSplitter(payees, shares);
    }

    /*//////////////////////////////////////////////////////////////
                           RECEIVE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_ReceiveETH() public {
        vm.prank(sender);
        (bool success, ) = address(splitter).call{value: 10 ether}("");
        assertTrue(success);
        assertEq(address(splitter).balance, 10 ether);
    }

    function test_EmitsPaymentReceived() public {
        vm.expectEmit(true, false, false, true);
        emit PaymentSplitter.PaymentReceived(sender, 10 ether);

        vm.prank(sender);
        (bool success, ) = address(splitter).call{value: 10 ether}("");
        assertTrue(success);
    }

    /*//////////////////////////////////////////////////////////////
                           PENDING TESTS
    //////////////////////////////////////////////////////////////*/

    function test_PendingReturnsCorrectAmount() public {
        vm.prank(sender);
        (bool success, ) = address(splitter).call{value: 10 ether}("");
        assertTrue(success);

        assertEq(splitter.pending(payee1), 5 ether); // 50%
        assertEq(splitter.pending(payee2), 3 ether); // 30%
        assertEq(splitter.pending(payee3), 2 ether); // 20%
    }

    function test_PendingReturnsZeroForNonPayee() public {
        vm.prank(sender);
        (bool success, ) = address(splitter).call{value: 10 ether}("");
        assertTrue(success);

        assertEq(splitter.pending(sender), 0);
    }

    /*//////////////////////////////////////////////////////////////
                           RELEASE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_ReleasePayment() public {
        vm.prank(sender);
        (bool success, ) = address(splitter).call{value: 10 ether}("");
        assertTrue(success);

        uint256 balanceBefore = payee1.balance;
        splitter.release(payable(payee1));
        uint256 balanceAfter = payee1.balance;

        assertEq(balanceAfter - balanceBefore, 5 ether);
        assertEq(splitter.released(payee1), 5 ether);
        assertEq(splitter.totalReleased(), 5 ether);
    }

    function test_EmitsPaymentReleased() public {
        vm.prank(sender);
        (bool success, ) = address(splitter).call{value: 10 ether}("");
        assertTrue(success);

        vm.expectEmit(true, false, false, true);
        emit PaymentSplitter.PaymentReleased(payee1, 5 ether);

        splitter.release(payable(payee1));
    }

    function test_RevertWhen_ReleaseInvalidPayee() public {
        vm.prank(sender);
        (bool success, ) = address(splitter).call{value: 10 ether}("");
        assertTrue(success);

        vm.expectRevert(abi.encodeWithSelector(PaymentSplitter.InvalidPayee.selector, sender));
        splitter.release(payable(sender));
    }

    function test_RevertWhen_NoPaymentDue() public {
        // Don't send any ETH
        vm.expectRevert(abi.encodeWithSelector(PaymentSplitter.NoPaymentDue.selector, payee1));
        splitter.release(payable(payee1));
    }

    function test_MultiplePayments() public {
        // First payment
        vm.prank(sender);
        (bool success, ) = address(splitter).call{value: 10 ether}("");
        assertTrue(success);

        splitter.release(payable(payee1));
        assertEq(payee1.balance, 5 ether);

        // Second payment
        vm.prank(sender);
        (success, ) = address(splitter).call{value: 10 ether}("");
        assertTrue(success);

        splitter.release(payable(payee1));
        assertEq(payee1.balance, 10 ether); // 5 + 5

        // Payee2 can still claim both payments worth
        splitter.release(payable(payee2));
        assertEq(payee2.balance, 6 ether); // 30% of 20 ETH total
    }

    /*//////////////////////////////////////////////////////////////
                        RELEASE ALL TESTS
    //////////////////////////////////////////////////////////////*/

    function test_ReleaseAll() public {
        vm.prank(sender);
        (bool success, ) = address(splitter).call{value: 10 ether}("");
        assertTrue(success);

        splitter.releaseAll();

        assertEq(payee1.balance, 5 ether);
        assertEq(payee2.balance, 3 ether);
        assertEq(payee3.balance, 2 ether);
        assertEq(address(splitter).balance, 0);
    }

    function test_ReleaseAllPartial() public {
        vm.prank(sender);
        (bool success, ) = address(splitter).call{value: 10 ether}("");
        assertTrue(success);

        // Release payee1 first
        splitter.release(payable(payee1));
        assertEq(payee1.balance, 5 ether);

        // releaseAll should only release to remaining payees
        splitter.releaseAll();
        assertEq(payee1.balance, 5 ether); // unchanged
        assertEq(payee2.balance, 3 ether);
        assertEq(payee3.balance, 2 ether);
    }

    /*//////////////////////////////////////////////////////////////
                            FUZZ TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_CorrectSplit(uint256 amount) public {
        amount = bound(amount, 1 ether, 100 ether);

        vm.deal(sender, amount);
        vm.prank(sender);
        (bool success, ) = address(splitter).call{value: amount}("");
        assertTrue(success);

        uint256 expectedPayee1 = (amount * 50) / 100;
        uint256 expectedPayee2 = (amount * 30) / 100;
        uint256 expectedPayee3 = (amount * 20) / 100;

        assertEq(splitter.pending(payee1), expectedPayee1);
        assertEq(splitter.pending(payee2), expectedPayee2);
        assertEq(splitter.pending(payee3), expectedPayee3);
    }

    function testFuzz_MultiplePayments(uint256 payment1, uint256 payment2) public {
        payment1 = bound(payment1, 0.1 ether, 50 ether);
        payment2 = bound(payment2, 0.1 ether, 50 ether);

        vm.deal(sender, payment1 + payment2);

        vm.prank(sender);
        (bool success, ) = address(splitter).call{value: payment1}("");
        assertTrue(success);

        vm.prank(sender);
        (success, ) = address(splitter).call{value: payment2}("");
        assertTrue(success);

        uint256 total = payment1 + payment2;
        uint256 expectedPayee1 = (total * 50) / 100;

        assertEq(splitter.pending(payee1), expectedPayee1);
    }
}
