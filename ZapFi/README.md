# ZapFi - DeFi Zapping Protocol for Stacks

## Overview

ZapFi is a decentralized finance (DeFi) protocol built on the Stacks blockchain that simplifies liquidity provision. Instead of requiring users to provide two separate tokens to a liquidity pool, ZapFi allows users to "zap in" with a single transaction, automatically splitting their input and adding liquidity efficiently.

## Features

### Core Capabilities

- **Single-Transaction Liquidity Provision**: Zap into pools with one token instead of managing two separate tokens
- **Multi-Pool Support**: Create and manage multiple token pair pools
- **Automated Token Splitting**: Smart contract automatically divides input amounts optimally
- **Slippage Protection**: Built-in minimum output requirements to protect users
- **Fee Mechanism**: Configurable protocol fees with treasury management
- **Liquidity Share Tracking**: Transparent tracking of user positions across pools
- **Zap History**: Complete audit trail of all zapping operations
- **Emergency Controls**: Pause functionality for security incidents

### Technical Highlights

- Written in pure Clarity language
- No external dependencies
- Gas-optimized operations
- Comprehensive error handling
- Owner-controlled administrative functions

## Architecture

### Data Structures

#### Liquidity Pools
```clarity
{
  pool-id: uint,
  token-a: principal,
  token-b: principal,
  reserve-a: uint,
  reserve-b: uint,
  total-liquidity: uint,
  active: bool
}
```

#### User Liquidity
```clarity
{
  user: principal,
  pool-id: uint,
  shares: uint
}
```

#### Zap History
```clarity
{
  zap-id: uint,
  user: principal,
  pool-id: uint,
  amount-in: uint,
  liquidity-out: uint,
  timestamp: uint
}
```

### Fee Structure

- **Default Protocol Fee**: 0.3% (30 basis points)
- **Maximum Fee**: 10% (1000 basis points)
- Fees are deducted from input amounts before liquidity calculation

## Getting Started

### Prerequisites

- Stacks blockchain node or access to a Stacks testnet/mainnet
- Clarity CLI tools installed
- Basic understanding of DeFi and liquidity pools

### Installation

1. Clone the repository:
```bash
git clone https://github.com/yourusername/zapfi.git
cd zapfi
```

2. Install Clarinet (Stacks development tool):
```bash
curl -L https://github.com/hirosystems/clarinet/releases/download/v1.8.0/clarinet-linux-x64.tar.gz | tar xz
```

3. Verify the contract:
```bash
clarinet check
```

### Deployment

Deploy to testnet:
```bash
clarinet deploy --testnet
```

Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

## Contract Functions

### Read-Only Functions

#### `get-protocol-fee-rate`
Returns the current protocol fee rate in basis points.

**Returns**: `(response uint)`

#### `get-treasury`
Returns the treasury address where protocol fees are collected.

**Returns**: `(response principal)`

#### `get-total-zaps`
Returns the total number of zap operations performed.

**Returns**: `(response uint)`

#### `is-paused`
Checks if the contract is currently paused.

**Returns**: `(response bool)`

#### `get-pool (pool-id uint)`
Retrieves complete information about a specific pool.

**Parameters**:
- `pool-id`: Unique identifier for the pool

**Returns**: `(response (optional pool-data))`

#### `get-user-liquidity (user principal) (pool-id uint)`
Gets a user's liquidity share in a specific pool.

**Parameters**:
- `user`: Principal address of the user
- `pool-id`: Pool identifier

**Returns**: `(response (optional user-liquidity-data))`

#### `get-pool-count`
Returns the total number of pools created.

**Returns**: `(response uint)`

#### `get-zap-history (zap-id uint)`
Retrieves historical data for a specific zap operation.

**Parameters**:
- `zap-id`: Unique zap operation identifier

**Returns**: `(response (optional zap-data))`

#### `calculate-zap-output (pool-id uint) (amount-in uint)`
Calculates expected liquidity output before performing a zap.

**Parameters**:
- `pool-id`: Target pool identifier
- `amount-in`: Amount of tokens to zap in

**Returns**: `(response uint)`

### Public Functions

#### `create-pool (token-a principal) (token-b principal)`
Creates a new liquidity pool for a token pair.

**Parameters**:
- `token-a`: Principal address of first token
- `token-b`: Principal address of second token

**Returns**: `(response bool)`

**Restrictions**: Owner only

