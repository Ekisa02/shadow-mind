import { expect } from "chai";
import { ethers } from "hardhat";
import { AbiCoder, keccak256 } from "ethers";

function toUint256(hex: string): bigint {
  return BigInt(hex);
}

describe("PrivacyInference", function () {
  it("escrows ETH and pays solver after valid submission", async function () {
    const [requester, solver] = await ethers.getSigners();

    const Registry = await ethers.getContractFactory("ModelRegistry");
    const registry = await Registry.deploy();

    const MockV = await ethers.getContractFactory("MockVerifier");
    const verifier = await MockV.deploy();

    const Inference = await ethers.getContractFactory("PrivacyInference");
    const inference = await Inference.deploy(await registry.getAddress());

    // register model
    const tx = await registry.registerModel("Model-1", "ipfs://meta", await verifier.getAddress());
    const rc = await tx.wait();
    const ev = rc?.logs?.find((l: any) => l.fragment?.name === "ModelRegistered");
    const modelId: bigint = ev ? ev.args[0] : 1n;

    // create job
    const salt = ethers.randomBytes(32);
    const input = ethers.toUtf8Bytes("super-secret");
    const commitment = keccak256(ethers.concat([salt, input]));

    const reward = ethers.parseEther("1");
    const create = await inference.connect(requester).createJob(
      modelId,
      commitment,
      ethers.ZeroAddress,
      reward,
      0,
      { value: reward }
    );
    const cr = await create.wait();
    const cev = cr?.logs?.find((l: any) => l.fragment?.name === "JobCreated");
    const jobId: bigint = cev ? cev.args[0] : 1n;

    // pretend we computed an output and proof
    const output = keccak256(ethers.toUtf8Bytes("result-123"));
    const nullifier = keccak256(ethers.toUtf8Bytes("unique-nullifier"));

    const coder = AbiCoder.defaultAbiCoder();
    const encoded = coder.encode([
      "uint256",
      "uint256",
      "bytes32",
      "bytes32",
      "bytes32"
    ], [jobId, modelId, commitment, output, nullifier]);
    const pubHash = keccak256(encoded);
    const publicInputs = [toUint256(pubHash)];

    const balBefore = await ethers.provider.getBalance(solver.address);

    const submit = await inference.connect(solver).submitInference(
      jobId,
      output,
      nullifier,
      "0x",
      publicInputs
    );
    await submit.wait();

    const j = await inference.jobs(jobId);
    expect(j.active).to.eq(false);
    expect(j.solver).to.eq(solver.address);

    const balAfter = await ethers.provider.getBalance(solver.address);
    // solver paid 1 ETH minus gas; ensure increase > 0.9 ETH
    expect(balAfter - balBefore).to.be.greaterThan(ethers.parseEther("0.9"));

    // cannot reuse nullifier
    await expect(
      inference.connect(solver).submitInference(jobId, output, nullifier, "0x", publicInputs)
    ).to.be.revertedWith("not active");
  });

  it("escrows ERC20 and pays out", async function () {
    const [owner, requester, solver] = await ethers.getSigners();

    const Registry = await ethers.getContractFactory("ModelRegistry");
    const registry = await Registry.deploy();

    const MockV = await ethers.getContractFactory("MockVerifier");
    const verifier = await MockV.deploy();

    const Inference = await ethers.getContractFactory("PrivacyInference");
    const inference = await Inference.deploy(await registry.getAddress());

    const ERC20 = await ethers.getContractFactory("MockERC20");
    const token = await ERC20.deploy("MockUSD", "MUSD", owner.address);
    await token.mint(requester.address, ethers.parseUnits("1000", 18));

    const tx = await registry.registerModel("Model-2", "ipfs://meta2", await verifier.getAddress());
    const rc = await tx.wait();
    const ev = rc?.logs?.find((l: any) => l.fragment?.name === "ModelRegistered");
    const modelId: bigint = ev ? ev.args[0] : 1n;

    const salt = ethers.randomBytes(32);
    const input = ethers.toUtf8Bytes("hidden-prompt");
    const commitment = keccak256(ethers.concat([salt, input]));

    const reward = ethers.parseUnits("50", 18);
    await token.connect(requester).approve(await inference.getAddress(), reward);

    const create = await inference.connect(requester).createJob(
      modelId,
      commitment,
      await token.getAddress(),
      reward,
      0
    );
    const cr = await create.wait();
    const cev = cr?.logs?.find((l: any) => l.fragment?.name === "JobCreated");
    const jobId: bigint = cev ? cev.args[0] : 1n;

    const output = keccak256(ethers.toUtf8Bytes("ok"));
    const nullifier = keccak256(ethers.toUtf8Bytes("u2"));

    const coder = AbiCoder.defaultAbiCoder();
    const encoded = coder.encode([
      "uint256",
      "uint256",
      "bytes32",
      "bytes32",
      "bytes32"
    ], [jobId, modelId, commitment, output, nullifier]);
    const pubHash = keccak256(encoded);

    const balBefore = await token.balanceOf(solver.address);

    await inference.connect(solver).submitInference(
      jobId,
      output,
      nullifier,
      "0x",
      [toUint256(pubHash)]
    );

    const balAfter = await token.balanceOf(solver.address);
    expect(balAfter - balBefore).to.eq(reward);
  });
});
