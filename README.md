# Strategic Crypto Save - Smart Contracts

## VaultManager Contract

The VaultManager contract is the core smart contract for the Strategic Crypto Save dApp. It allows users to create savings vaults with time locks for both ETH and ERC20 tokens.

### Deployed Contracts

#### Sepolia Testnet
- **Contract Address**: `0x727494Fc6ff540ce2d9D30dEFF2e631e912fC288`
- **Network**: Sepolia
- **Chain ID**: 11155111
- **Block Number**: 9277199
- **Deployment Time**: 2025-09-25T13:37:29.583Z

#### Local Hardhat Network
- **Contract Address**: `0x5FbDB2315678afecb367f032d93F642f64180aa3`
- **Network**: Hardhat
- **Chain ID**: 31337

### Features

- ✅ **Time-locked Savings**: Create vaults with custom lock durations (1 day to 10 years)
- ✅ **Multi-token Support**: Support for ETH and ERC20 tokens
- ✅ **Platform Fees**: Configurable platform fees (default: 1%)
- ✅ **Security Features**: ReentrancyGuard, Pausable, and Ownable
- ✅ **Fee-on-transfer Token Support**: Handles tokens with transfer fees
- ✅ **Emergency Functions**: Emergency withdrawal when paused

### Contract Functions

#### User Functions
- `createVault(address token, uint256 lockDurationSeconds)` - Create a new vault
- `depositETH(uint256 vaultId)` - Deposit ETH into a vault
- `depositToken(uint256 vaultId, uint256 amount)` - Deposit ERC20 tokens
- `withdraw(uint256 vaultId)` - Withdraw from unlocked vault
- `getUserVaults(address user)` - Get user's vault IDs
- `getVault(uint256 vaultId)` - Get vault details
- `isVaultUnlocked(uint256 vaultId)` - Check if vault is unlocked
- `calculateWithdrawalAmounts(uint256 vaultId)` - Preview withdrawal amounts

#### Admin Functions (Owner Only)
- `updatePlatformFeeRate(uint256 newFeeRate)` - Update platform fee
- `updateFeeRecipient(address newFeeRecipient)` - Update fee recipient
- `updateTokenSupport(address token, bool supported)` - Add/remove token support
- `pause()` / `unpause()` - Pause/unpause contract
- `emergencyWithdraw()` - Emergency withdrawal when paused

### Usage

1. **Compile Contracts**:
   ```bash
   npx hardhat compile
   ```

2. **Deploy to Local Network**:
   ```bash
   npx hardhat run scripts/deploy.js --network hardhat
   ```

3. **Deploy to Sepolia**:
   ```bash
   npx hardhat run scripts/deploy.js --network sepolia
   ```

### Configuration

The contract is configured with:
- **Minimum Lock Time**: 1 day
- **Maximum Lock Time**: 10 years
- **Default Platform Fee**: 1% (100 basis points)
- **Supported Tokens**: ETH (by default)

### Security

- Uses OpenZeppelin's battle-tested contracts
- ReentrancyGuard prevents reentrancy attacks
- Pausable allows emergency stops
- Ownable provides access control
- Custom errors for gas efficiency
- Comprehensive input validation

### Next Steps

The VaultManager contract is now ready for integration with:
1. Backend API for event indexing
2. Frontend dApp for user interaction
3. Additional token support configuration