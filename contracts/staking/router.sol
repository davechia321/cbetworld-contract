//SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;
pragma experimental ABIEncoderV2;

import "./staking.sol";

contract Treasury is Ownable {
    event Deposit(address from, uint256 amount);

    address public CTokenAddress;

    constructor(address _CTokenAddress) {
        CTokenAddress = _CTokenAddress;
    }

    function withdraw(address to, uint256 amount) external onlyOwner {
        ERC20 CToken = ERC20(CTokenAddress);
        CToken.transfer(to, amount);
    }

    function deposit(uint256 amount) external {
        ERC20 CToken = ERC20(CTokenAddress);
        CToken.transferFrom(msg.sender, address(this), amount);
        emit Deposit(msg.sender, amount);
    }
}

contract RewardPool is Ownable {
    event Staked(address to, uint amount);
    event UnStaked(address to, uint amount);
    event Claimed(address to, uint amount);

    uint constant DECIMAL = 1e12;

    uint rewardRate; // DECIMAL
    uint lastRewardBlockTime;
    uint accPerShare; // DECIMAL

    // reward amount that user didn't claim yet
    uint rewardCache;

    // stake datas
    uint totalStake;
    mapping(address => uint) public stakes;
    mapping(address => uint) public rewardDebts;

    // game pools
    mapping(address => bool) isGamePool;

    modifier onlyGamePool() {
        require(
            isGamePool[msg.sender],
            "You can only stake through game pools."
        );
        _;
    }

    function setRates(uint _rewardRate) external onlyOwner {
        rewardRate = _rewardRate;
    }

    function updateReward() public {
        if (totalStake == 0) return;
        // Calculates pendingReward
        uint remainedReward = address(this).balance - rewardCache;
        uint pendingReward = (totalStake *
            rewardRate *
            (block.timestamp - lastRewardBlockTime)) / DECIMAL;
        if (pendingReward > remainedReward) pendingReward = remainedReward;

        accPerShare += (pendingReward * DECIMAL) / totalStake;
        rewardCache += pendingReward;
        lastRewardBlockTime = block.timestamp;
    }

    function stake(address to, uint amount) external onlyGamePool {
        updateReward();
        stakes[to] += amount;
        emit Staked(to, amount);
    }

    function unStake(address to, uint amount) external onlyGamePool {
        updateReward();
        stakes[to] -= amount;
        emit UnStaked(to, amount);
    }

    function claim() external {
        updateReward();
        uint rewardAmount = stakes[msg.sender] *
            accPerShare -
            rewardDebts[msg.sender];
        rewardDebts[msg.sender] -= rewardAmount;
        rewardCache -= rewardAmount;

        payable(msg.sender).transfer(rewardAmount);
        emit Claimed(msg.sender, rewardAmount);
    }

    function claimAbleAmount(
        address to
    ) external view returns (uint rewardAmount) {
        uint remainedReward = address(this).balance - rewardCache;
        uint pendingReward = (totalStake *
            rewardRate *
            (block.timestamp - lastRewardBlockTime)) / DECIMAL;
        if (pendingReward > remainedReward) pendingReward = remainedReward;

        uint eAccPerShare = accPerShare +
            (pendingReward * DECIMAL) /
            totalStake;
        rewardAmount = stakes[to] * eAccPerShare - rewardDebts[to];
    }
}

contract StakingRouter is RewardPool {
    event AdminChanged(address admin, address newAdmin);
    event GameCreated(address stakingPoolAddress, GameInfo _gameInfo);

    event GameWin(uint256 gameID, uint256 amount);
    event GameLose(uint256 gameID, uint256 amount);

    address public admin;
    address public treasury;
    address public CTokenAddress;

    address[] public games;
    mapping(address => uint256) public gameIds;

    constructor(address _admin, address _CTokenAddress) {
        admin = _admin;
        CTokenAddress = _CTokenAddress;

        Treasury _treasury = new Treasury(CTokenAddress);
        treasury = address(_treasury);
    }

    function create(GameInfo memory _gameInfo) public onlyOwner {
        StakingPool newGame = new StakingPool(_gameInfo, CTokenAddress);
        isGamePool[address(newGame)] = true;

        gameIds[address(newGame)] = games.length;
        games.push(address(newGame));

        emit GameCreated(address(newGame), _gameInfo);
    }

    /* ------------- admin actions ------------- */

    function gameWin(uint256 gameId, uint256 amount) public onlyAdmin {
        require(games[gameId] != address(0), "Invalide game ID");

        StakingPool game = StakingPool(games[gameId]);
        Treasury _treasury = Treasury(treasury);

        game.gameWithdraw(address(_treasury), amount);
        emit GameWin(gameId, amount);
    }

    function gameLose(uint256 gameId, uint256 amount) public onlyAdmin {
        require(games[gameId] != address(0), "Invalide game ID");

        StakingPool game = StakingPool(games[gameId]);
        Treasury _treasury = Treasury(treasury);

        _treasury.withdraw(address(game), amount);
        emit GameLose(gameId, amount);
    }

    function withdraw(address to, uint256 amount) public onlyAdmin {
        Treasury _treasury = Treasury(treasury);
        _treasury.withdraw(to, amount);
    }

    function batchWithdraw(
        address[] memory tos,
        uint256[] memory amounts
    ) external onlyAdmin {
        uint256 length = tos.length;
        require(amounts.length == length, "Request parameter not valid");
        for (uint256 i = 0; i < length; i++) {
            withdraw(tos[i], amounts[i]);
        }
    }

    function batchGameUpdate(
        uint256[] memory _gameIds,
        uint256[] memory _amounts,
        bool[] memory _winstates
    ) external onlyAdmin {
        uint256 length = _gameIds.length;
        require(
            _amounts.length == length && _winstates.length == length,
            "sync error : invalide parameters"
        );

        for (uint256 i = 0; i < length; i++) {
            if (_winstates[i]) {
                gameWin(_gameIds[i], _amounts[i]);
            } else {
                gameLose(_gameIds[i], _amounts[i]);
            }
        }
    }

    /* ------------- ownable ------------- */

    function changeAdmin(address newAdmin) external onlyOwner {
        emit AdminChanged(admin, newAdmin);
        admin = newAdmin;
    }

    modifier onlyAdmin() {
        require(admin == _msgSender(), "Factory: caller is not the admin");
        _;
    }

    /* ------------- view ------------ */
    function totalGames() external view returns (uint256) {
        return games.length;
    }

    function stakingInfos(
        uint256[] memory ids
    ) external view returns (address[] memory pools, GameInfo[] memory infos) {
        pools = new address[](ids.length);
        infos = new GameInfo[](ids.length);

        for (uint256 i = 0; i < ids.length; i++) {
            pools[i] = games[i];
            infos[i] = StakingPool(pools[i]).getGameInfo();
        }
    }
}
