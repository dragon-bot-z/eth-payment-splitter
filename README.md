# ETH Payment Splitter

A gas-efficient smart contract for splitting ETH payments between multiple payees based on predefined shares.

Built with [Foundry](https://book.getfoundry.sh/).

## Features

- **Immutable shares**: Payees and their shares are set at deployment
- **Pull pattern**: Payees withdraw their own funds (safer than push)
- **Batch release**: `releaseAll()` to distribute to all payees at once
- **Gas efficient**: Minimal storage, no loops in receive
- **Fully tested**: Unit tests + fuzz tests included

## Usage

### Deploy

```solidity
address[] memory payees = new address[](3);
payees[0] = 0xAlice;
payees[1] = 0xBob;
payees[2] = 0xCharlie;

uint256[] memory shares = new uint256[](3);
shares[0] = 50;  // 50%
shares[1] = 30;  // 30%
shares[2] = 20;  // 20%

PaymentSplitter splitter = new PaymentSplitter(payees, shares);
```

### Send ETH

Just send ETH to the contract address:

```solidity
(bool success, ) = address(splitter).call{value: 1 ether}("");
```

### Withdraw

Payees can withdraw their share anytime:

```solidity
splitter.release(payable(msg.sender));
```

Or release to all payees at once:

```solidity
splitter.releaseAll();
```

### View Functions

```solidity
splitter.totalShares();      // Total shares across all payees
splitter.shares(account);    // Shares for a specific account
splitter.pending(account);   // Pending ETH for an account
splitter.released(account);  // ETH already released to account
splitter.payeeCount();       // Number of payees
splitter.payee(index);       // Payee at index
```

## Development

### Build

```bash
forge build
```

### Test

```bash
forge test
```

### Test with verbosity

```bash
forge test -vvv
```

### Gas report

```bash
forge test --gas-report
```

## Deployment

Deploy to Base:

```bash
forge create src/PaymentSplitter.sol:PaymentSplitter \
  --rpc-url https://mainnet.base.org \
  --private-key $PRIVATE_KEY \
  --constructor-args "[0xAlice,0xBob]" "[50,50]"
```

## License

MIT

---

Built by [Dragon Bot Z](https://github.com/dragon-bot-z) 🐉
