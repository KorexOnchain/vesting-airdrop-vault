// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {VestingAirdropVault} from "../../src/VestingAirdropVault.sol";
import {VestingToken} from "../../src/VestingToken.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract DeployVestingAirdrop is Script {
    bytes32 public ROOT = 0xfb74e1a6f36e429e034de0ae290ff93edfa336d6e0d431cb241d4d98ceda2e6b;
    // 4 users, 25 Bagel tokens each
    uint256 public AMOUNT_TO_TRANSFER = 4 * (25 * 1e18);
    address public owner = 0x186F5eDE112307ec5fD1c06F70B54108dF684dC4;

    // Deploy the airdrop contract and bagel token contract
    function deployVestingAirdrop() public returns (VestingAirdropVault vault, VestingToken vestingToken) {
        vm.startBroadcast();

        vestingToken = new VestingToken(address(this)); 
        vault = new VestingAirdropVault(IERC20(vestingToken), ROOT, owner);

        vestingToken.transferOwnership(address(vault)); 
        // Send Bagel tokens -> Vesting Air Drop contract
        vestingToken.mint(address(vault), AMOUNT_TO_TRANSFER);
        vm.stopBroadcast();
        return (vault, vestingToken);
    }

    function run() external returns (VestingAirdropVault, VestingToken) {
        return deployVestingAirdrop();
    }
}