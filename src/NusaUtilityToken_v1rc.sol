// SPDX-License-Identifier: MIT

pragma solidity 0.8.28;



/**

 * @title NusaUtilityToken (v1.0-rc — Hardened Pre-Mainnet Candidate)

 * @notice Standalone BEP-20 / ERC-20 fixed-cap utility token candidate

 *         for Nusantara Web3 Platform (KBLI 2025: 62193).

 *

 *         COMPLIANCE HOLD:

 *         Do NOT deploy publicly or offer commercially on Mainnet until

 *         independent third-party smart contract audit AND formal OJK

 *         regulatory review (POJK No. 23/2025 & PADK OJK No. 3/2026)

 *         are completed.

 *

 * Hardening Upgrades vs. Testnet v0:

 *   - Locked compiler pragma `0.8.28`.

 *   - Explicit `initialOwner` (Safe Multisig) separated from `initialTreasury`.

 *   - 2-step ownership transfer (`transferOwnership` -> `acceptOwnership`).

 *   - Added `increaseAllowance` / `decreaseAllowance` helpers.

 *   - No-op guard on `setPaused`, strict zero-address checks, 0% tax, no mint.

 */

contract NusaUtilityToken {

    // -------------------------------------------------------------------------

    // Token Metadata (BEP-20 / ERC-20)

    // -------------------------------------------------------------------------

    string public constant name = "Nusantara Utility Token";

    string public constant symbol = "NUSA";

    uint8 public constant decimals = 18;



    uint256 public constant MAX_SUPPLY = 100_000_000 * 10 ** uint256(decimals);

    uint256 public totalSupply;



    // -------------------------------------------------------------------------

    // Governance & Circuit Breaker

    // -------------------------------------------------------------------------

    address public owner;

    address public pendingOwner;

    bool public paused;



    mapping(address => uint256) private _balances;

    mapping(address => mapping(address => uint256)) private _allowances;



    // -------------------------------------------------------------------------

    // Events

    // -------------------------------------------------------------------------

    event Transfer(address indexed from, address indexed to, uint256 value);

    event Approval(address indexed owner, address indexed spender, uint256 value);

    event OwnershipTransferProposed(address indexed currentOwner, address indexed pendingOwner);

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    event Paused(bool isPaused);



    // -------------------------------------------------------------------------

    // Errors

    // -------------------------------------------------------------------------

    error Unauthorized();

    error ContractPaused();

    error InvalidAddress();

    error SameState();

    error InsufficientBalance(uint256 available, uint256 required);

    error InsufficientAllowance(uint256 available, uint256 required);



    // -------------------------------------------------------------------------

    // Modifiers

    // -------------------------------------------------------------------------

    modifier onlyOwner() {

        if (msg.sender != owner) revert Unauthorized();

        _;

    }



    modifier whenNotPaused() {

        if (paused) revert ContractPaused();

        _;

    }



    // -------------------------------------------------------------------------

    // Constructor (Separates Multisig Owner from Initial Treasury)

    // -------------------------------------------------------------------------

    constructor(address initialOwner, address initialTreasury) {

        if (initialOwner == address(0) || initialTreasury == address(0)) {

            revert InvalidAddress();

        }

        owner = initialOwner;

        emit OwnershipTransferred(address(0), initialOwner);



        totalSupply = MAX_SUPPLY;

        _balances[initialTreasury] = MAX_SUPPLY;

        emit Transfer(address(0), initialTreasury, MAX_SUPPLY);

    }



    // -------------------------------------------------------------------------

    // BEP-20 / ERC-20 Views

    // -------------------------------------------------------------------------

    function getOwner() external view returns (address) {

        return owner;

    }



    function balanceOf(address account) external view returns (uint256) {

        return _balances[account];

    }



    function allowance(address tokenOwner, address spender) external view returns (uint256) {

        return _allowances[tokenOwner][spender];

    }



    // -------------------------------------------------------------------------

    // Core Transfers & Approvals

    // -------------------------------------------------------------------------

    function transfer(address to, uint256 value) external whenNotPaused returns (bool) {

        _transfer(msg.sender, to, value);

        return true;

    }



    function approve(address spender, uint256 value) external whenNotPaused returns (bool) {

        if (spender == address(0)) revert InvalidAddress();

        _allowances[msg.sender][spender] = value;

        emit Approval(msg.sender, spender, value);

        return true;

    }



    function increaseAllowance(address spender, uint256 addedValue) external whenNotPaused returns (bool) {

        if (spender == address(0)) revert InvalidAddress();

        uint256 newAllowance = _allowances[msg.sender][spender] + addedValue;

        _allowances[msg.sender][spender] = newAllowance;

        emit Approval(msg.sender, spender, newAllowance);

        return true;

    }



    function decreaseAllowance(address spender, uint256 subtractedValue) external whenNotPaused returns (bool) {

        if (spender == address(0)) revert InvalidAddress();

        uint256 currentAllowance = _allowances[msg.sender][spender];

        if (currentAllowance < subtractedValue) {

            revert InsufficientAllowance(currentAllowance, subtractedValue);

        }

        unchecked {

            _allowances[msg.sender][spender] = currentAllowance - subtractedValue;

        }

        emit Approval(msg.sender, spender, _allowances[msg.sender][spender]);

        return true;

    }



    function transferFrom(address from, address to, uint256 value) external whenNotPaused returns (bool) {

        uint256 currentAllowance = _allowances[from][msg.sender];

        if (currentAllowance < value) revert InsufficientAllowance(currentAllowance, value);

        unchecked {

            _allowances[from][msg.sender] = currentAllowance - value;

        }

        emit Approval(from, msg.sender, _allowances[from][msg.sender]);

        _transfer(from, to, value);

        return true;

    }



    function burn(uint256 value) external whenNotPaused {

        uint256 bal = _balances[msg.sender];

        if (bal < value) revert InsufficientBalance(bal, value);

        unchecked {

            _balances[msg.sender] = bal - value;

            totalSupply -= value;

        }

        emit Transfer(msg.sender, address(0), value);

    }



    // -------------------------------------------------------------------------

    // Governance (2-Step Ownership Handover)

    // -------------------------------------------------------------------------

    function setPaused(bool isPaused) external onlyOwner {

        if (paused == isPaused) revert SameState();

        paused = isPaused;

        emit Paused(isPaused);

    }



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

    // Internal Helper

    // -------------------------------------------------------------------------

    function _transfer(address from, address to, uint256 value) internal {

        if (from == address(0) || to == address(0)) revert InvalidAddress();

        uint256 bal = _balances[from];

        if (bal < value) revert InsufficientBalance(bal, value);

        unchecked {

            _balances[from] = bal - value;

            _balances[to] += value;

        }

        emit Transfer(from, to, value);

    }

}

