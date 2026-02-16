# Vesting Airdrop Vault

[![Solidity](https://img.shields.io/badge/Solidity-0.8.24-blue)](https://docs.soliditylang.org/)
[![Foundry](https://img.shields.io/badge/Foundry-Forge-lightgrey)](https://github.com/foundry-rs/foundry)
[![License](https://img.shields.io/badge/License-MIT-green)](LICENSE)

Professional smart contract for managing **token vesting and airdrops** with flexible schedules and role-based claims.

---

## Features

- Role-based vesting: **Public**, **Team**, **Advisor**, **Owner**  
- Cliff and duration-based vesting schedules  
- Off-chain signed claims for security  
- Fully tested with **Forge/Foundry**

---

## Vesting Schedules

| Role     | Cliff     | Duration  |
|----------|-----------|-----------|
| Public   | 7 days    | 180 days  |
| Team     | 180 days  | 730 days  |
| Advisor  | 90 days   | 365 days  |
| Owner    | 0 days    | 0 days    |

---

## Quickstart

Clone the repository:

```bash
git clone https://github.com/<your-username>/vesting-airdrop-vault.git
cd vesting-airdrop-vault

Build 
forge build

TEST
forge build

USAGE EXAMPLE
// Add a user with a specific role
vault.addUser(userAddress, VestingAirdropVault.Role.Public);

// Claim vested tokens using a signature
vault.claim(userAddress, amount, proof, v, r, s);

// Check claimable amount
uint256 claimable = vault.getClaimableAmount(userAddress, allocation);

LICENSE
MIT license