// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

contract PredictionMarket {
    address public owner;
    uint256 public marketId;
    
    enum MarketStatus { Active, Resolved, Cancelled }
    enum Outcome { Pending, Yes, No }
    
    struct Market {
        uint256 id;
        string question;
        string description;
        uint256 endTime;
        uint256 totalYes;
        uint256 totalNo;
        MarketStatus status;
        Outcome outcome;
        address creator;
        uint256 fee;
    }
    
    struct Position {
        uint256 yesShares;
        uint256 noShares;
        bool claimed;
    }
    
    mapping(uint256 => Market) public markets;
    mapping(uint256 => mapping(address => Position)) public positions;
    mapping(address => bool) public authorizedOracles;
    
    event MarketCreated(uint256 indexed marketId, string question, uint256 endTime);
    event PositionTaken(uint256 indexed marketId, address user, bool isYes, uint256 amount);
    event MarketResolved(uint256 indexed marketId, Outcome outcome);
    event WinningsClaimed(uint256 indexed marketId, address user, uint256 amount);
    
    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner");
        _;
    }
    
    modifier onlyOracle() {
        require(authorizedOracles[msg.sender], "Not authorized oracle");
        _;
    }
    
    constructor() {
        owner = msg.sender;
    }
    
    function createMarket(
        string memory _question,
        string memory _description,
        uint256 _endTime,
        uint256 _fee
    ) external returns (uint256) {
        require(_endTime > block.timestamp, "End time must be in future");
        require(_fee <= 1000, "Fee cannot exceed 10%"); // 1000 = 10%
        
        markets[marketId] = Market({
            id: marketId,
            question: _question,
            description: _description,
            endTime: _endTime,
            totalYes: 0,
            totalNo: 0,
            status: MarketStatus.Active,
            outcome: Outcome.Pending,
            creator: msg.sender,
            fee: _fee
        });
        
        emit MarketCreated(marketId, _question, _endTime);
        return marketId++;
    }
    
    function takePosition(uint256 _marketId, bool _isYes) external payable {
        require(_marketId < marketId, "Invalid market ID");
        Market storage market = markets[_marketId];
        require(market.status == MarketStatus.Active, "Market not active");
        require(block.timestamp < market.endTime, "Market ended");
        require(msg.value > 0, "Amount must be greater than 0");
        
        Position storage position = positions[_marketId][msg.sender];
        
        if (_isYes) {
            position.yesShares += msg.value;
            market.totalYes += msg.value;
        } else {
            position.noShares += msg.value;
            market.totalNo += msg.value;
        }
        
        emit PositionTaken(_marketId, msg.sender, _isYes, msg.value);
    }
    
    function resolveMarket(uint256 _marketId, Outcome _outcome) external onlyOracle {
        require(_marketId < marketId, "Invalid market ID");
        Market storage market = markets[_marketId];
        require(market.status == MarketStatus.Active, "Market not active");
        require(block.timestamp >= market.endTime, "Market not ended");
        require(_outcome != Outcome.Pending, "Invalid outcome");
        
        market.status = MarketStatus.Resolved;
        market.outcome = _outcome;
        
        emit MarketResolved(_marketId, _outcome);
    }
    
    function claimWinnings(uint256 _marketId) external {
        require(_marketId < marketId, "Invalid market ID");
        Market storage market = markets[_marketId];
        require(market.status == MarketStatus.Resolved, "Market not resolved");
        
        Position storage position = positions[_marketId][msg.sender];
        require(!position.claimed, "Already claimed");
        
        position.claimed = true;
        
        uint256 winnings = 0;
        uint256 totalPool = market.totalYes + market.totalNo;
        uint256 feeAmount = (totalPool * market.fee) / 10000;
        uint256 netPool = totalPool - feeAmount;
        
        if (market.outcome == Outcome.Yes && position.yesShares > 0) {
            winnings = (position.yesShares * netPool) / market.totalYes;
        } else if (market.outcome == Outcome.No && position.noShares > 0) {
            winnings = (position.noShares * netPool) / market.totalNo;
        }
        
        if (winnings > 0) {
            payable(msg.sender).transfer(winnings);
            emit WinningsClaimed(_marketId, msg.sender, winnings);
        }
    }
    
    function authorizeOracle(address _oracle) external onlyOwner {
        authorizedOracles[_oracle] = true;
    }
    
    function deauthorizeOracle(address _oracle) external onlyOwner {
        authorizedOracles[_oracle] = false;
    }
    
    function withdrawFees() external onlyOwner {
        payable(owner).transfer(address(this).balance);
    }
    
    function getMarket(uint256 _marketId) external view returns (
        uint256 id,
        string memory question,
        string memory description,
        uint256 endTime,
        uint256 totalYes,
        uint256 totalNo,
        MarketStatus status,
        Outcome outcome,
        address creator,
        uint256 fee
    ) {
        require(_marketId < marketId, "Invalid market ID");
        Market memory market = markets[_marketId];
        return (
            market.id,
            market.question,
            market.description,
            market.endTime,
            market.totalYes,
            market.totalNo,
            market.status,
            market.outcome,
            market.creator,
            market.fee
        );
    }
    
    function getPosition(uint256 _marketId, address _user) external view returns (
        uint256 yesShares,
        uint256 noShares,
        bool claimed
    ) {
        Position memory position = positions[_marketId][_user];
        return (position.yesShares, position.noShares, position.claimed);
    }
}
