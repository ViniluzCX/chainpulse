import { ethers } from "hardhat";

async function main() {
  const token = await ethers.deployContract("PulseToken");
  await token.waitForDeployment();

  console.log(`PulseToken deployed to ${await token.getAddress()}`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
