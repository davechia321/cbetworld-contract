// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.0;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract tempToken is ERC20 {
    constructor(uint initialSupply) ERC20("test", "test") {
        _mint(msg.sender, initialSupply);
    }
}
