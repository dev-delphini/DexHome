# DexHome - Synthetic Real Estate Asset Protocol

**DexHome** is a synthetic asset smart contract protocol built on the Stacks blockchain that enables users to create synthetic exposure to traditional residential real estate markets through collateralized positions. The protocol allows users to mint synthetic tokens representing real estate price movements without directly owning physical properties.

## 🏠 Features

- **Synthetic Asset Creation**: Mint synthetic tokens backed by STX collateral representing real estate price exposure
- **Oracle-Based Price Feeds**: Real-time price updates for real estate assets through trusted oracle integration
- **Collateralized Positions**: Over-collateralized positions with 150% minimum collateral ratio for stability
- **Liquidation Mechanism**: Automated liquidation of undercollateralized positions at 120% threshold
- **Multi-Asset Support**: Support for multiple real estate asset types with individual price tracking
- **Position Management**: Comprehensive position tracking and management for users
- **Treasury System**: Protocol treasury accumulates liquidation penalties for sustainability

## 🔧 Technical Specifications

- **Blockchain**: Stacks (STX)
- **Language**: Clarity 2.0
- **Epoch**: 2.5
- **Minimum Collateral Ratio**: 150%
- **Liquidation Threshold**: 120%
- **Liquidation Penalty**: 5%
- **Maximum Price Age**: 1 hour (3600 seconds)

## 📋 Prerequisites

- Node.js (v16 or later)
- Clarinet CLI
- TypeScript
- Git

## 🚀 Installation

1. **Clone the repository**:
   ```bash
   git clone <repository-url>
   cd DexHome
   ```

2. **Navigate to the contract directory**:
   ```bash
   cd DexHome_contract
   ```

3. **Install dependencies**:
   ```bash
   npm install
   ```

4. **Install Clarinet** (if not already installed):
   ```bash
   # On macOS
   brew install clarinet
   
   # On other platforms, visit: https://github.com/hirosystems/clarinet
   ```

## 🏗️ Project Structure

```
DexHome_contract/
├── contracts/
│   └── DexHome.clar           # Main smart contract
├── tests/
│   └── DexHome.test.ts        # Test suite
├── settings/
│   ├── Devnet.toml            # Devnet configuration
│   ├── Testnet.toml           # Testnet configuration
│   └── Mainnet.toml           # Mainnet configuration
├── Clarinet.toml              # Project configuration
├── package.json               # Dependencies and scripts
├── tsconfig.json              # TypeScript configuration
└── vitest.config.js           # Test configuration
```

## 💻 Usage Examples

### Creating a Real Estate Asset (Admin Only)

```clarity
;; Create a new real estate asset
(contract-call? .DexHome create-real-estate-asset 
  "NYC-CONDO" 
  "New York City Condominiums" 
  "NYCC" 
  u1500) ;; $1500 per sq ft
```

### Setting Oracle Address (Admin Only)

```clarity
;; Set the oracle address for price updates
(contract-call? .DexHome set-oracle 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Updating Price Feed (Oracle Only)

```clarity
;; Update price feed for an asset
(contract-call? .DexHome update-price-feed 
  "NYC-CONDO" 
  u1600     ;; New price: $1600 per sq ft
  u95)      ;; 95% confidence level
```

### Minting Synthetic Tokens

```clarity
;; Mint 100 synthetic tokens with 240,000 microSTX collateral
(contract-call? .DexHome mint-synthetic 
  "NYC-CONDO" 
  u240000   ;; 240,000 microSTX (0.24 STX)
  u100)     ;; 100 synthetic tokens
```

### Burning Synthetic Tokens

```clarity
;; Burn 50 synthetic tokens to redeem collateral
(contract-call? .DexHome burn-synthetic 
  "NYC-CONDO" 
  u50)      ;; Burn 50 tokens
```

### Liquidating Undercollateralized Positions

```clarity
;; Liquidate an undercollateralized position
(contract-call? .DexHome liquidate-position 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; User to liquidate
  "NYC-CONDO")