#### `add-initial-liquidity (pool-id uint) (amount-a uint) (amount-b uint)`
Adds initial liquidity to a newly created pool.

**Parameters**:
- `pool-id`: Pool identifier
- `amount-a`: Amount of token A
- `amount-b`: Amount of token B

**Returns**: `(response uint)` - Initial liquidity shares minted

**Requirements**:
- Pool must exist and be active
- Pool must not have existing liquidity
- Both amounts must be greater than zero

#### `zap-in (pool-id uint) (amount-in uint) (min-liquidity-out uint)`
Zaps into a liquidity pool with a single token amount.

**Parameters**:
- `pool-id`: Target pool identifier
- `amount-in`: Total amount to zap in
- `min-liquidity-out`: Minimum acceptable liquidity shares (slippage protection)

**Returns**: `(response uint)` - Liquidity shares received

**Process**:
1. Deducts protocol fee
2. Splits remaining amount equally
3. Calculates proportional liquidity shares
4. Updates pool reserves
5. Mints shares to user
6. Records transaction in history

#### `zap-out (pool-id uint) (shares-to-burn uint) (min-amount-out uint)`
Exits a liquidity pool by burning shares.

**Parameters**:
- `pool-id`: Pool identifier
- `shares-to-burn`: Amount of liquidity shares to burn
- `min-amount-out`: Minimum total token output (slippage protection)

**Returns**: `(response uint)` - Total tokens received

**Process**:
1. Validates user has sufficient shares
2. Calculates proportional token amounts
3. Burns liquidity shares
4. Returns tokens to user
5. Updates pool state

### Administrative Functions

#### `set-protocol-fee (new-fee uint)`
Updates the protocol fee rate.

**Parameters**:
- `new-fee`: New fee in basis points (max 1000 = 10%)

**Returns**: `(response bool)`

**Restrictions**: Owner only

#### `set-treasury (new-treasury principal)`
Changes the treasury address for fee collection.

**Parameters**:
- `new-treasury`: New treasury principal address

**Returns**: `(response bool)`

**Restrictions**: Owner only

#### `toggle-pause`
Pauses or unpauses the contract.

**Returns**: `(response bool)` - New pause state

**Restrictions**: Owner only

#### `deactivate-pool (pool-id uint)`
Deactivates a specific pool, preventing new zaps.

**Parameters**:
- `pool-id`: Pool to deactivate

**Returns**: `(response bool)`

**Restrictions**: Owner only

## Usage Examples

### Creating a Pool

```clarity
;; Create a new STX/USDA pool
(contract-call? .zapfi create-pool 'SP000000000000000000002Q6VF78.stx-token 'SP2C2YFP12AJZB4MABJBAJ55XECVS7E4PMMZ89YZR.usda-token)
```

### Adding Initial Liquidity

```clarity
;; Add 1000 STX and 1000 USDA to pool 0
(contract-call? .zapfi add-initial-liquidity u0 u1000000000 u1000000000)
```

### Zapping In

```clarity
;; Zap 500 tokens into pool 0 with 1% slippage tolerance
(contract-call? .zapfi zap-in u0 u500000000 u247500000)
```

### Zapping Out

```clarity
;; Exit pool 0 by burning 100 shares, expecting at least 195 tokens back
(contract-call? .zapfi zap-out u0 u100000000 u195000000)
```

### Checking Pool Info

```clarity
;; Get information about pool 0
(contract-call? .zapfi get-pool u0)
```

### Calculating Expected Output

```clarity
;; Calculate expected liquidity for zapping 1000 tokens into pool 0
(contract-call? .zapfi calculate-zap-output u0 u1000000000)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Action restricted to contract owner |
| u101 | `err-invalid-amount` | Amount must be greater than zero |
| u102 | `err-insufficient-balance` | User has insufficient balance or shares |
| u103 | `err-pool-not-found` | Pool does not exist or is inactive |
| u104 | `err-slippage-exceeded` | Output below minimum acceptable amount |
| u105 | `err-invalid-token` | Invalid token address or duplicate tokens |
| u106 | `err-already-initialized` | Pool already has liquidity |
| u107 | `err-not-initialized` | Contract paused or pool not initialized |
| u108 | `err-transfer-failed` | Token transfer operation failed |

## Security Considerations

### Smart Contract Security

1. **Reentrancy Protection**: All state changes occur before external calls
2. **Integer Overflow**: Clarity has built-in overflow protection
3. **Access Control**: Administrative functions restricted to owner
4. **Input Validation**: All inputs validated before processing
5. **Pause Mechanism**: Emergency stop for critical situations

### User Safety

1. **Slippage Protection**: Users must specify minimum outputs
2. **Fee Transparency**: All fees clearly calculated and visible
3. **Share Tracking**: Liquidity positions accurately tracked
4. **History Recording**: Complete audit trail maintained

### Best Practices

- Always use `calculate-zap-output` before zapping to preview results
- Set appropriate slippage tolerance (1-3% recommended)
- Verify pool exists and is active before operations
- Monitor pool reserves for sufficient liquidity
- Keep private keys secure when performing transactions

## Testing

### Unit Tests

Create a test file `tests/zapfi_test.ts`:

```typescript
import { Clarinet, Tx, Chain, Account, types } from 'https://deno.land/x/clarinet@v1.0.0/index.ts';
import { assertEquals } from 'https://deno.land/std@0.90.0/testing/asserts.ts';

