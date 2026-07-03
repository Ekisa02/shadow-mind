// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IVerifier} from "./interfaces/IVerifier.sol";

/// @title ModelRegistry
/// @notice Decentralized registry for AI models with zk-verifier configuration.
contract ModelRegistry {
    struct Model {
        address owner;         // model owner/registrant
        address verifier;      // zk verifier contract
        string name;           // human-readable model name
        string metadataURI;    // off-chain metadata (e.g., IPFS, HTTPS)
        bool active;           // availability flag
    }

    event ModelRegistered(uint256 indexed modelId, address indexed owner, address verifier, string name, string metadataURI);
    event ModelUpdated(uint256 indexed modelId, address indexed owner, address verifier, string name, string metadataURI);
    event ModelActiveChanged(uint256 indexed modelId, bool active);

    uint256 public modelCount;
    mapping(uint256 => Model) public models;

    modifier onlyModelOwner(uint256 modelId) {
        require(models[modelId].owner == msg.sender, "not model owner");
        _;
    }

    function registerModel(string memory name, string memory metadataURI, address verifier) external returns (uint256 modelId) {
        require(verifier != address(0), "verifier required");
        modelId = ++modelCount;
        models[modelId] = Model({
            owner: msg.sender,
            verifier: verifier,
            name: name,
            metadataURI: metadataURI,
            active: true
        });
        emit ModelRegistered(modelId, msg.sender, verifier, name, metadataURI);
    }

    function setVerifier(uint256 modelId, address verifier) external onlyModelOwner(modelId) {
        require(verifier != address(0), "verifier required");
        Model storage m = models[modelId];
        m.verifier = verifier;
        emit ModelUpdated(modelId, m.owner, m.verifier, m.name, m.metadataURI);
    }

    function setMetadata(uint256 modelId, string memory name, string memory metadataURI) external onlyModelOwner(modelId) {
        Model storage m = models[modelId];
        m.name = name;
        m.metadataURI = metadataURI;
        emit ModelUpdated(modelId, m.owner, m.verifier, m.name, m.metadataURI);
    }

    function setActive(uint256 modelId, bool active) external onlyModelOwner(modelId) {
        models[modelId].active = active;
        emit ModelActiveChanged(modelId, active);
    }

    function getModel(uint256 modelId) external view returns (Model memory) {
        return models[modelId];
    }
}
