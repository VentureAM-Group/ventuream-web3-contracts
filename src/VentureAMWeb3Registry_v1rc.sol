// SPDX-License-Identifier: MIT

pragma solidity 0.8.28;



/**

 * @title VentureAMWeb3Registry (v1.0-rc — Hardened Pre-Mainnet)

 * @notice Standalone, non-custodial, non-financial blockchain registry

 *         (KBLI 2025: 62193) for VentureAM Group — International Division.

 * @dev    Completely independent from VentureLedger ERP.

 *         Stores ONLY cryptographic SHA-256 digests and Merkle roots (Zero-PII).

 *

 * Hardening Upgrades vs. Testnet v0:

 *   - Locked compiler pragma `0.8.28` (removes floating pragma & 0.8.34 warnings).

 *   - 2-step admin handover (`transferAdmin` -> `acceptAdmin`) for Safe Multisig safety.

 *   - Strict role separation: only explicitly authorized issuers may anchor/revoke.

 *   - Merkle proof depth cap (`MAX_PROOF_DEPTH = 64`) against oversized calldata.

 *   - Lightweight on-chain counters (`totalRecords`, `totalBatches`) for monitoring.

 *   - Compatible read ABI with VentureAM Web3 Verification Portal.

 */

contract VentureAMWeb3Registry {

    // -------------------------------------------------------------------------

    // Constants

    // -------------------------------------------------------------------------

    uint256 public constant MAX_PROOF_DEPTH = 64;



    // -------------------------------------------------------------------------

    // Errors

    // -------------------------------------------------------------------------

    error Unauthorized();

    error ContractPaused();

    error InvalidHash();

    error InvalidAddress();

    error AlreadyAnchored(bytes32 recordHash);

    error NotFound(bytes32 recordHash);

    error AlreadyRevoked(bytes32 recordHash);

    error ProofTooDeep(uint256 length, uint256 maxAllowed);

    error SameState();



    // -------------------------------------------------------------------------

    // Types

    // -------------------------------------------------------------------------

    struct RecordAnchor {

        bytes32 namespaceHash;

        bytes32 categoryHash;

        address issuer;

        uint64 anchoredAt;

        bool revoked;

        bytes32 reasonHash;

    }



    struct MerkleBatch {

        bytes32 merkleRoot;

        bytes32 namespaceHash;

        bytes32 batchTagHash;

        address issuer;

        uint64 anchoredAt;

        uint32 leafCount;

    }



    // -------------------------------------------------------------------------

    // Storage

    // -------------------------------------------------------------------------

    address public admin;        // Safe Multisig (2-of-3 / 3-of-5) recommended

    address public pendingAdmin; // 2-step admin transfer target

    bool public paused;



    uint256 public totalRecords;

    uint256 public totalBatches;



    mapping(address => bool) public authorizedIssuers;

    mapping(bytes32 => RecordAnchor) private _records;

    mapping(bytes32 => MerkleBatch) private _batches;



    // -------------------------------------------------------------------------

    // Events

    // -------------------------------------------------------------------------

    event AdminTransferProposed(address indexed currentAdmin, address indexed pendingAdmin);

    event AdminTransferred(address indexed previousAdmin, address indexed newAdmin);

    event IssuerUpdated(address indexed issuer, bool allowed);

    event PauseStateChanged(bool isPaused);



    event RecordAnchored(

        bytes32 indexed recordHash,

        bytes32 indexed namespaceHash,

        bytes32 indexed categoryHash,

        address issuer,

        uint64 anchoredAt

    );



    event RecordRevoked(

        bytes32 indexed recordHash,

        address indexed revokedBy,

        bytes32 reasonHash,

        uint64 revokedAt

    );



    event MerkleBatchAnchored(

        bytes32 indexed merkleRoot,

        bytes32 indexed namespaceHash,

        bytes32 batchTagHash,

        uint32 leafCount,

        address issuer,

        uint64 anchoredAt

    );



    // -------------------------------------------------------------------------

    // Modifiers

    // -------------------------------------------------------------------------

    modifier onlyAdmin() {

        if (msg.sender != admin) revert Unauthorized();

        _;

    }



    modifier onlyIssuer() {

        if (!authorizedIssuers[msg.sender]) revert Unauthorized();

        _;

    }



    modifier whenNotPaused() {

        if (paused) revert ContractPaused();

        _;

    }



    // -------------------------------------------------------------------------

    // Constructor

    // -------------------------------------------------------------------------

    constructor(address initialAdmin, address initialIssuer) {

        if (initialAdmin == address(0)) revert InvalidAddress();

        admin = initialAdmin;

        emit AdminTransferred(address(0), initialAdmin);



        if (initialIssuer != address(0)) {

            authorizedIssuers[initialIssuer] = true;

            emit IssuerUpdated(initialIssuer, true);

        }

    }



    // -------------------------------------------------------------------------

    // Governance Controls (2-Step Admin Handover)

    // -------------------------------------------------------------------------

    function transferAdmin(address newAdmin) external onlyAdmin {

        if (newAdmin == address(0)) revert InvalidAddress();

        pendingAdmin = newAdmin;

        emit AdminTransferProposed(admin, newAdmin);

    }



    function acceptAdmin() external {

        if (msg.sender != pendingAdmin) revert Unauthorized();

        address prev = admin;

        admin = pendingAdmin;

        pendingAdmin = address(0);

        emit AdminTransferred(prev, admin);

    }



    function cancelPendingAdmin() external onlyAdmin {

        pendingAdmin = address(0);

        emit AdminTransferProposed(admin, address(0));

    }



    function setIssuer(address issuer, bool allowed) external onlyAdmin {

        if (issuer == address(0)) revert InvalidAddress();

        if (authorizedIssuers[issuer] == allowed) revert SameState();

        authorizedIssuers[issuer] = allowed;

        emit IssuerUpdated(issuer, allowed);

    }



    function setPaused(bool isPaused) external onlyAdmin {

        if (paused == isPaused) revert SameState();

        paused = isPaused;

        emit PauseStateChanged(isPaused);

    }



    // -------------------------------------------------------------------------

    // Core Registry Functions (Authorized Operational Issuer Only)

    // -------------------------------------------------------------------------

    function anchorRecord(

        bytes32 recordHash,

        bytes32 namespaceHash,

        bytes32 categoryHash

    ) external onlyIssuer whenNotPaused {

        if (recordHash == bytes32(0) || namespaceHash == bytes32(0)) revert InvalidHash();

        if (_records[recordHash].anchoredAt != 0) revert AlreadyAnchored(recordHash);



        uint64 ts = uint64(block.timestamp);

        _records[recordHash] = RecordAnchor({

            namespaceHash: namespaceHash,

            categoryHash: categoryHash,

            issuer: msg.sender,

            anchoredAt: ts,

            revoked: false,

            reasonHash: bytes32(0)

        });



        unchecked {

            totalRecords += 1;

        }



        emit RecordAnchored(recordHash, namespaceHash, categoryHash, msg.sender, ts);

    }



    function revokeRecord(bytes32 recordHash, bytes32 reasonHash) external onlyIssuer whenNotPaused {

        RecordAnchor storage rec = _records[recordHash];

        if (rec.anchoredAt == 0) revert NotFound(recordHash);

        if (rec.revoked) revert AlreadyRevoked(recordHash);



        rec.revoked = true;

        rec.reasonHash = reasonHash;

        emit RecordRevoked(recordHash, msg.sender, reasonHash, uint64(block.timestamp));

    }



    function anchorMerkleRoot(

        bytes32 merkleRoot,

        bytes32 namespaceHash,

        bytes32 batchTagHash,

        uint32 leafCount

    ) external onlyIssuer whenNotPaused {

        if (merkleRoot == bytes32(0) || namespaceHash == bytes32(0) || leafCount == 0) revert InvalidHash();

        if (_batches[merkleRoot].anchoredAt != 0) revert AlreadyAnchored(merkleRoot);



        uint64 ts = uint64(block.timestamp);

        _batches[merkleRoot] = MerkleBatch({

            merkleRoot: merkleRoot,

            namespaceHash: namespaceHash,

            batchTagHash: batchTagHash,

            issuer: msg.sender,

            anchoredAt: ts,

            leafCount: leafCount

        });



        unchecked {

            totalBatches += 1;

        }



        emit MerkleBatchAnchored(merkleRoot, namespaceHash, batchTagHash, leafCount, msg.sender, ts);

    }



    // -------------------------------------------------------------------------

    // Public Verification Views (Gas-free off-chain reads)

    // -------------------------------------------------------------------------

    function verifyRecord(bytes32 recordHash)

        external

        view

        returns (

            bool exists,

            bool isRevoked,

            uint64 anchoredAt,

            address issuer,

            bytes32 namespaceHash,

            bytes32 categoryHash

        )

    {

        RecordAnchor memory rec = _records[recordHash];

        if (rec.anchoredAt == 0) {

            return (false, false, 0, address(0), bytes32(0), bytes32(0));

        }

        return (true, rec.revoked, rec.anchoredAt, rec.issuer, rec.namespaceHash, rec.categoryHash);

    }



    function verifyMerkleProof(

        bytes32 root,

        bytes32 leaf,

        bytes32[] calldata proof

    ) external view returns (bool valid) {

        if (proof.length > MAX_PROOF_DEPTH) revert ProofTooDeep(proof.length, MAX_PROOF_DEPTH);

        if (_batches[root].anchoredAt == 0) return false;

        bytes32 computed = leaf;

        for (uint256 i = 0; i < proof.length; ) {

            bytes32 sibling = proof[i];

            if (computed <= sibling) {

                computed = sha256(abi.encodePacked(computed, sibling));

            } else {

                computed = sha256(abi.encodePacked(sibling, computed));

            }

            unchecked {

                ++i;

            }

        }

        return computed == root;

    }



    function getBatch(bytes32 merkleRoot) external view returns (MerkleBatch memory) {

        return _batches[merkleRoot];

    }

}

