// SPDX-License-Identifier: MIT

pragma solidity 0.8.28;



import "../src/VentureAMWeb3Registry_v1rc.sol";

import "../src/NusaTokenVesting_v1rc.sol";

import "../src/NusaUtilityToken_v1rc.sol";



// Minimal built-in Foundry cheatcode interface (zero external submodule needed)

interface Vm {

    function prank(address msgSender) external;

    function warp(uint256 newTimestamp) external;

    function expectRevert(bytes4 revertData) external;

    function expectRevert(bytes calldata revertData) external;

}



contract VentureAMWeb3SuiteTest {

    Vm private constant vm = Vm(address(uint160(uint256(keccak256("hevm cheat code")))));



    address private constant MULTISIG_ADMIN = address(0xA11CE);

    address private constant OPS_ISSUER = address(0xB0B);

    address private constant TREASURY = address(0xC0FFEE);

    address private constant BENEFICIARY = address(0xD00D);

    address private constant ATTACKER = address(0xBAD);

    address private constant NEW_MULTISIG = address(0xCAFE);



    VentureAMWeb3Registry private registry;

    NusaUtilityToken private token;

    NusaTokenVesting private vesting;



    bytes32 private NS_CERTS;

    bytes32 private CAT_DOC;

    bytes32 private DOC_001;



    function setUp() public {

        NS_CERTS = sha256("VENTUREAM_CERTS");

        CAT_DOC = sha256("DOCUMENT_PROOF");

        DOC_001 = sha256("VENTUREAM-TESTNET-DOC-001");

        vm.warp(1_798_500_000);

        registry = new VentureAMWeb3Registry(MULTISIG_ADMIN, OPS_ISSUER);

        token = new NusaUtilityToken(MULTISIG_ADMIN, TREASURY);

        vesting = new NusaTokenVesting(

            MULTISIG_ADMIN,

            address(token),

            BENEFICIARY,

            0,        // startTimestamp = now

            365 days, // 12 months cliff

            1095 days,// 36 months linear

            true      // revocable

        );

    }



    // -------------------------------------------------------------------------

    // 1. VentureAMWeb3Registry_v1rc Tests

    // -------------------------------------------------------------------------

    function testRegistry_StrictIssuerSeparation() public {

        // Even admin cannot anchor unless explicitly authorized as issuer

        vm.prank(MULTISIG_ADMIN);

        vm.expectRevert(VentureAMWeb3Registry.Unauthorized.selector);

        registry.anchorRecord(DOC_001, NS_CERTS, CAT_DOC);



        // Unauthorized attacker blocked

        vm.prank(ATTACKER);

        vm.expectRevert(VentureAMWeb3Registry.Unauthorized.selector);

        registry.anchorRecord(DOC_001, NS_CERTS, CAT_DOC);



        // Authorized operational issuer succeeds

        vm.prank(OPS_ISSUER);

        registry.anchorRecord(DOC_001, NS_CERTS, CAT_DOC);



        (bool exists, bool isRevoked, uint64 ts, address issuer,,) = registry.verifyRecord(DOC_001);

        require(exists && !isRevoked && ts > 0 && issuer == OPS_ISSUER, "anchor verify failed");

        require(registry.totalRecords() == 1, "totalRecords mismatch");

    }



    function testRegistry_TwoStepAdminHandover() public {

        vm.prank(MULTISIG_ADMIN);

        registry.transferAdmin(NEW_MULTISIG);

        require(registry.pendingAdmin() == NEW_MULTISIG, "pendingAdmin mismatch");

        require(registry.admin() == MULTISIG_ADMIN, "admin changed too early");



        // Random attacker cannot accept

        vm.prank(ATTACKER);

        vm.expectRevert(VentureAMWeb3Registry.Unauthorized.selector);

        registry.acceptAdmin();



        // Pending admin accepts

        vm.prank(NEW_MULTISIG);

        registry.acceptAdmin();

        require(registry.admin() == NEW_MULTISIG, "admin not transferred");

        require(registry.pendingAdmin() == address(0), "pendingAdmin not cleared");

    }



    function testRegistry_RevokeAndPauseGuards() public {

        vm.prank(OPS_ISSUER);

        registry.anchorRecord(DOC_001, NS_CERTS, CAT_DOC);



        bytes32 reason = sha256("SUPERSEDED");

        vm.prank(OPS_ISSUER);

        registry.revokeRecord(DOC_001, reason);



        (, bool isRevoked,,,,) = registry.verifyRecord(DOC_001);

        require(isRevoked, "record should be revoked");



        bytes32 reasonAgain = sha256("AGAIN");

        vm.prank(OPS_ISSUER);

        vm.expectRevert(abi.encodeWithSelector(VentureAMWeb3Registry.AlreadyRevoked.selector, DOC_001));

        registry.revokeRecord(DOC_001, reasonAgain);



        vm.prank(MULTISIG_ADMIN);

        registry.setPaused(true);



        vm.prank(MULTISIG_ADMIN);

        vm.expectRevert(VentureAMWeb3Registry.SameState.selector);

        registry.setPaused(true);



        bytes32 doc002 = sha256("DOC-002");

        vm.prank(OPS_ISSUER);

        vm.expectRevert(VentureAMWeb3Registry.ContractPaused.selector);

        registry.anchorRecord(doc002, NS_CERTS, CAT_DOC);

    }



    function testRegistry_MerkleProofAndDepthGuard() public {

        bytes32 leafA = sha256("LEAF-A");

        bytes32 leafB = sha256("LEAF-B");

        bytes32 root = leafA <= leafB

            ? sha256(abi.encodePacked(leafA, leafB))

            : sha256(abi.encodePacked(leafB, leafA));



        bytes32 batchTag = sha256("BATCH-TEST");

        vm.prank(OPS_ISSUER);

        registry.anchorMerkleRoot(root, NS_CERTS, batchTag, 2);

        require(registry.totalBatches() == 1, "totalBatches mismatch");



        bytes32[] memory proof = new bytes32[](1);

        proof[0] = leafB;

        require(registry.verifyMerkleProof(root, leafA, proof), "valid proof rejected");

        require(!registry.verifyMerkleProof(root, sha256("TAMPER"), proof), "tampered proof accepted");



        bytes32[] memory deepProof = new bytes32[](65);

        vm.expectRevert(

            abi.encodeWithSelector(VentureAMWeb3Registry.ProofTooDeep.selector, uint256(65), uint256(64))

        );

        registry.verifyMerkleProof(root, leafA, deepProof);

    }



    function testFuzz_RegistryAnchorVerify(bytes32 randomHash) public {

        if (randomHash == bytes32(0)) return;

        vm.prank(OPS_ISSUER);

        registry.anchorRecord(randomHash, NS_CERTS, CAT_DOC);

        (bool exists, bool isRevoked,,,,) = registry.verifyRecord(randomHash);

        require(exists && !isRevoked, "fuzz anchor failed");

    }



    // -------------------------------------------------------------------------

    // 2. NusaUtilityToken_v1rc Tests

    // -------------------------------------------------------------------------

    function testToken_FixedCapAndSeparateOwner() public {

        require(token.totalSupply() == token.MAX_SUPPLY(), "supply mismatch");

        require(token.balanceOf(TREASURY) == token.MAX_SUPPLY(), "treasury balance mismatch");

        require(token.getOwner() == MULTISIG_ADMIN, "owner mismatch");

    }



    function testToken_AllowanceHelpersAndBurn() public {

        vm.prank(TREASURY);

        token.approve(OPS_ISSUER, 100 ether);

        vm.prank(TREASURY);

        token.increaseAllowance(OPS_ISSUER, 50 ether);

        require(token.allowance(TREASURY, OPS_ISSUER) == 150 ether, "increaseAllowance failed");



        vm.prank(TREASURY);

        token.decreaseAllowance(OPS_ISSUER, 25 ether);

        require(token.allowance(TREASURY, OPS_ISSUER) == 125 ether, "decreaseAllowance failed");



        vm.prank(TREASURY);

        token.burn(1_000 ether);

        require(token.totalSupply() == token.MAX_SUPPLY() - 1_000 ether, "burn mismatch");

    }



    function testFuzz_TokenTransfer(uint96 amount) public {

        uint256 sendAmt = uint256(amount) % token.MAX_SUPPLY();

        vm.prank(TREASURY);

        token.transfer(BENEFICIARY, sendAmt);

        require(token.balanceOf(BENEFICIARY) == sendAmt, "fuzz transfer recipient mismatch");

        require(token.balanceOf(TREASURY) == token.MAX_SUPPLY() - sendAmt, "fuzz transfer sender mismatch");

    }



    // -------------------------------------------------------------------------

    // 3. NusaTokenVesting_v1rc Tests

    // -------------------------------------------------------------------------

    function testVesting_CliffLinearAndRevoke() public {

        uint256 alloc = 10_000 ether;

        vm.prank(TREASURY);

        token.transfer(address(vesting), alloc);



        // Before cliff: revert

        vm.expectRevert(NusaTokenVesting.NothingToRelease.selector);

        vesting.release();



        // Advance to cliff + 1/3 linear duration

        vm.warp(vesting.cliffEnd() + (1095 days / 3));

        uint256 expectedVested = vesting.vestedAmount(uint64(block.timestamp));

        require(expectedVested > 3_300 ether && expectedVested < 3_400 ether, "unexpected vested amount");



        // Owner revokes: unvested returns to owner, vested remains claimable!

        vm.prank(MULTISIG_ADMIN);

        vesting.revoke();



        uint256 ownerReturned = token.balanceOf(MULTISIG_ADMIN);

        require(ownerReturned == alloc - expectedVested, "unvested return mismatch");



        vesting.release();

        require(token.balanceOf(BENEFICIARY) == expectedVested, "beneficiary vested claim mismatch");

    }



    function testVesting_TwoStepOwnership() public {

        vm.prank(MULTISIG_ADMIN);

        vesting.transferOwnership(NEW_MULTISIG);

        vm.prank(NEW_MULTISIG);

        vesting.acceptOwnership();

        require(vesting.owner() == NEW_MULTISIG, "vesting ownership transfer failed");

    }

}

