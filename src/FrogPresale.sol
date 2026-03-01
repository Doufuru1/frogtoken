// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/security/Pausable.sol";

/**
 * @title FrogPresale
 * @dev Token presale contract with the following features:
 * - Exchange rate: 1 ETH = 1,000,000 FROG tokens
 * - Adjustable min/max purchase limits
 * - Soft cap and hard cap targets
 * - Refund mechanism if soft cap not reached
 * - Owner can withdraw ETH after presale ends
 */
contract FrogPresale is Ownable, ReentrancyGuard, Pausable {
    IERC20 public immutable frogToken;
    
    // Presale parameters
    uint256 public constant EXCHANGE_RATE = 1_000_000; // 1 ETH = 1,000,000 FROG
    uint256 public constant TOKENS_PER_ETH = EXCHANGE_RATE * 10**18; // With 18 decimals
    
    uint256 public immutable softCap;
    uint256 public immutable hardCap;
    uint256 public immutable minPurchase;
    uint256 public immutable maxPurchase;
    uint256 public immutable startTime;
    uint256 public immutable endTime;
    
    // State variables
    uint256 public totalEthRaised;
    uint256 public totalTokensSold;
    bool public finalized;
    bool public softCapReached;
    
    // Buyer tracking
    mapping(address => uint256) public ethContributed;
    mapping(address => uint256) public tokensPurchased;
    mapping(address => bool) public refunded;
    address[] public buyers;
    
    // Events
    event TokensPurchased(address indexed buyer, uint256 ethAmount, uint256 tokenAmount);
    event Refunded(address indexed buyer, uint256 ethAmount);
    event Finalized(uint256 totalEthRaised, uint256 totalTokensSold);
    event TokensClaimed(address indexed buyer, uint256 tokenAmount);
    event Withdrawn(address indexed owner, uint256 amount);
    
    // Errors
    error PresaleNotStarted();
    error PresaleEnded();
    error BelowMinPurchase();
    error AboveMaxPurchase();
    error HardCapReached();
    error BelowSoftCap();
    error AlreadyFinalized();
    error NotFinalized();
    error SoftCapReached();
    error AlreadyRefunded();
    error NoContribution();
    error TransferFailed();
    error InvalidTimeRange();
    error InvalidCap();
    error InvalidAmount();
    
    constructor(
        address _frogToken,
        uint256 _softCap,
        uint256 _hardCap,
        uint256 _minPurchase,
        uint256 _maxPurchase,
        uint256 _startTime,
        uint256 _endTime
    ) {
        if (_frogToken == address(0)) revert InvalidAmount();
        if (_softCap == 0 || _hardCap == 0 || _softCap >= _hardCap) revert InvalidCap();
        if (_minPurchase == 0 || _maxPurchase == 0 || _minPurchase > _maxPurchase) revert InvalidAmount();
        if (_startTime <= block.timestamp || _endTime <= _startTime) revert InvalidTimeRange();
        
        frogToken = IERC20(_frogToken);
        softCap = _softCap;
        hardCap = _hardCap;
        minPurchase = _minPurchase;
        maxPurchase = _maxPurchase;
        startTime = _startTime;
        endTime = _endTime;
        
        _transferOwnership(msg.sender);
    }
    
    /**
     * @dev Buy FROG tokens with ETH
     */
    function buyTokens() external payable nonReentrant whenNotPaused {
        _buyTokens(msg.sender, msg.value);
    }
    
    /**
     * @dev Claim purchased tokens after presale ends (only if soft cap reached)
     */
    function claimTokens() external nonReentrant {
        if (!finalized) revert NotFinalized();
        if (!softCapReached) revert BelowSoftCap();
        
        uint256 tokenAmount = tokensPurchased[msg.sender];
        if (tokenAmount == 0) revert NoContribution();
        
        // Reset before transfer to prevent reentrancy
        tokensPurchased[msg.sender] = 0;
        
        // Transfer tokens to buyer
        bool success = frogToken.transfer(msg.sender, tokenAmount);
        if (!success) revert TransferFailed();
        
        emit TokensClaimed(msg.sender, tokenAmount);
    }
    
    /**
     * @dev Request refund if soft cap not reached
     */
    function requestRefund() external nonReentrant {
        if (block.timestamp <= endTime) revert PresaleEnded();
        if (finalized) revert AlreadyFinalized();
        if (softCapReached) revert SoftCapReached();
        if (refunded[msg.sender]) revert AlreadyRefunded();
        
        uint256 contribution = ethContributed[msg.sender];
        if (contribution == 0) revert NoContribution();
        
        refunded[msg.sender] = true;
        
        // Reset state before transfer
        ethContributed[msg.sender] = 0;
        tokensPurchased[msg.sender] = 0;
        
        // Refund ETH
        (bool success, ) = payable(msg.sender).call{value: contribution}("");
        if (!success) revert TransferFailed();
        
        emit Refunded(msg.sender, contribution);
    }
    
    /**
     * @dev Finalize the presale (owner only)
     * Can be called after end time or when hard cap is reached
     */
    function finalize() external onlyOwner {
        if (finalized) revert AlreadyFinalized();
        if (block.timestamp <= endTime && totalEthRaised < hardCap) revert PresaleNotStarted();
        
        finalized = true;
        
        emit Finalized(totalEthRaised, totalTokensSold);
    }
    
    /**
     * @dev Withdraw raised ETH after presale is finalized (owner only)
     */
    function withdrawETH() external onlyOwner nonReentrant {
        if (!finalized) revert NotFinalized();
        if (!softCapReached) revert BelowSoftCap();
        
        uint256 amount = address(this).balance;
        if (amount == 0) revert NoContribution();
        
        (bool success, ) = payable(owner()).call{value: amount}("");
        if (!success) revert TransferFailed();
        
        emit Withdrawn(owner(), amount);
    }
    
    /**
     * @dev Withdraw remaining tokens after presale is finalized (owner only)
     */
    function withdrawRemainingTokens() external onlyOwner nonReentrant {
        if (!finalized) revert NotFinalized();
        
        uint256 remainingBalance = frogToken.balanceOf(address(this));
        if (remainingBalance == 0) revert NoContribution();
        
        bool success = frogToken.transfer(owner(), remainingBalance);
        if (!success) revert TransferFailed();
    }
    
    /**
     * @dev Emergency pause
     */
    function pause() external onlyOwner {
        _pause();
    }
    
    /**
     * @dev Unpause
     */
    function unpause() external onlyOwner {
        _unpause();
    }
    
    /**
     * @dev Get the number of tokens received for a given ETH amount
     */
    function getTokenAmount(uint256 ethAmount) external pure returns (uint256) {
        return (ethAmount * TOKENS_PER_ETH) / 1 ether;
    }
    
    /**
     * @dev Get presale status
     */
    function getPresaleStatus() external view returns (
        bool isActive,
        bool hasEnded,
        bool isFinalized,
        bool capReached
    ) {
        isActive = block.timestamp >= startTime && block.timestamp <= endTime && totalEthRaised < hardCap;
        hasEnded = block.timestamp > endTime || totalEthRaised >= hardCap;
        isFinalized = finalized;
        capReached = totalEthRaised >= hardCap;
    }
    
    /**
     * @dev Get buyer info
     */
    function getBuyerInfo(address buyer) external view returns (
        uint256 contribution,
        uint256 tokens,
        bool hasRefunded
    ) {
        contribution = ethContributed[buyer];
        tokens = tokensPurchased[buyer];
        hasRefunded = refunded[buyer];
    }
    
    /**
     * @dev Get total number of unique buyers
     */
    function getBuyersCount() external view returns (uint256) {
        return buyers.length;
    }
    
    receive() external payable {
        // Use internal function to handle the purchase
        _buyTokens(msg.sender, msg.value);
    }
    
    /**
     * @dev Internal function to handle token purchase (without nonReentrant - handled by caller)
     */
    function _buyTokens(address buyer, uint256 ethAmount) internal whenNotPaused {
        if (block.timestamp < startTime) revert PresaleNotStarted();
        if (block.timestamp > endTime) revert PresaleEnded();
        if (ethAmount < minPurchase) revert BelowMinPurchase();
        if (totalEthRaised + ethAmount > hardCap) revert HardCapReached();
        
        uint256 existingContribution = ethContributed[buyer];
        uint256 newContribution = existingContribution + ethAmount;
        if (newContribution > maxPurchase) revert AboveMaxPurchase();
        
        // Calculate tokens to receive
        uint256 tokenAmount = (ethAmount * TOKENS_PER_ETH) / 1 ether;
        
        // Track first-time buyers
        if (existingContribution == 0) {
            buyers.push(buyer);
        }
        
        // Update state
        ethContributed[buyer] = newContribution;
        tokensPurchased[buyer] += tokenAmount;
        totalEthRaised += ethAmount;
        totalTokensSold += tokenAmount;
        
        // Check if soft cap reached
        if (totalEthRaised >= softCap) {
            softCapReached = true;
        }
        
        emit TokensPurchased(buyer, ethAmount, tokenAmount);
    }
}
