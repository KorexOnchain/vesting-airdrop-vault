// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract VestingToken is ERC20, Ownable {

    error VestingToken__NotZeroAddress();
    error VestingToken__AmountMustBeMoreThanZero();

    constructor(address vault) ERC20 ("VestingToken", "VEST") Ownable(vault){}

    function mint(address _to, uint256 _amount) external onlyOwner returns (bool) {
        if (_to == address(0)) {
            revert VestingToken__NotZeroAddress();
        }
        if (_amount <= 0) {
            revert VestingToken__AmountMustBeMoreThanZero();
        }
        _mint(_to, _amount);
        return true;
    }
}
