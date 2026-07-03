// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title IVerifier
/// @notice Minimal verifier interface for zk-proof verification.
interface IVerifier {
    /// @notice Verify a proof with the given public inputs.
    /// @param proof Encoded proof bytes (scheme-specific)
    /// @param publicInputs Array of public inputs (as uint256 field elements)
    /// @return valid True if the proof is valid
    function verify(bytes calldata proof, uint256[] calldata publicInputs) external view returns (bool valid);
}
