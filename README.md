# FundMe

Solidity FundMe contract accepting ETH contributions, recording contributor balances, and allowing secure owner-only withdrawals. Built and tested using Foundry.

## Features

- `fund()` payable entry point (plus `receive()` and `fallback()` forwarding)
- Historical per-address `contributions` mapping and `totalContributions` counter preserved across withdrawals
- Owner-only `withdraw()` protected by OpenZeppelin `Ownable` and `ReentrancyGuard`
- Custom errors (`ZeroContribution`, `NoFundsToWithdraw`, `WithdrawalFailed`) and events (`Funded`, `Withdrawn`)

## Usage

```bash
forge build
forge test -vv
forge fmt --check
```
