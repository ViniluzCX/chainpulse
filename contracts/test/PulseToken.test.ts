import { expect } from "chai";
import { network } from "hardhat";

const { ethers, networkHelpers } = await network.create();

describe("PulseToken", () => {
  const INITIAL_SUPPLY = ethers.parseUnits("1000000", 18);
  const AMOUNT = ethers.parseUnits("100", 18);

  async function deployFixture() {
    const [deployer, other] = await ethers.getSigners();
    const token = await ethers.deployContract("PulseToken");
    return { token, deployer, other };
  }

  it("has the expected name and symbol", async () => {
    const { token } = await networkHelpers.loadFixture(deployFixture);

    expect(await token.name()).to.equal("PulseToken");
    expect(await token.symbol()).to.equal("PULSE");
  });

  it("mints the initial supply to the deployer", async () => {
    const { token, deployer } = await networkHelpers.loadFixture(deployFixture);

    expect(await token.totalSupply()).to.equal(INITIAL_SUPPLY);
    expect(await token.balanceOf(deployer.address)).to.equal(INITIAL_SUPPLY);
  });

  it("emits Transfer on transfer", async () => {
    const { token, deployer, other } = await networkHelpers.loadFixture(deployFixture);

    const tx = token.transfer(other.address, AMOUNT);

    await expect(tx)
      .to.emit(token, "Transfer")
      .withArgs(deployer.address, other.address, AMOUNT);
    await expect(tx).to.changeTokenBalances(
      ethers,
      token,
      [deployer, other],
      [-AMOUNT, AMOUNT],
    );
  });

  it("emits Approval on approve", async () => {
    const { token, deployer, other } = await networkHelpers.loadFixture(deployFixture);

    await expect(token.approve(other.address, AMOUNT))
      .to.emit(token, "Approval")
      .withArgs(deployer.address, other.address, AMOUNT);
    expect(await token.allowance(deployer.address, other.address)).to.equal(AMOUNT);
  });
});
