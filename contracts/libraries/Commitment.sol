// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

library Commitment {
    /// @notice Computes commitment = keccak256(salt || data)
    function commit(bytes memory salt, bytes memory data) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked(salt, data));
    }

    /// @notice Computes commitment = keccak256(salt || bytes32)
    function commitBytes32(bytes32 salt, bytes32 data) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked(salt, data));
    }
}
