//SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;
pragma experimental ABIEncoderV2;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract ERC20_S is ERC20 {
    constructor(
        string memory name_,
        string memory symbol_
    ) ERC20(name_, symbol_) {}

    function transfer(
        address to,
        uint256 amount
    ) public override returns (bool) {
        return false;
    }

    function transferFrom(
        address from,
        address to,
        uint256 amount
    ) public override returns (bool) {
        return false;
    }
}

struct GameInfo {
    uint feeRate;
    string gameName;
}

interface IRewardPool {
    function stake(address to, uint amount) external;

    function unStake(address to, uint amount) external;
}

contract StakingPool is Context, ERC20_S, Ownable {
    event Stake(address staker, uint amount);
    event UnStake(address staker, uint amount);
    event Win(uint amount);
    event Lose(uint amount);

    GameInfo public gameInfo;
    address public tokenAddress;

    address rewardPool;

    constructor(
        GameInfo memory _gameInfo,
        address _tokenAddress
    ) ERC20_S(string(abi.encodePacked("SCToken", _gameInfo.gameName)), "sCBC") {
        gameInfo.feeRate = _gameInfo.feeRate;
        gameInfo.gameName = _gameInfo.gameName;
        tokenAddress = _tokenAddress;
        rewardPool = msg.sender;
    }

    function stake(uint256 amount) public returns (bool) {
        ERC20 CToken = ERC20(tokenAddress);

        //fee count
        uint feeAmount = (amount * gameInfo.feeRate) / 1000000;

        uint256 mintAmount = 0;

        if (totalSupply() == 0) mintAmount = amount - feeAmount;
        else
            mintAmount =
                ((amount - feeAmount) * totalSupply()) /
                CToken.balanceOf(address(this));

        CToken.transferFrom(msg.sender, address(this), amount);
        CToken.transfer(owner(), feeAmount);

        _mint(_msgSender(), mintAmount);
        IRewardPool(rewardPool).stake(msg.sender, mintAmount);
        return true;
    }

    function unstake(uint256 amount) public returns (bool) {

        ERC20 CToken = ERC20(tokenAddress);

        uint256 withdrawAmount;
        withdrawAmount =
            (CToken.balanceOf(address(this)) * amount) /
            totalSupply();

        _burn(_msgSender(), amount);
        CToken.transfer(msg.sender, withdrawAmount);
        IRewardPool(rewardPool).unStake(msg.sender, withdrawAmount);
        return true;
    }

    // CToken/SCToken rate (1000000)
    function getRate() public view returns (uint256 rate) {
        ERC20 CToken = ERC20(tokenAddress);
        rate = (CToken.balanceOf(address(this)) * 1000000) / totalSupply();
    }

    /* ------------- game Actions ------------- */
    function gameWithdraw(address to, uint amount) public onlyOwner {
        ERC20 CToken = ERC20(tokenAddress);
        CToken.transfer(to, amount);
    }

    /* ------------- view ------------- */
    function getGameInfo() public view returns (GameInfo memory) {
        return gameInfo;
    }
}
