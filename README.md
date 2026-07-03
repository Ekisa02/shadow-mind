# Shadow Mind

Shadow Mind is a Solidity-based framework for privacy-preserving AI inference workflows. It lets requesters post jobs against registered models, solvers prove correct inference via zero-knowledge verifiers, and receive escrowed rewards without revealing private inputs. It combines:

- Model registry with per-model zk-verifier configuration
- Commit–reveal for optional selective disclosure
- Nullifiers to prevent proof reuse (double-claims)
- ETH and ERC20 reward escrow and payouts

Stack: Hardhat, OpenZeppelin, TypeScript.


## Architecture

High-level components:

- ModelRegistry: On-chain registry of AI models (name, metadata URI, verifier address, active flag)
- PrivacyInference: Job escrow, zk-proof verification, commit–reveal, nullifier tracking, payouts
- IVerifier: Minimal interface for pluggable zk verifiers (e.g., Groth16/PLONK/Semaphore variants)
- MockVerifier: Development-only verifier that always returns true
- Commitment library: Helpers for hashing commitments (salt || data)

Flow overview:

1. A requester registers a model or uses an existing one from ModelRegistry.
2. The requester creates a job in PrivacyInference, depositing ETH or ERC20 reward and including a commitment to their private input.
3. A solver computes the inference off-chain, generates a zk-proof that binds modelId, job commitment, output, and a nullifier to prevent reuse.
4. PrivacyInference verifies the proof against the model's verifier, checks nullifier uniqueness and expected binding, then pays the solver.
5. The requester may optionally reveal the original input and salt for auditability (if desired).

ASCII diagram:

```
Requester                Solver/Prover                Contracts
   | createJob()  ------------------------------>  PrivacyInference
   |   (escrow)                                    |  stores Job
   |                                               |  references ModelRegistry
   |                                               V
   |                                       ModelRegistry
   |                                               |  getVerifier(modelId)
   |<---- events ----------------------------------
   |
   |                    off-chain inference + proof generation (zk)
   |
   | submitInference(jobId, output, nullifier, proof, pubInputs) ---->
   |                                               | verify() w/ IVerifier
   |                                               | check nullifier, binding
   |<----------------- payout (ETH/ERC20) ---------|
```


## Contracts

- contracts/ModelRegistry.sol
  - Register/update models with verifier address and metadata
  - Decentralized; each model has an owner

- contracts/PrivacyInference.sol
  - Create/cancel jobs with ETH or ERC20 escrow
  - Submit zk-proofs to claim rewards
  - Prevents double-claims via nullifiers
  - Optional input reveal via commit–reveal

- contracts/interfaces/IVerifier.sol
  - Generic zk verifier interface: verify(bytes, uint256[])

- contracts/libraries/Commitment.sol
  - Commit hash helpers for bytes or bytes32

- contracts/mock/MockVerifier.sol
  - Dev-only verifier that always returns true

- contracts/mock/MockERC20.sol
  - Simple mintable ERC20 for local testing


## Threat model and privacy

- Privacy at rest: Inputs are not put on-chain; only commitments and hashed linkages are stored.
- Privacy in transit: Proofs reveal only the required binding to modelId, jobId commitment, output and nullifier.
- Trust: Verifier contract must be secure and correctly deployed. Compromised verifiers break soundness.
- Front-running: Jobs include fixed rewards; solver selection is permissionless. Commitments cannot be reversed; revealing is optional.
- Replay attacks: Prevented via nullifiers tracked by the protocol.
- Reentrancy: Payouts protected by ReentrancyGuard and checks-effects-interactions.

See docs/threat-model.md for more detail.


## Getting started

Prerequisites:
- Node.js >= 18
- pnpm/yarn/npm

Install:

- pnpm install
- or yarn install
- or npm install

Build and test:
- pnpm hardhat compile
- pnpm hardhat test

Format/typecheck (optional):
- pnpm tsc --noEmit


## Deploy

Copy .env.example to .env and fill RPC URL and PRIVATE_KEY. Then:

- pnpm hardhat run scripts/deploy.ts --network sepolia

The script deploys ModelRegistry and PrivacyInference and prints addresses.


## Usage examples

1) Register a model
- Call ModelRegistry.registerModel(name, metadataURI, verifier) from any account.

2) Create a job (ETH reward)
- Requester computes commitment = keccak256(salt || encodedInput) off-chain.
- Call PrivacyInference.createJob(modelId, commitment, address(0), amount, expiresAt) with msg.value == amount.

3) Submit inference
- Solver computes output and a zk-proof that binds [jobId, modelId, commitment, output, nullifier].
- Call PrivacyInference.submitInference(jobId, output, nullifier, proof, publicInputs). The first public input must equal keccak256(abi.encode(jobId, modelId, commitment, output, nullifier)).

4) Optional reveal
- Requester can call revealInput(jobId, value, salt) to emit the plaintext input.


## Extending with real zk verifiers

- Replace MockVerifier with a real verifier contract (e.g., Groth16/PLONK generated from Circom/Noir).
- Ensure your circuit’s public inputs include the binding hash computed as keccak256(abi.encode(jobId, modelId, commitment, output, nullifier)).
- Update ModelRegistry to point the model’s verifier to the real verifier address.


## Repository structure

- contracts/
  - interfaces/IVerifier.sol
  - libraries/Commitment.sol
  - mock/MockVerifier.sol, MockERC20.sol
  - ModelRegistry.sol
  - PrivacyInference.sol
- scripts/
  - deploy.ts
- test/
  - ModelRegistry.ts
  - PrivacyInference.ts
- docs/
  - architecture.md
  - threat-model.md
- hardhat.config.ts, package.json, tsconfig.json, .gitignore


## Security and license

- This repo is for research and prototyping. Audit before mainnet use.
- MIT licensed. See LICENSE.
- Vulnerability reporting: see SECURITY.md.
