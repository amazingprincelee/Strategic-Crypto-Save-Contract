// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";

/**
 * @title VaultManager
 * @dev A secure savings vault contract that allows users to lock ETH and ERC20 tokens
 * for a specified duration with platform fees and admin controls
 */
contract VaultManager is ReentrancyGuard, Ownable, Pausable {
    using SafeERC20 for IERC20;

    struct Vault {
        uint256 id;
        address owner;
        address token;              // address(0) for ETH, token address for ERC20
        uint256 balance;
        uint256 unlockTime;
        bool withdrawn;
        uint256 createdAt;
    }

    // Constants
    uint256 public constant MIN_LOCK_TIME = 1 days;
    uint256 public constant MAX_LOCK_TIME = 10 * 365 days; // 10 years
    uint256 public constant BASIS_POINTS = 10000; // 100% = 10000 basis points

    // State variables
    uint256 public nextVaultId = 1;
    uint256 public platformFeeRate = 100; // 1% = 100 basis points
    address public feeRecipient;
    
    // Mappings
    mapping(uint256 => Vault) public vaults;
    mapping(address => uint256[]) public userVaultIds;
    mapping(address => bool) public supportedTokens;

    // Events
    event VaultCreated(
        uint256 indexed id, 
        address indexed owner, 
        address indexed token, 
        uint256 unlockTime,
        uint256 createdAt
    );
    
    event Deposited(
        uint256 indexed id, 
        address indexed owner,
        uint256 amount,
        uint256 newBalance
    );
    
    event Withdrawn(
        uint256 indexed id, 
        address indexed owner,
        uint256 amount,
        uint256 platformFee
    );

    event PlatformFeeUpdated(uint256 oldFee, uint256 newFee);
    event FeeRecipientUpdated(address oldRecipient, address newRecipient);
    event TokenSupportUpdated(address token, bool supported);

    // Custom errors
    error InvalidLockDuration();
    error VaultNotFound();
    error NotVaultOwner();
    error VaultAlreadyWithdrawn();
    error VaultStillLocked();
    error InvalidAmount();
    error UnsupportedToken();
    error InvalidFeeRate();
    error InvalidAddress();
    error TransferFailed();

    constructor(address _feeRecipient) Ownable(msg.sender) {
        if (_feeRecipient == address(0)) revert InvalidAddress();
        feeRecipient = _feeRecipient;
        
        // ETH is supported by default
        supportedTokens[address(0)] = true;
    }

    /**
     * @dev Create a new vault with specified lock duration
     * @param token Token address (address(0) for ETH)
     * @param lockDurationSeconds Lock duration in seconds
     * @return vaultId The ID of the created vault
     */
    function createVault(
        address token, 
        uint256 lockDurationSeconds
    ) external whenNotPaused returns (uint256) {
        if (lockDurationSeconds < MIN_LOCK_TIME || lockDurationSeconds > MAX_LOCK_TIME) {
            revert InvalidLockDuration();
        }
        
        if (!supportedTokens[token]) {
            revert UnsupportedToken();
        }

        uint256 vaultId = nextVaultId++;
        uint256 unlockTime = block.timestamp + lockDurationSeconds;

        vaults[vaultId] = Vault({
            id: vaultId,
            owner: msg.sender,
            token: token,
            balance: 0,
            unlockTime: unlockTime,
            withdrawn: false,
            createdAt: block.timestamp
        });

        userVaultIds[msg.sender].push(vaultId);

        emit VaultCreated(vaultId, msg.sender, token, unlockTime, block.timestamp);
        return vaultId;
    }

    /**
     * @dev Deposit ETH into a vault
     * @param vaultId The vault ID to deposit into
     */
    function depositETH(uint256 vaultId) external payable nonReentrant whenNotPaused {
        if (msg.value == 0) revert InvalidAmount();
        
        Vault storage vault = vaults[vaultId];
        _validateVaultForDeposit(vault);
        
        if (vault.token != address(0)) revert UnsupportedToken();

        vault.balance += msg.value;
        emit Deposited(vaultId, msg.sender, msg.value, vault.balance);
    }

    /**
     * @dev Deposit ERC20 tokens into a vault
     * @param vaultId The vault ID to deposit into
     * @param amount Amount of tokens to deposit
     */
    function depositToken(
        uint256 vaultId, 
        uint256 amount
    ) external nonReentrant whenNotPaused {
        if (amount == 0) revert InvalidAmount();
        
        Vault storage vault = vaults[vaultId];
        _validateVaultForDeposit(vault);
        
        if (vault.token == address(0)) revert UnsupportedToken();

        // Handle fee-on-transfer tokens by checking actual received amount
        IERC20 token = IERC20(vault.token);
        uint256 balanceBefore = token.balanceOf(address(this));
        
        token.safeTransferFrom(msg.sender, address(this), amount);
        
        uint256 balanceAfter = token.balanceOf(address(this));
        uint256 actualAmount = balanceAfter - balanceBefore;
        
        vault.balance += actualAmount;
        emit Deposited(vaultId, msg.sender, actualAmount, vault.balance);
    }

    /**
     * @dev Withdraw funds from a vault after unlock time
     * @param vaultId The vault ID to withdraw from
     */
    function withdraw(uint256 vaultId) external nonReentrant whenNotPaused {
        Vault storage vault = vaults[vaultId];
        
        if (vault.owner == address(0)) revert VaultNotFound();
        if (vault.owner != msg.sender) revert NotVaultOwner();
        if (vault.withdrawn) revert VaultAlreadyWithdrawn();
        if (block.timestamp < vault.unlockTime) revert VaultStillLocked();

        vault.withdrawn = true;
        uint256 totalAmount = vault.balance;
        vault.balance = 0;

        // Calculate platform fee
        uint256 platformFee = (totalAmount * platformFeeRate) / BASIS_POINTS;
        uint256 userAmount = totalAmount - platformFee;

        if (vault.token == address(0)) {
            // ETH withdrawal
            if (platformFee > 0) {
                (bool feeSuccess, ) = feeRecipient.call{value: platformFee}("");
                if (!feeSuccess) revert TransferFailed();
            }
            
            (bool userSuccess, ) = msg.sender.call{value: userAmount}("");
            if (!userSuccess) revert TransferFailed();
        } else {
            // ERC20 withdrawal
            IERC20 token = IERC20(vault.token);
            
            if (platformFee > 0) {
                token.safeTransfer(feeRecipient, platformFee);
            }
            
            token.safeTransfer(msg.sender, userAmount);
        }

        emit Withdrawn(vaultId, msg.sender, userAmount, platformFee);
    }

    /**
     * @dev Get all vault IDs for a user
     * @param user The user address
     * @return Array of vault IDs
     */
    function getUserVaults(address user) external view returns (uint256[] memory) {
        return userVaultIds[user];
    }

    /**
     * @dev Get vault details
     * @param vaultId The vault ID
     * @return Vault struct
     */
    function getVault(uint256 vaultId) external view returns (Vault memory) {
        return vaults[vaultId];
    }

    /**
     * @dev Check if a vault is unlocked
     * @param vaultId The vault ID
     * @return True if unlocked
     */
    function isVaultUnlocked(uint256 vaultId) external view returns (bool) {
        return block.timestamp >= vaults[vaultId].unlockTime;
    }

    /**
     * @dev Get time remaining until vault unlock
     * @param vaultId The vault ID
     * @return Seconds remaining (0 if already unlocked)
     */
    function getTimeUntilUnlock(uint256 vaultId) external view returns (uint256) {
        uint256 unlockTime = vaults[vaultId].unlockTime;
        if (block.timestamp >= unlockTime) {
            return 0;
        }
        return unlockTime - block.timestamp;
    }

    /**
     * @dev Calculate withdrawal amounts including fees
     * @param vaultId The vault ID
     * @return userAmount Amount user will receive
     * @return platformFee Platform fee amount
     */
    function calculateWithdrawalAmounts(uint256 vaultId) external view returns (
        uint256 userAmount, 
        uint256 platformFee
    ) {
        uint256 totalAmount = vaults[vaultId].balance;
        platformFee = (totalAmount * platformFeeRate) / BASIS_POINTS;
        userAmount = totalAmount - platformFee;
    }

    // Admin functions

    /**
     * @dev Update platform fee rate (only owner)
     * @param newFeeRate New fee rate in basis points (max 1000 = 10%)
     */
    function updatePlatformFeeRate(uint256 newFeeRate) external onlyOwner {
        if (newFeeRate > 1000) revert InvalidFeeRate(); // Max 10%
        
        uint256 oldFee = platformFeeRate;
        platformFeeRate = newFeeRate;
        
        emit PlatformFeeUpdated(oldFee, newFeeRate);
    }

    /**
     * @dev Update fee recipient address (only owner)
     * @param newFeeRecipient New fee recipient address
     */
    function updateFeeRecipient(address newFeeRecipient) external onlyOwner {
        if (newFeeRecipient == address(0)) revert InvalidAddress();
        
        address oldRecipient = feeRecipient;
        feeRecipient = newFeeRecipient;
        
        emit FeeRecipientUpdated(oldRecipient, newFeeRecipient);
    }

    /**
     * @dev Add or remove token support (only owner)
     * @param token Token address
     * @param supported Whether the token is supported
     */
    function updateTokenSupport(address token, bool supported) external onlyOwner {
        supportedTokens[token] = supported;
        emit TokenSupportUpdated(token, supported);
    }

    /**
     * @dev Pause the contract (only owner)
     */
    function pause() external onlyOwner {
        _pause();
    }

    /**
     * @dev Unpause the contract (only owner)
     */
    function unpause() external onlyOwner {
        _unpause();
    }

    // Internal functions

    /**
     * @dev Validate vault for deposit operations
     * @param vault The vault to validate
     */
    function _validateVaultForDeposit(Vault storage vault) internal view {
        if (vault.owner == address(0)) revert VaultNotFound();
        if (vault.owner != msg.sender) revert NotVaultOwner();
        if (vault.withdrawn) revert VaultAlreadyWithdrawn();
    }

    /**
     * @dev Emergency withdrawal function (only owner, when paused)
     * This should only be used in extreme circumstances
     */
    function emergencyWithdraw(
        address token, 
        address to, 
        uint256 amount
    ) external onlyOwner whenPaused {
        if (to == address(0)) revert InvalidAddress();
        
        if (token == address(0)) {
            (bool success, ) = to.call{value: amount}("");
            if (!success) revert TransferFailed();
        } else {
            IERC20(token).safeTransfer(to, amount);
        }
    }

    // Receive function to accept ETH
    receive() external payable {
        // Allow contract to receive ETH
    }
}