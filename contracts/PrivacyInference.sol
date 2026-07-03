// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {IVerifier} from "./interfaces/IVerifier.sol";
import {ModelRegistry} from "./ModelRegistry.sol";
import {Commitment} from "./libraries/Commitment.sol";

/// @title PrivacyInference
/// @notice Escrows rewards and verifies zk-proofs for privacy-preserving AI inference.
contract PrivacyInference is Pausable, ReentrancyGuard, Ownable {
    using SafeERC20 for IERC20;

    struct Job {
        address requester;
        uint256 modelId;
        address rewardToken; // address(0) for ETH
        uint256 rewardAmount;
        bytes32 commitment;  // commitment to private input
        uint64 expiresAt;    // optional expiry timestamp (0 = no expiry)
        address solver;      // set at claim
        bool active;         // false after claim or cancel
    }

    event JobCreated(uint256 indexed jobId, address indexed requester, uint256 indexed modelId, address rewardToken, uint256 rewardAmount, bytes32 commitment, uint64 expiresAt);
    event JobCancelled(uint256 indexed jobId);
    event InferenceSubmitted(uint256 indexed jobId, uint256 indexed modelId, address indexed solver, bytes32 output, bytes32 nullifier);
    event InputRevealed(uint256 indexed jobId, bytes value, bytes salt);

    ModelRegistry public immutable registry;

    uint256 public jobCount;
    mapping(uint256 => Job) public jobs;
    mapping(bytes32 => bool) public usedNullifier; // prevents double-claims

    constructor(address registry_) Ownable(msg.sender) {
        require(registry_ != address(0), "registry required");
        registry = ModelRegistry(registry_);
    }

    receive() external payable {}

    // ------------------ Job lifecycle ------------------

    function createJob(
        uint256 modelId,
        bytes32 commitment_,
        address rewardToken,
        uint256 rewardAmount,
        uint64 expiresAt
    ) external payable whenNotPaused returns (uint256 jobId) {
        require(commitment_ != bytes32(0), "commit required");
        require(rewardAmount > 0, "reward required");

        // validate model
        ModelRegistry.Model memory m = registry.models(modelId);
        require(m.owner != address(0) && m.active, "model invalid/inactive");

        jobId = ++jobCount;
        jobs[jobId] = Job({
            requester: msg.sender,
            modelId: modelId,
            rewardToken: rewardToken,
            rewardAmount: rewardAmount,
            commitment: commitment_,
            expiresAt: expiresAt,
            solver: address(0),
            active: true
        });

        if (rewardToken == address(0)) {
            require(msg.value == rewardAmount, "bad msg.value");
        } else {
            require(msg.value == 0, "no ETH with ERC20");
            IERC20(rewardToken).safeTransferFrom(msg.sender, address(this), rewardAmount);
        }

        emit JobCreated(jobId, msg.sender, modelId, rewardToken, rewardAmount, commitment_, expiresAt);
    }

    function cancelJob(uint256 jobId) external nonReentrant whenNotPaused {
        Job storage j = jobs[jobId];
        require(j.active, "not active");
        require(j.requester == msg.sender, "not requester");
        require(j.solver == address(0), "already claimed");
        if (j.expiresAt != 0) {
            require(block.timestamp >= j.expiresAt, "not expired yet");
        }
        j.active = false;
        _refund(j);
        emit JobCancelled(jobId);
    }

    /// @notice Submit a zk-proof for a job to claim the reward.
    /// @param jobId Job identifier
    /// @param output Public output commitment (bytes32)
    /// @param nullifier Unique nullifier to prevent replay (bytes32)
    /// @param proof Encoded zk-proof bytes
    /// @param publicInputs Verifier public inputs; first element must equal expected binding hash
    function submitInference(
        uint256 jobId,
        bytes32 output,
        bytes32 nullifier,
        bytes calldata proof,
        uint256[] calldata publicInputs
    ) external nonReentrant whenNotPaused {
        Job storage j = jobs[jobId];
        require(j.active, "not active");
        if (j.expiresAt != 0) {
            require(block.timestamp <= j.expiresAt, "job expired");
        }
        require(!usedNullifier[nullifier], "nullifier used");

        // compute binding hash that must be a public input of the zk-proof
        uint256 expected = uint256(keccak256(abi.encode(jobId, j.modelId, j.commitment, output, nullifier)));
        require(publicInputs.length > 0 && publicInputs[0] == expected, "bad binding");

        // query model's verifier
        address verifier = registry.models(j.modelId).verifier;
        require(verifier != address(0), "verifier missing");
        bool ok = IVerifier(verifier).verify(proof, publicInputs);
        require(ok, "invalid proof");

        usedNullifier[nullifier] = true;
        j.active = false;
        j.solver = msg.sender;

        _payout(j, msg.sender);

        emit InferenceSubmitted(jobId, j.modelId, msg.sender, output, nullifier);
    }

    /// @notice Optional: reveal committed input after the fact.
    function revealInput(uint256 jobId, bytes calldata value, bytes calldata salt) external whenNotPaused {
        Job storage j = jobs[jobId];
        require(j.requester == msg.sender, "not requester");
        require(j.commitment == keccak256(abi.encodePacked(salt, value)), "mismatch");
        emit InputRevealed(jobId, value, salt);
    }

    // ------------------ Admin ------------------

    function pause() external onlyOwner { _pause(); }
    function unpause() external onlyOwner { _unpause(); }

    // ------------------ Internal ------------------

    function _payout(Job storage j, address to) internal {
        if (j.rewardToken == address(0)) {
            (bool sent, ) = to.call{value: j.rewardAmount}("");
            require(sent, "ETH payout fail");
        } else {
            IERC20(j.rewardToken).safeTransfer(to, j.rewardAmount);
        }
    }

    function _refund(Job storage j) internal {
        if (j.rewardToken == address(0)) {
            (bool sent, ) = j.requester.call{value: j.rewardAmount}("");
            require(sent, "ETH refund fail");
        } else {
            IERC20(j.rewardToken).safeTransfer(j.requester, j.rewardAmount);
        }
    }
}
