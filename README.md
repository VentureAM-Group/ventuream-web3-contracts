# VentureAM Web3 Contracts (`v1.0-rc`)

Standalone BEP-20 / EVM smart contract suite developed by **VentureAM Group** (`Divisi 2 — Internasional & Global`, `KBLI 2025: 62193`).  
This repository is **100% standalone** and completely separated from `VentureLedger ERP` and `VentureAM Institutional System`.

- **Production Verification Portal (BSC Mainnet):** [https://ventuream-web3-portal.pt-ventuream.workers.dev/](https://ventuream-web3-portal.pt-ventuream.workers.dev/)
- **Testnet Verification Portal (Google Sites, `v1.0-rc`):** [https://sites.google.com/view/nusantara-utility-verifikasi/full-page-embed](https://sites.google.com/view/nusantara-utility-verifikasi/full-page-embed)
- **CI Status:** Foundry Build & Fuzz (`10/10`, `500` runs) + Slither Static Analysis — **GREEN** (Commit `828ee5b`)

---

## Compiler & Verification Settings

All `v1.0-rc` contracts are compiled and verified on BscScan with identical settings:

| Parameter | Value |
| :--- | :--- |
| Solidity Compiler | `0.8.28+commit.7893614a` |
| EVM Version | `paris` |
| Optimization | `Yes` (`200` runs) |
| License | `MIT` |
| Verification Method | Single File / Concatenated Method |

---

## BSC Mainnet (`Chain ID 56`) — Verified Live

| Component | Address | Notes | BscScan |
| :--- | :--- | :--- | :--- |
| **`NusaUtilityToken` (`NUSA`)** | `0xB23d767c1082509CC79dE71685d365D74A09F75F` | `100,000,000 NUSA` minted to Safe Multisig · Block `142369529` · Tx `0x94da5673c940d54fa0a595de6505428cbe8b90ac5784604ce75b417b33a866f2` | [View](https://bscscan.com/address/0xB23d767c1082509CC79dE71685d365D74A09F75F#code) |
| **`NusaTokenVesting`** | `0x9992d1853FbfdeF2D575bE7152084DA49EcCd4F4` | `startTime = 0`, `cliff = 31536000` (12 mo), `linear = 94608000` (36 mo), `revocable = true` | [View](https://bscscan.com/address/0x9992d1853FbfdeF2D575bE7152084DA49EcCd4F4#code) |
| **`VentureAMWeb3Registry`** | `0x75ca6D314592921c6f33890F3740D304015DDd5F` | SHA-256 / Merkle hash registry (`zero PII on-chain`) | [View](https://bscscan.com/address/0x75ca6D314592921c6f33890F3740D304015DDd5F#code) |
| **Safe Multisig (`2-of-3`)** | `0xe5d5DaAe281Dad0216b2502E8a904A331d24b10d` | `VentureAM-Web3-Admin-Mainnet` (`app.safe.global`) | [View](https://bscscan.com/address/0xe5d5DaAe281Dad0216b2502E8a904A331d24b10d) |
| **Operational Issuer** | `0x9706abbb0f5bf4e25023d52849051d60b40dfd40` | `Web3-Issuer-Ops` (restricted issuer role) | [View](https://bscscan.com/address/0x9706abbb0f5bf4e25023d52849051d60b40dfd40) |

> **On-chain Verification Quick Check:**  
> Open the [Production Verification Portal](https://ventuream-web3-portal.pt-ventuream.workers.dev/), select **BSC Mainnet (`Chain ID 56`)**, and query `0xe5d5DaAe281Dad0216b2502E8a904A331d24b10d` in **Periksa Admin** (`eth_getCode`). Expected result: `Smart Contract / Multisig` (`123 bytes`).

---

## BSC Testnet (`Chain ID 97`) — Verified `v1.0-rc`

| Component | Address | Block | BscScan Testnet |
| :--- | :--- | :--- | :--- |
| **`NusaUtilityToken`** | `0x6e0dd0221d6a822d985254fc5bd127a910a45203` | `151346354` | [View](https://testnet.bscscan.com/address/0x6e0dd0221d6a822d985254fc5bd127a910a45203#code) |
| **`NusaTokenVesting`** | `0x4924F35Dee0B78f06684DD096335554Fc2455DDE` | `151348190` | [View](https://testnet.bscscan.com/address/0x4924F35Dee0B78f06684DD096335554Fc2455DDE#code) |
| **`VentureAMWeb3Registry`** | `0xf2e0443d2581a16eebbbf1c35f744475e3e67756` | `151347425` | [View](https://testnet.bscscan.com/address/0xf2e0443d2581a16eebbbf1c35f744475e3e67756#code) |
| **Safe Multisig (`3-of-3`)** | `0x985A5B542a328f0BfbbF81ed8EDE5C8Ca43E2cd5` | — | [View](https://testnet.bscscan.com/address/0x985A5B542a328f0BfbbF81ed8EDE5C8Ca43E2cd5) |

---

## Architecture & Key Safeguards

- **`NusaUtilityToken`:** Fixed cap (`MAX_SUPPLY = 100,000,000 NUSA`, 18 decimals), 2-step ownership transfer (`transferOwnership` / `acceptOwnership`), circuit-breaker `paused` guard, `increaseAllowance` / `decreaseAllowance` helpers, and strict zero-address checks.
- **`NusaTokenVesting`:** Immutable vesting schedule, `nonReentrant` guard on `release()` and `revoke()`, strict checks-effects-interactions ordering prior to token transfers, and explicit `NothingToRevoke` handling.
- **`VentureAMWeb3Registry`:** Stores only cryptographic hashes (SHA-256 / Merkle roots) with zero personal data (`PII`) stored on-chain. Role separation between Safe Multisig admin and operational issuer.

---

## Local Development & Testing (Foundry)

```bash
forge build
forge test -vvv --fuzz-runs 500
```

---

## Security & Operational Notes

- **Never commit secrets:** Do not store private keys, seed phrases, or personal identity records in this repository.
- **No PII on-chain:** Only cryptographic hashes and contract metadata are recorded on public blockchains.
- **Automated vs. Manual Audits:** Automated Foundry fuzz tests and Slither static analysis have passed in CI. Before distributing tokens carrying material economic value, an independent third-party manual security audit and multi-device/hardware-wallet separation for Safe signers are strongly recommended.

---

## License

MIT — **VentureAM Group** (`Divisi 2 — Internasional & Global`)
