import { network } from "hardhat";

const { ethers } = await network.create();

const token = await ethers.deployContract("PulseToken");
await token.waitForDeployment();

console.log(`PulseToken deployed to ${await token.getAddress()}`);
