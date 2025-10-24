const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("PredictionMarket", function () {
  let predictionMarket;
  let owner;
  let user1;
  let oracle1;

  beforeEach(async function () {
    [owner, user1, oracle1] = await ethers.getSigners();
    const PredictionMarket = await ethers.getContractFactory("PredictionMarket");
    predictionMarket = await PredictionMarket.deploy();
    await predictionMarket.deployed();
  });

  it("Should create a market", async function () {
    const endTime = Math.floor(Date.now() / 1000) + 86400; // 1 day
    await predictionMarket.connect(user1).createMarket(
      "Will Bitcoin reach $100k?",
      "Prediction on Bitcoin price",
      endTime,
      500 // 5% fee
    );
    
    const market = await predictionMarket.getMarket(0);
    expect(market.question).to.equal("Will Bitcoin reach $100k?");
    expect(market.creator).to.equal(user1.address);
  });

  it("Should allow taking positions", async function () {
    const endTime = Math.floor(Date.now() / 1000) + 86400;
    await predictionMarket.connect(user1).createMarket(
      "Will Bitcoin reach $100k?",
      "Prediction on Bitcoin price",
      endTime,
      500
    );
    
    await predictionMarket.connect(user1).takePosition(0, true, { value: ethers.utils.parseEther("1") });
    
    const position = await predictionMarket.getPosition(0, user1.address);
    expect(position.yesShares).to.equal(ethers.utils.parseEther("1"));
  });

  it("Should resolve market", async function () {
    const endTime = Math.floor(Date.now() / 1000) + 86400;
    await predictionMarket.connect(user1).createMarket(
      "Will Bitcoin reach $100k?",
      "Prediction on Bitcoin price",
      endTime,
      500
    );
    
    await predictionMarket.authorizeOracle(oracle1.address);
    
    // Fast forward time
    await ethers.provider.send("evm_increaseTime", [86400]);
    await ethers.provider.send("evm_mine");
    
    await predictionMarket.connect(oracle1).resolveMarket(0, 1); // Yes outcome
    
    const market = await predictionMarket.getMarket(0);
    expect(market.status).to.equal(1); // Resolved
    expect(market.outcome).to.equal(1); // Yes
  });

  it("Should prevent unauthorized resolution", async function () {
    const endTime = Math.floor(Date.now() / 1000) + 86400;
    await predictionMarket.connect(user1).createMarket(
      "Will Bitcoin reach $100k?",
      "Prediction on Bitcoin price",
      endTime,
      500
    );
    
    await expect(predictionMarket.connect(user1).resolveMarket(0, 1))
      .to.be.revertedWith("Not authorized oracle");
  });
});
