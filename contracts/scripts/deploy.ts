import { ethers } from "hardhat";

async function main() {
  const [deployer] = await ethers.getSigners();
  if (!deployer) {
    throw new Error("No deployer account. Set PRIVATE_KEY in contracts/.env");
  }

  console.log(`Deploying PulseToken with account ${deployer.address}`);

  const token = await ethers.deployContract("PulseToken");
  await token.waitForDeployment();

  console.log(`PulseToken deployed to ${await token.getAddress()}`);
  // The indexer can start reading logs from this block.
  const receipt = await token.deploymentTransaction()?.wait();
  console.log(`Deployment block: ${receipt?.blockNumber}`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
