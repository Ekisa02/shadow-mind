# Architecture

This document expands the on-chain architecture for privacy-preserving AI inference.

Contracts

- ModelRegistry
  - Stores model metadata and verifier address
  - Any user can register a model; per-model owner can update

- PrivacyInference
  - Job lifecycle: create -> submitInference -> payout or cancel
  - Each job references a modelId and an input commitment
  - zk-verifier checked through the registered model's verifier
  - Nullifier prevents multiple claims with the same proof context

Key bindings in the zk-proof

- The circuit should constrain a public input pubHash such that:
  pubHash == keccak256(abi.encode(jobId, modelId, commitment, output, nullifier))
- The contract recomputes pubHash from transaction params and requires the first public input equals pubHash.

Data model

- Job
  - requester
  - modelId
  - reward: ETH or ERC20
  - commitment: bytes32
  - expiresAt
  - solver (after claim)
  - active flag

- Inference record (event-driven)
  - jobId, modelId, output, nullifier

Security considerations

- Reentrancy: guarded at payout
- Oracle/verifier trust: verifier must be sound and immutable once adopted
- Griefing: requesters may cancel only before claim; expiresAt enables off-chain matching policies
- Replay: nullifier mapping blocks duplicates
