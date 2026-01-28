// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title PaymentSplitter
 * @author Dragon Bot Z
 * @notice Splits ETH payments between multiple payees based on shares
 * @dev Gas-efficient payment splitting with pull pattern for withdrawals
 */
contract PaymentSplitter {
    /*//////////////////////////////////////////////////////////////
                                 EVENTS
    //////////////////////////////////////////////////////////////*/

    event PayeeAdded(address indexed account, uint256 shares);
    event PaymentReceived(address indexed from, uint256 amount);
    event PaymentReleased(address indexed to, uint256 amount);

    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/

    error NoPayees();
    error PayeeAlreadyExists(address account);
    error InvalidPayee(address account);
    error InvalidShares();
    error NoPaymentDue(address account);
    error TransferFailed();
    error ArrayLengthMismatch();

    /*//////////////////////////////////////////////////////////////
                                STORAGE
    //////////////////////////////////////////////////////////////*/

    uint256 private _totalShares;
    uint256 private _totalReleased;

    mapping(address => uint256) private _shares;
    mapping(address => uint256) private _released;
    address[] private _payees;

    /*//////////////////////////////////////////////////////////////
                              CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Creates a payment splitter with the given payees and shares
     * @param payees Array of payee addresses
     * @param shares_ Array of share amounts (must match payees length)
     */
    constructor(address[] memory payees, uint256[] memory shares_) {
        if (payees.length == 0) revert NoPayees();
        if (payees.length != shares_.length) revert ArrayLengthMismatch();

        for (uint256 i = 0; i < payees.length; i++) {
            _addPayee(payees[i], shares_[i]);
        }
    }

    /*//////////////////////////////////////////////////////////////
                            RECEIVE FUNCTION
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Accepts ETH payments
     */
    receive() external payable {
        emit PaymentReceived(msg.sender, msg.value);
    }

    /*//////////////////////////////////////////////////////////////
                            VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Returns total shares across all payees
     */
    function totalShares() external view returns (uint256) {
        return _totalShares;
    }

    /**
     * @notice Returns total ETH released to all payees
     */
    function totalReleased() external view returns (uint256) {
        return _totalReleased;
    }

    /**
     * @notice Returns the shares of a specific payee
     * @param account The payee address
     */
    function shares(address account) external view returns (uint256) {
        return _shares[account];
    }

    /**
     * @notice Returns the ETH already released to a payee
     * @param account The payee address
     */
    function released(address account) external view returns (uint256) {
        return _released[account];
    }

    /**
     * @notice Returns a payee by index
     * @param index The index in the payees array
     */
    function payee(uint256 index) external view returns (address) {
        return _payees[index];
    }

    /**
     * @notice Returns the number of payees
     */
    function payeeCount() external view returns (uint256) {
        return _payees.length;
    }

    /**
     * @notice Calculates the pending payment for an account
     * @param account The payee address
     * @return The amount of ETH pending for release
     */
    function pending(address account) public view returns (uint256) {
        if (_shares[account] == 0) return 0;

        uint256 totalReceived = address(this).balance + _totalReleased;
        uint256 payment = (totalReceived * _shares[account]) / _totalShares - _released[account];

        return payment;
    }

    /*//////////////////////////////////////////////////////////////
                           RELEASE FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Releases the pending payment for a payee
     * @param account The payee address to release funds to
     */
    function release(address payable account) external {
        if (_shares[account] == 0) revert InvalidPayee(account);

        uint256 payment = pending(account);
        if (payment == 0) revert NoPaymentDue(account);

        _released[account] += payment;
        _totalReleased += payment;

        (bool success, ) = account.call{value: payment}("");
        if (!success) revert TransferFailed();

        emit PaymentReleased(account, payment);
    }

    /**
     * @notice Releases pending payments for all payees
     * @dev Useful for batch releasing, but may fail if any transfer fails
     */
    function releaseAll() external {
        for (uint256 i = 0; i < _payees.length; i++) {
            address payable account = payable(_payees[i]);
            uint256 payment = pending(account);
            
            if (payment > 0) {
                _released[account] += payment;
                _totalReleased += payment;

                (bool success, ) = account.call{value: payment}("");
                if (!success) revert TransferFailed();

                emit PaymentReleased(account, payment);
            }
        }
    }

    /*//////////////////////////////////////////////////////////////
                          INTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Adds a new payee to the contract
     * @param account The address of the payee
     * @param shares_ The number of shares for the payee
     */
    function _addPayee(address account, uint256 shares_) private {
        if (account == address(0)) revert InvalidPayee(account);
        if (shares_ == 0) revert InvalidShares();
        if (_shares[account] != 0) revert PayeeAlreadyExists(account);

        _payees.push(account);
        _shares[account] = shares_;
        _totalShares += shares_;

        emit PayeeAdded(account, shares_);
    }
}
