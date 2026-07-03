# Threat Model

Assets
- Escrowed ETH and ERC20 rewards
- Privacy of requesters' inputs
- Integrity of inference claims

Adversaries
- Malicious solvers attempting to claim rewards without valid proofs or by replaying proofs
- Malicious requesters attempting to grief solvers or extract inputs
- External attackers exploiting payout reentrancy or verifier weaknesses

Trust assumptions
- The verifier contract is correct and secure
- Off-chain proof systems are sound and trusted by integrators

Threats and mitigations

- Replay/double-spend of proofs: nullifiers tracked on-chain
- Front-running solver submissions: benign; rewards are fixed, the first valid proof wins
- Payout reentrancy: protected via ReentrancyGuard and CEI
- Input leakage: inputs are never published on-chain; optional reveal is opt-in
- Model tampering: each model has an owner; users should rely only on trusted modelIds
