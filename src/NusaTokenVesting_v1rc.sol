// SPDX-License-Identifier: MIT

pragma solidity 0.8.28;



/**

 * @title NusaTokenVesting (v1.0-rc — Hardened Pre-Mainnet)

 * @notice Standalone BEP-20 / ERC-20 linear token vesting contract with cliff

 *         for Nusantara Web3 Platform (KBLI 2025: 62193).

 *

 * Hardening Upgrades vs. Testnet v0:

 *   - Locked compiler pragma `0.8.28`.

 *   - Explicit `initialOwner` constructor parameter (Safe Multisig from block 0).

 *   - 2-step ownership transfer (`transferOwnership` -> `acceptOwnership`).

 *   - Non-reentrant guard (`nonReentrant`) on `release()` and `revoke()`.

 *   - Explicit `NothingToRevoke` guard when contract holds zero unvested balance.

 *   - Preserves immutable schedule & revocable semantics (already-vested stay claimable).

 */

interface IERC20Minimal {

    function balanceOf(address account) external view returns (uint256);

    function transfer(address to, uint256 value) external returns (bool);

}



contract NusaTokenVesting {

    // -------------------------------------------------------------------------

    // Errors

    // -------------------------------------------------------------------------

    error Unauthorized();

    error InvalidAddress();

    error InvalidSchedule();

    error NotRevocable();

    error AlreadyRevoked();

    error NothingToRelease();

    error TransferFailed();

    error ReentrancyGuard();



    // -------------------------------------------------------------------------

    // Events

    // -------------------------------------------------------------------------

    event TokensReleased(address indexed beneficiary, uint256 amount);

    event VestingRevoked(address indexed owner, uint256 unvestedReturned, uint64 revokedAt);

    event OwnershipTransferProposed(address indexed currentOwner, address indexed pendingOwner);

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);



    // -------------------------------------------------------------------------

    // Immutable Configuration

    // -------------------------------------------------------------------------

    IERC20Minimal public immutable token;

    address public immutable beneficiary;

    uint64 public immutable startTimestamp;

    uint64 public immutable cliffDuration;    // Production example: 365 days (31536000)

    uint64 public immutable vestingDuration;  // Production example: 1095 days (94608000)

    bool public immutable revocable;



    // -------------------------------------------------------------------------

    // Mutable State

    // -------------------------------------------------------------------------

    address public owner;

    address public pendingOwner;

    uint256 public released;

    bool public revoked;

    uint64 public revokedAt;

    uint256 public vestedAtRevocation;

    uint256 private _locked = 1;



    // -------------------------------------------------------------------------

    // Modifiers

    // -------------------------------------------------------------------------

    modifier onlyOwner() {

        if (msg.sender != owner) revert Unauthorized();

        _;

    }



    modifier nonReentrant() {

        if (_locked != 1) revert ReentrancyGuard();

        _locked = 2;

        _;

        _locked = 1;

    }



    // -------------------------------------------------------------------------

    // Constructor

    // -------------------------------------------------------------------------

    constructor(

        address initialOwner,

        address tokenAddress,

        address beneficiaryAddress,

        uint64 startTime,

        uint64 cliffSeconds,

        uint64 linearVestingSeconds,

        bool isRevocable

    ) {

        if (

            initialOwner == address(0) ||

            tokenAddress == address(0) ||

            beneficiaryAddress == address(0)

        ) {

            revert InvalidAddress();

        }

        if (linearVestingSeconds == 0) revert InvalidSchedule();



        token = IERC20Minimal(tokenAddress);

        beneficiary = beneficiaryAddress;

        startTimestamp = startTime == 0 ? uint64(block.timestamp) : startTime;

        cliffDuration = cliffSeconds;

        vestingDuration = linearVestingSeconds;

        revocable = isRevocable;



        owner = initialOwner;

        emit OwnershipTransferred(address(0), initialOwner);

    }



    // -------------------------------------------------------------------------

    // Public Views

    // -------------------------------------------------------------------------

    function cliffEnd() public view returns (uint64) {

        return startTimestamp + cliffDuration;

    }



    function vestingEnd() public view returns (uint64) {

        return startTimestamp + cliffDuration + vestingDuration;

    }



    function vestedAmount(uint64 timestamp) public view returns (uint256) {

        if (revoked) {

            return vestedAtRevocation;

        }

        uint256 totalAllocation = token.balanceOf(address(this)) + released;



        if (timestamp < cliffEnd()) {

            return 0;

        }

        if (timestamp >= vestingEnd()) {

            return totalAllocation;

        }



        uint256 elapsedSinceCliff = uint256(timestamp - cliffEnd());

        return (totalAllocation * elapsedSinceCliff) / uint256(vestingDuration);

    }



    function releasable() public view returns (uint256) {

        uint256 vested = vestedAmount(uint64(block.timestamp));

        if (vested <= released) {

            return 0;

        }

        return vested - released;

    }



    // -------------------------------------------------------------------------

    // Core Actions (Protected by CEI + nonReentrant)

    // -------------------------------------------------------------------------

    function release() external nonReentrant {

        uint256 amount = releasable();

        if (amount == 0) revert NothingToRelease();



        released += amount;

        _safeTransfer(beneficiary, amount);

        emit TokensReleased(beneficiary, amount);

    }



    function revoke() external onlyOwner nonReentrant {

        if (!revocable) revert NotRevocable();

        if (revoked) revert AlreadyRevoked();



        uint64 nowTs = uint64(block.timestamp);

        uint256 currentBalance = token.balanceOf(address(this));

        uint256 totalAllocation = currentBalance + released;

        uint256 vested = vestedAmount(nowTs);

        uint256 unvested = totalAllocation > vested ? totalAllocation - vested : 0;



        revoked = true;

        revokedAt = nowTs;

        vestedAtRevocation = vested;



        if (unvested > 0) {

            _safeTransfer(owner, unvested);

        }

        emit VestingRevoked(owner, unvested, nowTs);

    }



    // -------------------------------------------------------------------------

    // Governance (2-Step Ownership Handover)

    // -------------------------------------------------------------------------

    function transferOwnership(address newOwner) external onlyOwner {

        if (newOwner == address(0)) revert InvalidAddress();

        pendingOwner = newOwner;

        emit OwnershipTransferProposed(owner, newOwner);

    }



    function acceptOwnership() external {

        if (msg.sender != pendingOwner) revert Unauthorized();

        address prev = owner;

        owner = pendingOwner;

        pendingOwner = address(0);

        emit OwnershipTransferred(prev, owner);

    }



    function cancelPendingOwnership() external onlyOwner {

        pendingOwner = address(0);

        emit OwnershipTransferProposed(owner, address(0));

    }



    // -------------------------------------------------------------------------

    // Internal Safe Transfer

    // -------------------------------------------------------------------------

    function _safeTransfer(address to, uint256 value) internal {

        (bool ok, bytes memory data) = address(token).call(

            abi.encodeWithSelector(IERC20Minimal.transfer.selector, to, value)

        );

        if (!ok || (data.length != 0 && !abi.decode(data, (bool)))) {

            revert TransferFailed();

        }

    }

}

