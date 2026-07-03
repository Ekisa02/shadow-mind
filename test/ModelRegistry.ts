import { expect } from "chai";
import { ethers } from "hardhat";

describe("ModelRegistry", function () {
  it("registers and updates models", async function () {
    const [owner, other] = await ethers.getSigners();
    const Registry = await ethers.getContractFactory("ModelRegistry");
    const registry = await Registry.deploy();

    const MockV = await ethers.getContractFactory("MockVerifier");
    const v1 = await MockV.deploy();
    const v2 = await MockV.deploy();

    const tx = await registry.registerModel("Model-A", "ipfs://metaA", await v1.getAddress());
    const rc = await tx.wait();
    const ev = rc?.logs?.find((l: any) => l.fragment?.name === "ModelRegistered");
    const modelId = ev ? ev.args[0] : 1n;

    let m = await registry.models(modelId);
    expect(m.owner).to.eq(owner.address);
    expect(m.verifier).to.eq(await v1.getAddress());
    expect(m.active).to.eq(true);

    await expect(registry.connect(other).setVerifier(modelId, await v2.getAddress())).to.be.revertedWith("not model owner");

    await registry.setVerifier(modelId, await v2.getAddress());
    m = await registry.models(modelId);
    expect(m.verifier).to.eq(await v2.getAddress());

    await registry.setMetadata(modelId, "Model-A2", "ipfs://metaA2");
    m = await registry.models(modelId);
    expect(m.name).to.eq("Model-A2");
    expect(m.metadataURI).to.eq("ipfs://metaA2");

    await registry.setActive(modelId, false);
    m = await registry.models(modelId);
    expect(m.active).to.eq(false);
  });
});
