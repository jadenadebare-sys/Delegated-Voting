# VetoVault Governance Token

A SIP-010 compliant fungible token smart contract for the Stacks blockchain with advanced governance features including vote delegation and historical balance snapshots.

## Overview

The VetoVault Governance Token (VVT) is designed to enable decentralized governance through voting power aggregation and snapshot-based proposals. The contract provides mechanisms for token holders to delegate their voting power while maintaining historical records of balances and voting power at specific points in time.

## Features

### SIP-010 Compliance
- Full implementation of the SIP-010 fungible token standard
- Standard transfer, balance, and supply query functions
- Token metadata URI support

### Vote Delegation
- Delegate voting power to other addresses without transferring tokens
- Remove delegation to reclaim direct voting power
- Automatic delegation tracking through token transfers

### Historical Snapshots
- Point-in-time balance queries for any account
- Historical total supply tracking
- Delegated voting power snapshots
- Block height recording for audit trails

### Token Management
- Mint new tokens (contract owner only)
- Burn existing tokens (contract owner only)
- Automatic delegation adjustments on mint/burn operations

## Token Details

- Name: VetoVault Governance Token
- Symbol: VVT
- Decimals: 6
- Standard: SIP-010

## Contract Architecture

### Data Structures

**State Variables**
- `snapshot-id-counter`: Tracks the current snapshot identifier

**Storage Maps**
- `account-token-balances`: Token balances by account
- `vote-delegates`: Active delegation relationships
- `accumulated-delegated-votes`: Total votes delegated to each delegate
- `historical-total-supply`: Total supply at each snapshot
- `historical-account-balance`: Account balances at specific snapshots
- `historical-delegated-votes`: Delegated votes at specific snapshots
- `snapshot-block-height`: Block heights when snapshots were created

### Error Codes

- `ERR-UNAUTHORIZED-ACCESS (100)`: Caller lacks required permissions
- `ERR-INSUFFICIENT-BALANCE (101)`: Insufficient token balance for operation
- `ERR-INVALID-TRANSFER-AMOUNT (102)`: Transfer amount must be greater than zero
- `ERR-INVALID-RECIPIENT (103)`: Invalid or restricted recipient address
- `ERR-CANNOT-DELEGATE-TO-SELF (104)`: Self-delegation is not allowed
- `ERR-SNAPSHOT-DOES-NOT-EXIST (105)`: Requested snapshot has not been created
- `ERR-INVALID-SNAPSHOT-ID (106)`: Snapshot ID is out of range
- `ERR-NOT-AUTHORIZED (107)`: Transaction sender not authorized for this action

## Public Functions

### SIP-010 Standard Functions

#### transfer
```clarity
(transfer (transfer-amount uint) (sender principal) (recipient principal) (transfer-memo (optional (buff 34))))
```
Transfer tokens from sender to recipient. Automatically adjusts delegated voting power if either party has active delegation.

**Parameters:**
- `transfer-amount`: Amount of tokens to transfer
- `sender`: Address sending the tokens
- `recipient`: Address receiving the tokens
- `transfer-memo`: Optional transfer memo (max 34 bytes)

**Returns:** `(response bool uint)`

**Requirements:**
- Caller must be the sender or contract-caller must be the sender
- Transfer amount must be greater than zero
- Sender and recipient must be different addresses
- Sender must have sufficient balance

### Token Management Functions

#### mint-tokens
```clarity
(mint-tokens (mint-amount uint) (recipient principal))
```
Mint new tokens to a recipient address. Only callable by contract owner.

**Parameters:**
- `mint-amount`: Amount of tokens to mint
- `recipient`: Address receiving the minted tokens

**Returns:** `(response bool uint)`

#### burn-tokens
```clarity
(burn-tokens (burn-amount uint) (token-owner principal))
```
Burn tokens from a token holder's balance. Only callable by contract owner.

**Parameters:**
- `burn-amount`: Amount of tokens to burn
- `token-owner`: Address whose tokens will be burned

**Returns:** `(response bool uint)`

### Delegation Functions

#### delegate-voting-power
```clarity
(delegate-voting-power (target-delegate principal))
```
Delegate voting power to another address. Does not transfer tokens.

**Parameters:**
- `target-delegate`: Address to receive delegated voting power

**Returns:** `(response bool uint)`

**Requirements:**
- Cannot delegate to self

#### remove-delegation
```clarity
(remove-delegation)
```
Remove active delegation and reclaim direct voting power.

**Returns:** `(response bool uint)`

### Snapshot Functions

#### record-snapshot
```clarity
(record-snapshot)
```
Create a new snapshot of current balances and voting power. Only callable by contract owner.

**Returns:** `(response uint uint)` - Returns the new snapshot ID on success

## Read-Only Functions

### Standard Queries

- `get-name`: Returns token name
- `get-symbol`: Returns token symbol
- `get-decimals`: Returns token decimals
- `get-balance`: Returns balance for a specific account
- `get-total-supply`: Returns total token supply
- `get-token-uri`: Returns token metadata URI

### Governance Queries

#### get-current-voting-power
```clarity
(get-current-voting-power (account principal))
```
Returns the current total voting power for an account (balance + delegated votes).

#### get-historical-voting-power
```clarity
(get-historical-voting-power (snapshot-id uint) (account principal))
```
Returns the voting power for an account at a specific snapshot.

#### query-balance-at-snapshot
```clarity
(query-balance-at-snapshot (snapshot-id uint) (account principal))
```
Returns the token balance for an account at a specific snapshot.

#### query-total-supply-at-snapshot
```clarity
(query-total-supply-at-snapshot (snapshot-id uint))
```
Returns the total token supply at a specific snapshot.

#### query-delegated-votes-at-snapshot
```clarity
(query-delegated-votes-at-snapshot (snapshot-id uint) (delegate principal))
```
Returns the delegated votes for a delegate at a specific snapshot.

#### get-active-delegate
```clarity
(get-active-delegate (delegator principal))
```
Returns the current delegate for an account, if any.

#### retrieve-delegated-votes
```clarity
(retrieve-delegated-votes (delegate principal))
```
Returns the total votes currently delegated to an address.

#### get-latest-snapshot-id
```clarity
(get-latest-snapshot-id)
```
Returns the most recent snapshot ID.

#### get-snapshot-recorded-block
```clarity
(get-snapshot-recorded-block (snapshot-id uint))
```
Returns the block height when a snapshot was created.