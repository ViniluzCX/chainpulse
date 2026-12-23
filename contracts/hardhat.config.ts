import hardhatToolboxMochaEthers from "@nomicfoundation/hardhat-toolbox-mocha-ethers";
import { configVariable, defineConfig } from "hardhat/config";

export default defineConfig({
  plugins: [hardhatToolboxMochaEthers],
  solidity: "0.8.28",
  networks: {
    // `hardhat node`: also mines on an interval, so the indexer keeps receiving
    // new blocks while no transaction is sent.
    node: {
      type: "edr-simulated",
      chainType: "l1",
      mining: { auto: true, interval: 5000 },
    },
    // Under Docker Compose the node runs in another container.
    localhost: {
      type: "http",
      url: process.env.HARDHAT_NODE_URL ?? "http://127.0.0.1:8545",
    },
    sepolia: {
      type: "http",
      chainType: "l1",
      chainId: 11155111,
      url: configVariable("SEPOLIA_RPC_URL"),
      accounts: [configVariable("PRIVATE_KEY")],
    },
  },
});
