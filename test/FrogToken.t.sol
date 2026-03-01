// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "forge-std/Test.sol";
import "../src/FrogToken.sol";
import "../src/FrogPresale.sol";

contract FrogTokenTest is Test {
    FrogToken public frogToken;
    FrogPresale public presale;
    
    address public owner;
    address public buyer1;
    address public buyer2;
    address public buyer3;
    
    uint256 public constant INITIAL_SUPPLY = 1_000_000_000 * 10**18;
    uint256 public constant EXCHANGE_RATE = 1_000_000;
    uint256 public constant TOKENS_PER_ETH = EXCHANGE_RATE * 10**18;
    
    // Presale params
    uint256 public constant SOFT_CAP = 10 ether;
    uint256 public constant HARD_CAP = 100 ether;
    uint256 public constant MIN_PURCHASE = 0.1 ether;
    uint256 public constant MAX_PURCHASE = 10 ether;
    uint256 public startTime;
    uint256 public endTime;
    
    function setUp() public {
        owner = makeAddr("owner");
        buyer1 = makeAddr("buyer1");
        buyer2 = makeAddr("buyer2");
        buyer3 = makeAddr("buyer3");
        
        vm.startPrank(owner);
        
        // Deploy token
        frogToken = new FrogToken(owner);
        
        // Set presale times
        startTime = block.timestamp + 1 hours;
        endTime = startTime + 7 days;
        
        // Deploy presale
        presale = new FrogPresale(
            address(frogToken),
            SOFT_CAP,
            HARD_CAP,
            MIN_PURCHASE,
            MAX_PURCHASE,
            startTime,
            endTime
        );
        
        // Transfer tokens to presale contract for distribution
        // Calculate: HARD_CAP (100 ether) * EXCHANGE_RATE (1M) tokens
        uint256 presaleTokens = (HARD_CAP / 1 ether) * EXCHANGE_RATE * 10**18;
        frogToken.transfer(address(presale), presaleTokens);
        
        vm.stopPrank();
        
        // Fund buyers
        vm.deal(buyer1, 100 ether);
        vm.deal(buyer2, 100 ether);
        vm.deal(buyer3, 100 ether);
    }
    
    // ============ FrogToken Tests ============
    
    function test_TokenMetadata() public view {
        assertEq(frogToken.name(), "FrogToken");
        assertEq(frogToken.symbol(), "FROG");
        assertEq(frogToken.decimals(), 18);
    }
    
    function test_InitialSupply() public view {
        uint256 presaleTokens = (HARD_CAP / 1 ether) * EXCHANGE_RATE * 10**18;
        assertEq(frogToken.totalSupply(), INITIAL_SUPPLY);
        assertEq(frogToken.balanceOf(owner), INITIAL_SUPPLY - presaleTokens);
    }
    
    function test_Mint() public {
        uint256 mintAmount = 1000 * 10**18;
        
        vm.prank(owner);
        frogToken.mint(buyer1, mintAmount);
        
        assertEq(frogToken.balanceOf(buyer1), mintAmount);
        assertEq(frogToken.totalSupply(), INITIAL_SUPPLY + mintAmount);
    }
    
    function test_Mint_Revert_NotOwner() public {
        vm.prank(buyer1);
        vm.expectRevert();
        frogToken.mint(buyer1, 1000);
    }
    
    function test_Transfer() public {
        uint256 transferAmount = 1000 * 10**18;
        
        vm.prank(owner);
        frogToken.transfer(buyer1, transferAmount);
        
        assertEq(frogToken.balanceOf(buyer1), transferAmount);
    }
    
    function test_Burn() public {
        uint256 burnAmount = 1000 * 10**18;
        uint256 initialOwnerBalance = frogToken.balanceOf(owner);
        
        vm.prank(owner);
        frogToken.burn(burnAmount);
        
        assertEq(frogToken.balanceOf(owner), initialOwnerBalance - burnAmount);
        assertEq(frogToken.totalSupply(), INITIAL_SUPPLY - burnAmount);
    }
    
    function test_BurnFrom() public {
        uint256 burnAmount = 1000 * 10**18;
        
        vm.prank(owner);
        frogToken.approve(buyer1, burnAmount);
        
        vm.prank(buyer1);
        frogToken.burnFrom(owner, burnAmount);
        
        assertEq(frogToken.totalSupply(), INITIAL_SUPPLY - burnAmount);
    }
    
    function test_BatchTransfer() public {
        address[] memory recipients = new address[](3);
        recipients[0] = buyer1;
        recipients[1] = buyer2;
        recipients[2] = buyer3;
        
        uint256[] memory amounts = new uint256[](3);
        amounts[0] = 100 * 10**18;
        amounts[1] = 200 * 10**18;
        amounts[2] = 300 * 10**18;
        
        vm.prank(owner);
        frogToken.batchTransfer(recipients, amounts);
        
        assertEq(frogToken.balanceOf(buyer1), 100 * 10**18);
        assertEq(frogToken.balanceOf(buyer2), 200 * 10**18);
        assertEq(frogToken.balanceOf(buyer3), 300 * 10**18);
    }
    
    function test_BatchTransfer_Revert_LengthMismatch() public {
        address[] memory recipients = new address[](2);
        recipients[0] = buyer1;
        recipients[1] = buyer2;
        
        uint256[] memory amounts = new uint256[](3);
        amounts[0] = 100;
        amounts[1] = 200;
        amounts[2] = 300;
        
        vm.prank(owner);
        vm.expectRevert("FrogToken: length mismatch");
        frogToken.batchTransfer(recipients, amounts);
    }
    
    // ============ FrogPresale Tests ============
    
    function test_PresaleDeployment() public view {
        assertEq(address(presale.frogToken()), address(frogToken));
        assertEq(presale.softCap(), SOFT_CAP);
        assertEq(presale.hardCap(), HARD_CAP);
        assertEq(presale.minPurchase(), MIN_PURCHASE);
        assertEq(presale.maxPurchase(), MAX_PURCHASE);
        assertEq(presale.startTime(), startTime);
        assertEq(presale.endTime(), endTime);
    }
    
    function test_BuyTokens() public {
        uint256 buyAmount = 1 ether;
        uint256 expectedTokens = (buyAmount * TOKENS_PER_ETH) / 1 ether;
        
        // Warp to presale start
        vm.warp(startTime + 1);
        
        vm.prank(buyer1);
        presale.buyTokens{value: buyAmount}();
        
        assertEq(presale.ethContributed(buyer1), buyAmount);
        assertEq(presale.tokensPurchased(buyer1), expectedTokens);
        assertEq(presale.totalEthRaised(), buyAmount);
        assertEq(presale.totalTokensSold(), expectedTokens);
    }
    
    function test_BuyTokens_Revert_NotStarted() public {
        vm.prank(buyer1);
        vm.expectRevert(FrogPresale.PresaleNotStarted.selector);
        presale.buyTokens{value: 1 ether}();
    }
    
    function test_BuyTokens_Revert_Ended() public {
        vm.warp(endTime + 1);
        
        vm.prank(buyer1);
        vm.expectRevert(FrogPresale.PresaleEnded.selector);
        presale.buyTokens{value: 1 ether}();
    }
    
    function test_BuyTokens_Revert_BelowMin() public {
        vm.warp(startTime + 1);
        
        vm.prank(buyer1);
        vm.expectRevert(FrogPresale.BelowMinPurchase.selector);
        presale.buyTokens{value: 0.01 ether}();
    }
    
    function test_BuyTokens_Revert_AboveMax() public {
        vm.warp(startTime + 1);
        
        vm.prank(buyer1);
        presale.buyTokens{value: 5 ether}();
        
        vm.prank(buyer1);
        vm.expectRevert(FrogPresale.AboveMaxPurchase.selector);
        presale.buyTokens{value: 6 ether}();
    }
    
    function test_BuyTokens_Revert_HardCapReached() public {
        vm.warp(startTime + 1);
        
        // Use 10 different buyers to reach hard cap (100 ether)
        for (uint i = 0; i < 10; i++) {
            address buyer = makeAddr(string.concat("buyer", vm.toString(i + 10)));
            vm.deal(buyer, 100 ether);
            vm.prank(buyer);
            presale.buyTokens{value: 10 ether}();
        }
        
        // This should fail as we're at hard cap
        address buyerNew = makeAddr("buyerNew");
        vm.deal(buyerNew, 100 ether);
        
        vm.prank(buyerNew);
        vm.expectRevert(FrogPresale.HardCapReached.selector);
        presale.buyTokens{value: 1 ether}();
    }
    
    function test_ExchangeRate() public view {
        uint256 ethAmount = 1 ether;
        uint256 expectedTokens = EXCHANGE_RATE * 10**18;
        
        assertEq(presale.getTokenAmount(ethAmount), expectedTokens);
        
        // Test 0.5 ETH
        assertEq(presale.getTokenAmount(0.5 ether), expectedTokens / 2);
        
        // Test 2 ETH
        assertEq(presale.getTokenAmount(2 ether), expectedTokens * 2);
    }
    
    function test_ClaimTokens() public {
        // Setup: Buy tokens and reach soft cap
        vm.warp(startTime + 1);
        
        vm.prank(buyer1);
        presale.buyTokens{value: 5 ether}();
        
        vm.prank(buyer2);
        presale.buyTokens{value: 6 ether}();
        
        // Warp to end
        vm.warp(endTime + 1);
        
        // Finalize
        vm.prank(owner);
        presale.finalize();
        
        uint256 expectedTokens = (5 ether * TOKENS_PER_ETH) / 1 ether;
        
        // Claim tokens
        vm.prank(buyer1);
        presale.claimTokens();
        
        assertEq(frogToken.balanceOf(buyer1), expectedTokens);
        assertEq(presale.tokensPurchased(buyer1), 0);
    }
    
    function test_ClaimTokens_Revert_NotFinalized() public {
        vm.warp(startTime + 1);
        
        vm.prank(buyer1);
        presale.buyTokens{value: 1 ether}();
        
        vm.prank(buyer1);
        vm.expectRevert(FrogPresale.NotFinalized.selector);
        presale.claimTokens();
    }
    
    function test_ClaimTokens_Revert_BelowSoftCap() public {
        vm.warp(startTime + 1);
        
        vm.prank(buyer1);
        presale.buyTokens{value: 1 ether}(); // Below soft cap
        
        vm.warp(endTime + 1);
        
        vm.prank(owner);
        presale.finalize();
        
        vm.prank(buyer1);
        vm.expectRevert(FrogPresale.BelowSoftCap.selector);
        presale.claimTokens();
    }
    
    function test_Refund() public {
        // Buy below soft cap
        vm.warp(startTime + 1);
        
        vm.prank(buyer1);
        presale.buyTokens{value: 1 ether}();
        
        uint256 initialBalance = buyer1.balance;
        
        // Warp past end time
        vm.warp(endTime + 1);
        
        // Request refund
        vm.prank(buyer1);
        presale.requestRefund();
        
        assertEq(buyer1.balance, initialBalance + 1 ether);
        assertTrue(presale.refunded(buyer1));
        assertEq(presale.ethContributed(buyer1), 0);
    }
    
    function test_Refund_Revert_SoftCapReached() public {
        vm.warp(startTime + 1);
        
        // Use two buyers to reach soft cap
        vm.prank(buyer1);
        presale.buyTokens{value: 6 ether}();
        
        vm.prank(buyer2);
        presale.buyTokens{value: 5 ether}();
        
        vm.warp(endTime + 1);
        
        vm.prank(buyer1);
        vm.expectRevert(FrogPresale.SoftCapReached.selector);
        presale.requestRefund();
    }
    
    function test_Refund_Revert_AlreadyRefunded() public {
        vm.warp(startTime + 1);
        
        vm.prank(buyer1);
        presale.buyTokens{value: 1 ether}();
        
        vm.warp(endTime + 1);
        
        vm.prank(buyer1);
        presale.requestRefund();
        
        vm.prank(buyer1);
        vm.expectRevert(FrogPresale.AlreadyRefunded.selector);
        presale.requestRefund();
    }
    
    function test_WithdrawETH() public {
        // Reach soft cap with multiple buyers
        vm.warp(startTime + 1);
        
        vm.prank(buyer1);
        presale.buyTokens{value: 6 ether}();
        
        vm.prank(buyer2);
        presale.buyTokens{value: 5 ether}();
        
        vm.warp(endTime + 1);
        
        vm.prank(owner);
        presale.finalize();
        
        uint256 initialOwnerBalance = owner.balance;
        
        vm.prank(owner);
        presale.withdrawETH();
        
        assertEq(owner.balance, initialOwnerBalance + 11 ether);
        assertEq(address(presale).balance, 0);
    }
    
    function test_WithdrawRemainingTokens() public {
        // Reach soft cap
        vm.warp(startTime + 1);
        
        vm.prank(buyer1);
        presale.buyTokens{value: 5 ether}();
        
        vm.warp(endTime + 1);
        
        vm.prank(owner);
        presale.finalize();
        
        uint256 remainingTokens = frogToken.balanceOf(address(presale));
        uint256 initialOwnerBalance = frogToken.balanceOf(owner);
        
        vm.prank(owner);
        presale.withdrawRemainingTokens();
        
        assertEq(frogToken.balanceOf(owner), initialOwnerBalance + remainingTokens);
        assertEq(frogToken.balanceOf(address(presale)), 0);
    }
    
    function test_Pause() public {
        vm.warp(startTime + 1);
        
        vm.prank(owner);
        presale.pause();
        
        vm.prank(buyer1);
        vm.expectRevert();
        presale.buyTokens{value: 1 ether}();
    }
    
    function test_Unpause() public {
        vm.warp(startTime + 1);
        
        vm.prank(owner);
        presale.pause();
        
        vm.prank(owner);
        presale.unpause();
        
        vm.prank(buyer1);
        presale.buyTokens{value: 1 ether}();
        
        assertEq(presale.ethContributed(buyer1), 1 ether);
    }
    
    function test_GetPresaleStatus() public {
        // Before start
        (bool isActive, bool hasEnded, bool isFinalized, bool capReached) = presale.getPresaleStatus();
        assertFalse(isActive);
        assertFalse(hasEnded);
        assertFalse(isFinalized);
        assertFalse(capReached);
        
        // During presale
        vm.warp(startTime + 1);
        (isActive, hasEnded, isFinalized, capReached) = presale.getPresaleStatus();
        assertTrue(isActive);
        assertFalse(hasEnded);
        assertFalse(isFinalized);
        assertFalse(capReached);
        
        // After end
        vm.warp(endTime + 1);
        (isActive, hasEnded, isFinalized, capReached) = presale.getPresaleStatus();
        assertFalse(isActive);
        assertTrue(hasEnded);
        assertFalse(isFinalized);
        assertFalse(capReached);
    }
    
    function test_GetBuyerInfo() public {
        vm.warp(startTime + 1);
        
        vm.prank(buyer1);
        presale.buyTokens{value: 2.5 ether}();
        
        (uint256 contribution, uint256 tokens, bool hasRefunded) = presale.getBuyerInfo(buyer1);
        
        assertEq(contribution, 2.5 ether);
        assertEq(tokens, (2.5 ether * TOKENS_PER_ETH) / 1 ether);
        assertFalse(hasRefunded);
    }
    
    function test_GetBuyersCount() public {
        vm.warp(startTime + 1);
        
        assertEq(presale.getBuyersCount(), 0);
        
        vm.prank(buyer1);
        presale.buyTokens{value: 1 ether}();
        
        assertEq(presale.getBuyersCount(), 1);
        
        vm.prank(buyer2);
        presale.buyTokens{value: 1 ether}();
        
        assertEq(presale.getBuyersCount(), 2);
    }
    
    function test_Receive() public {
        vm.warp(startTime + 1);
        
        vm.prank(buyer1);
        (bool success, ) = address(presale).call{value: 1 ether}("");
        require(success, "Transfer failed");
        
        assertEq(presale.ethContributed(buyer1), 1 ether);
    }
    
    // ============ Edge Cases ============
    
    function test_MultipleBuys_SameBuyer() public {
        vm.warp(startTime + 1);
        
        vm.startPrank(buyer1);
        presale.buyTokens{value: 2 ether}();
        presale.buyTokens{value: 3 ether}();
        presale.buyTokens{value: 1 ether}();
        vm.stopPrank();
        
        assertEq(presale.ethContributed(buyer1), 6 ether);
        assertEq(presale.tokensPurchased(buyer1), (6 ether * TOKENS_PER_ETH) / 1 ether);
    }
    
    function test_Finalize_Revert_NotEnded() public {
        vm.warp(startTime + 1);
        
        vm.prank(owner);
        vm.expectRevert(FrogPresale.PresaleNotStarted.selector);
        presale.finalize();
    }
    
    function test_Finalize_Revert_AlreadyFinalized() public {
        vm.warp(startTime + 1);
        
        // Use two buyers to reach soft cap
        vm.prank(buyer1);
        presale.buyTokens{value: 6 ether}();
        
        vm.prank(buyer2);
        presale.buyTokens{value: 5 ether}();
        
        vm.warp(endTime + 1);
        
        vm.prank(owner);
        presale.finalize();
        
        vm.prank(owner);
        vm.expectRevert(FrogPresale.AlreadyFinalized.selector);
        presale.finalize();
    }
    
    function test_WithdrawETH_Revert_NotFinalized() public {
        vm.prank(owner);
        vm.expectRevert(FrogPresale.NotFinalized.selector);
        presale.withdrawETH();
    }
    
    function test_WithdrawETH_Revert_BelowSoftCap() public {
        vm.warp(startTime + 1);
        
        vm.prank(buyer1);
        presale.buyTokens{value: 1 ether}();
        
        vm.warp(endTime + 1);
        
        vm.prank(owner);
        presale.finalize();
        
        vm.prank(owner);
        vm.expectRevert(FrogPresale.BelowSoftCap.selector);
        presale.withdrawETH();
    }
    
    // ============ Constructor Validation Tests ============
    
    function test_Deploy_Revert_ZeroToken() public {
        vm.expectRevert(FrogPresale.InvalidAmount.selector);
        new FrogPresale(
            address(0),
            SOFT_CAP,
            HARD_CAP,
            MIN_PURCHASE,
            MAX_PURCHASE,
            startTime,
            endTime
        );
    }
    
    function test_Deploy_Revert_InvalidCap() public {
        vm.expectRevert(FrogPresale.InvalidCap.selector);
        new FrogPresale(
            address(frogToken),
            0,
            HARD_CAP,
            MIN_PURCHASE,
            MAX_PURCHASE,
            startTime,
            endTime
        );
    }
    
    function test_Deploy_Revert_SoftCapAboveHardCap() public {
        vm.expectRevert(FrogPresale.InvalidCap.selector);
        new FrogPresale(
            address(frogToken),
            200 ether,
            100 ether,
            MIN_PURCHASE,
            MAX_PURCHASE,
            startTime,
            endTime
        );
    }
    
    function test_Deploy_Revert_InvalidTimeRange() public {
        vm.expectRevert(FrogPresale.InvalidTimeRange.selector);
        new FrogPresale(
            address(frogToken),
            SOFT_CAP,
            HARD_CAP,
            MIN_PURCHASE,
            MAX_PURCHASE,
            block.timestamp - 1, // Past
            endTime
        );
    }
    
    function test_Deploy_Revert_EndBeforeStart() public {
        vm.expectRevert(FrogPresale.InvalidTimeRange.selector);
        new FrogPresale(
            address(frogToken),
            SOFT_CAP,
            HARD_CAP,
            MIN_PURCHASE,
            MAX_PURCHASE,
            startTime,
            startTime - 1
        );
    }
}
