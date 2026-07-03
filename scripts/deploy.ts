import { ethers } from "hardhat";

async function main() {
  const [deployer] = await ethers.getSigners();
  console.log("Deployer:", deployer.address);

  const Registry = await ethers.getContractFactory("ModelRegistry");
  const registry = await Registry.deploy();
  await registry.waitForDeployment();
  console.log("ModelRegistry:", await registry.getAddress());

  const Inference = await ethers.getContractFactory("PrivacyInference");
  const inference = await Inference.deploy(await registry.getAddress());
  await inference.waitForDeployment();
  console.log("PrivacyInference:", await inference.getAddress());

  const MockV = await ethers.getContractFactory("MockVerifier");
  const mockVerifier = await MockV.deploy();
  await mockVerifier.waitForDeployment();
  console.log("MockVerifier:", await mockVerifier.getAddress());

  const tx = await registry.registerModel(
    "Example-Model",
    "ipfs://QmExampleMetadata",
    await mockVerifier.getAddress()
  );
  const rc = await tx.wait();
  const ev = rc?.logs?.find((l: any) => l.fragment?.name === "ModelRegistered");
  const modelId = ev ? ev.args[0] : 1n;
  console.log("Registered modelId:", modelId.toString());
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
