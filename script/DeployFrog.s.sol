// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "forge-std/Script.sol";
import "../src/FrogToken.sol";
import "../src/FrogPresale.sol";

contract DeployFrogToken is Script {
    function run() external returns (FrogToken) {
        vm.startBroadcast();
        
        // Deploy token with the deployer as initial owner
        FrogToken frogToken = new FrogToken(msg.sender);
        
        vm.stopBroadcast();
        
        console.log("FrogToken deployed at:", address(frogToken));
        console.log("Total Supply:", frogToken.totalSupply() / 1e18, "FROG");
        
        return frogToken;
    }
}

contract DeployFrogPresale is Script {
    function run(address frogToken) external returns (FrogPresale) {
        // Presale parameters
        uint256 softCap = 10 ether;           // 10 ETH soft cap
        uint256 hardCap = 100 ether;          // 100 ETH hard cap
        uint256 minPurchase = 0.1 ether;      // 0.1 ETH minimum
        uint256 maxPurchase = 10 ether;       // 10 ETH maximum per address
        uint256 startTime = block.timestamp + 1 hours;  // Start in 1 hour
        uint256 endTime = startTime + 7 days; // Run for 7 days
        
        vm.startBroadcast();
        
        // Deploy presale contract
        FrogPresale presale = new FrogPresale(
            frogToken,
            softCap,
            hardCap,
            minPurchase,
            maxPurchase,
            startTime,
            endTime
        );
        
        // Transfer tokens to presale contract for distribution
        // 1 ETH = 1,000,000 FROG, so hardCap ETH = hardCap * 1M FROG
        uint256 presaleTokens = (hardCap / 1 ether) * 1_000_000 * 10**18;
        FrogToken(frogToken).transfer(address(presale), presaleTokens);
        
        vm.stopBroadcast();
        
        console.log("FrogPresale deployed at:", address(presale));
        console.log("Soft Cap:", softCap / 1e18, "ETH");
        console.log("Hard Cap:", hardCap / 1e18, "ETH");
        console.log("Exchange Rate: 1 ETH = 1,000,000 FROG");
        console.log("Start Time:", startTime);
        console.log("End Time:", endTime);
        console.log("Presale Tokens:", presaleTokens / 1e18, "FROG");
        
        return presale;
    }
}

contract DeployAll is Script {
    function run() external returns (FrogToken, FrogPresale) {
        // Deploy token
        FrogToken frogToken = new DeployFrogToken().run();
        
        // Deploy presale
        FrogPresale presale = new DeployFrogPresale().run(address(frogToken));
        
        return (frogToken, presale);
    }
}