Clarinet.test({
    name: "Can create pool",
    async fn(chain: Chain, accounts: Map<string, Account>) {
        const deployer = accounts.get('deployer')!;
        
        let block = chain.mineBlock([
            Tx.contractCall('zapfi', 'create-pool', 
                [types.principal(deployer.address), types.principal(deployer.address)], 
                deployer.address)
        ]);
        
        block.receipts[0].result.expectOk();
    },
});
```

Run tests:
```bash
clarinet test
```

### Integration Tests

Test complete zapping workflows:

1. Create pool
2. Add initial liquidity
3. Perform zap-in
4. Verify shares minted
5. Perform zap-out
6. Verify tokens received

## Deployment

### Testnet Deployment

1. Configure Clarinet.toml for testnet
2. Deploy contract:
```bash
clarinet deploy --testnet
```
3. Verify deployment on Stacks Explorer

### Mainnet Deployment

1. Audit contract thoroughly
2. Test extensively on testnet
3. Configure mainnet settings
4. Deploy:
```bash
clarinet deploy --mainnet
```
5. Verify and announce contract address

### Post-Deployment

1. Create initial pools for major token pairs
2. Add initial liquidity
3. Set appropriate protocol fees
4. Configure treasury address
5. Monitor contract operations

## Contributing

We welcome contributions! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Write tests for new functionality
4. Ensure all tests pass (`clarinet test`)
5. Commit changes (`git commit -m 'Add amazing feature'`)
6. Push to branch (`git push origin feature/amazing-feature`)
7. Open a Pull Request

### Code Style

- Follow Clarity best practices
- Use descriptive variable names
- Comment complex logic
- Keep functions focused and concise
- Handle all error cases

### Testing Requirements

- Unit tests for all public functions
- Integration tests for workflows
- Edge case coverage
- Gas optimization validation

## Roadmap

### Phase 1 (Current)
- ✅ Core zapping functionality
- ✅ Multi-pool support
- ✅ Fee mechanism
- ✅ Administrative controls

### Phase 2 (Planned)
- 🔄 Multi-token zapping (3+ tokens)
- 🔄 Auto-compounding rewards
- 🔄 Flash loan integration
- 🔄 Cross-chain bridges

### Phase 3 (Future)
- ⏳ Governance token
- ⏳ DAO integration
- ⏳ Advanced routing algorithms
- ⏳ Mobile app interface

## FAQ

**Q: What is zapping?**
A: Zapping allows you to enter a liquidity pool with a single token instead of providing both tokens separately.

**Q: How are fees calculated?**
A: The protocol fee (default 0.3%) is deducted from your input amount before calculating liquidity shares.

**Q: Can I exit a pool anytime?**
A: Yes, you can zap out anytime as long as the pool has sufficient liquidity.

**Q: What happens if the pool is paused?**
A: New zaps are blocked, but you can still exit existing positions once the contract is unpaused.

**Q: How do I know what output to expect?**
A: Use the `calculate-zap-output` function to preview expected liquidity shares before zapping.

**Q: Are there any risks?**
A: DeFi always carries risks including smart contract bugs, impermanent loss, and market volatility. Only invest what you can afford to lose.

## Support

- **Documentation**: [docs.zapfi.io](https://docs.zapfi.io)
- **Discord**: [discord.gg/zapfi](https://discord.gg/zapfi)
- **Twitter**: [@ZapFiProtocol](https://twitter.com/zapfiprotocol)
- **Email**: support@zapfi.io