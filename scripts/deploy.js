const { ethers } = require("hardhat");

async function main() {
    console.log("Deploying VaultManager contract...");

    // Get the deployer account
    const [deployer] = await ethers.getSigners();
    console.log("Deploying contracts with the account:", deployer.address);

    // Get account balance
    const balance = await ethers.provider.getBalance(deployer.address);
    console.log("Account balance:", ethers.formatEther(balance), "ETH");

    // Set fee recipient (using deployer as initial fee recipient)
    const feeRecipient = deployer.address;

    // Deploy the VaultManager contract
    console.log("Getting contract factory...");
    const VaultManager = await ethers.getContractFactory("VaultManager");
    
    console.log("Deploying contract...");
    const vaultManager = await VaultManager.deploy(feeRecipient);

    console.log("Waiting for deployment...");
    await vaultManager.waitForDeployment();
    
    const contractAddress = await vaultManager.getAddress();

    console.log("✅ VaultManager deployed to:", contractAddress);
    console.log("Fee recipient set to:", feeRecipient);

    // Get network information
    const network = await ethers.provider.getNetwork();
    console.log("Network:", network.name, "Chain ID:", network.chainId);

    // Create deployment info object
    const deploymentInfo = {
        network: network.name,
        chainId: network.chainId.toString(),
        contractAddress: contractAddress,
        feeRecipient: feeRecipient,
        deployer: deployer.address,
        deploymentTime: new Date().toISOString(),
        blockNumber: await ethers.provider.getBlockNumber()
    };

    console.log("\n=== Deployment Summary ===");
    console.log(JSON.stringify(deploymentInfo, null, 2));

    // Verify contract deployment
    try {
        const code = await ethers.provider.getCode(contractAddress);
        if (code === "0x") {
            throw new Error("Contract deployment failed - no code at address");
        }
        console.log("✅ Contract deployment verified");
    } catch (error) {
        console.error("❌ Contract deployment verification failed:", error.message);
        throw error;
    }

    // Test basic contract functionality
    try {
        console.log("\n=== Testing Contract State ===");
        
        const owner = await vaultManager.owner();
        const platformFeeRate = await vaultManager.platformFeeRate();
        const nextVaultId = await vaultManager.nextVaultId();
        const feeRecipientFromContract = await vaultManager.feeRecipient();
        
        console.log("Owner:", owner);
        console.log("Platform Fee Rate:", platformFeeRate.toString(), "basis points");
        console.log("Next Vault ID:", nextVaultId.toString());
        console.log("Fee Recipient:", feeRecipientFromContract);
        
        // Verify ETH is supported by default
        const ethSupported = await vaultManager.supportedTokens(ethers.ZeroAddress);
        console.log("ETH supported:", ethSupported);
        
        console.log("✅ Contract state verification passed");
    } catch (error) {
        console.error("❌ Contract state verification failed:", error.message);
        throw error;
    }

    console.log("\n🎉 VaultManager contract is ready for use!");
    console.log("Contract Address:", contractAddress);
    
    return {
        contractAddress,
        deploymentInfo,
        vaultManager
    };
}

// Execute deployment if this script is run directly
if (require.main === module) {
    main()
        .then(() => process.exit(0))
        .catch((error) => {
            console.error("❌ Deployment failed:", error);
            process.exit(1);
        });
}

module.exports = main;