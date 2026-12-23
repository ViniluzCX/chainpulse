import { buildModule } from "@nomicfoundation/hardhat-ignition/modules";

export default buildModule("PulseTokenModule", (m) => {
  const token = m.contract("PulseToken");
  return { token };
});