```

## 📖 Contract Functions Documentation

### Administrative Functions

#### `create-real-estate-asset`
Creates a new real estate asset for synthetic trading.
- **Parameters**: `asset-id`, `name`, `symbol`, `initial-price`
- **Access**: Owner only
- **Returns**: `(response bool uint)`

#### `set-oracle`
Sets the oracle address for price updates.
- **Parameters**: `new-oracle`
- **Access**: Owner only
- **Returns**: `(response bool uint)`

#### `update-price-feed`
Updates the price feed for a specific asset.
- **Parameters**: `asset-id`, `new-price`, `confidence`
- **Access**: Oracle only
- **Returns**: `(response bool uint)`

### Core Functions

#### `mint-synthetic`
Mints synthetic tokens by providing STX collateral.
- **Parameters**: `asset-id`, `collateral-amount`, `synthetic-amount`
- **Access**: Public
- **Returns**: `(response bool uint)`

#### `burn-synthetic`
Burns synthetic tokens and redeems collateral.
- **Parameters**: `asset-id`, `synthetic-amount`
- **Access**: Public
- **Returns**: `(response bool uint)`

#### `liquidate-position`
Liquidates undercollateralized positions.
- **Parameters**: `user`, `asset-id`
- **Access**: Public
- **Returns**: `(response bool uint)`

### Read-Only Functions

#### `get-asset-info`
Retrieves information about a real estate asset.
- **Parameters**: `asset-id`
- **Returns**: Asset information or none

#### `get-user-position`
Gets user's position for a specific asset.
- **Parameters**: `user`, `asset-id`
- **Returns**: Position data or none

#### `get-synthetic-balance`
Gets user's synthetic token balance.
- **Parameters**: `user`, `asset-id`
- **Returns**: Balance amount

#### `calculate-position-health`
Calculates the collateral ratio for a user's position.
- **Parameters**: `user`, `asset-id`
- **Returns**: Collateral ratio or none

#### `get-protocol-stats`
Returns protocol-wide statistics.
- **Returns**: Protocol statistics object

## 🧪 Testing

Run the test suite:

```bash
# Run all tests
npm test

# Run tests with coverage and cost analysis
npm run test:report

# Watch mode for development
npm run test:watch
```

## 🚀 Deployment Guide

### Local Development (Devnet)

1. **Start Clarinet console**:
   ```bash
   clarinet console
   ```

2. **Deploy the contract**:
   ```clarity
   ::deploy_contract DexHome
   ```

### Testnet Deployment

1. **Configure testnet settings** in `settings/Testnet.toml`

2. **Deploy to testnet**:
   ```bash
   clarinet deploy --testnet
   ```

### Mainnet Deployment

1. **Configure mainnet settings** in `settings/Mainnet.toml`

2. **Deploy to mainnet**:
   ```bash
   clarinet deploy --mainnet
   ```

## 🔒 Security Notes

### Security Features

- **Over-collateralization**: 150% minimum collateral ratio ensures system stability
- **Oracle validation**: Price feeds require authorized oracle updates
- **Fresh price checks**: Prices must be updated within 1 hour for operations
- **Liquidation penalties**: 5% penalty on liquidated positions protects the protocol
- **Access controls**: Administrative functions restricted to contract owner

### Security Considerations

- **Oracle dependency**: The protocol relies on trusted oracle price feeds
- **Collateral volatility**: STX price fluctuations affect collateral values
- **Liquidation risks**: Users must monitor collateral ratios to avoid liquidation
- **Price freshness**: Stale prices can temporarily halt operations

### Best Practices

1. **Monitor positions regularly** to maintain healthy collateral ratios
2. **Use appropriate collateral amounts** well above minimum requirements
3. **Understand liquidation mechanics** before creating positions
4. **Verify oracle reliability** and price feed accuracy
5. **Test thoroughly** on testnet before mainnet deployment

## 📊 Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR-UNAUTHORIZED | Unauthorized access attempt |
| 101 | ERR-INVALID-AMOUNT | Invalid amount provided |
| 102 | ERR-INSUFFICIENT-BALANCE | Insufficient balance for operation |
| 103 | ERR-ASSET-NOT-FOUND | Real estate asset not found |
| 104 | ERR-POSITION-NOT-FOUND | User position not found |
| 105 | ERR-PRICE-TOO-OLD | Price feed too old |
| 106 | ERR-INSUFFICIENT-COLLATERAL | Insufficient collateral provided |
| 107 | ERR-LIQUIDATION-NOT-ALLOWED | Position cannot be liquidated |
| 108 | ERR-ORACLE-FAILURE | Oracle-related error |

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the ISC License - see the LICENSE file for details.

## 🔗 Resources

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity/)
- [Clarinet Documentation](https://docs.hiro.so/clarinet/)
- [Stacks Testnet Explorer](https://explorer.stacks.co/?chain=testnet)

---

**⚠️ Disclaimer**: This is experimental software. Use at your own risk. Always conduct thorough testing and audits before deploying to mainnet.