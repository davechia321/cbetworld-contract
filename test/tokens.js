const { expect } = require("chai");
const { parseUnits, formatUnits } = require("ethers/lib/utils");
const { ethers } = require("hardhat");
const { fromBigNum } = require("./utils");

var exchangeRouter = { address: "0x38eEd6a71A4ddA9d7f776946e3cfa4ec43781AE6" };
var exchangeFactory = { address: "0x20fAfD2B0Ba599416D75Eb54f48cda9812964f46" };
var wETH = { address: "0x82aF49447D8a07e3bd95BD0d56f35241523fBab1" };

var pairAddress;

var parameters = {
    totalSupply: parseUnits(String(2e7), 18),
    decimals: 18,
    numtokensellamount: parseUnits(String(1e5), 18),
    liquidityAmount: parseUnits("100", 18),
    ethswapAmount: parseUnits("1", 18),
    swapAmount: parseUnits("93000", 18)
}

var testToken;
var owner, userWallet;

var isDeploying = true;

describe("Create UserWallet", function () {
    it("Create account", async function () {
        [owner] = await ethers.getSigners();
        console.log(owner.address, formatUnits(await ethers.provider.getBalance(owner.address)));

        if (!isDeploying) {
            userWallet = ethers.Wallet.createRandom();
            userWallet = userWallet.connect(ethers.provider);
            var tx = await owner.sendTransaction({
                to: userWallet.address,
                value: ethers.utils.parseUnits("100", 18)
            });
            await tx.wait();
        }
    });
});

describe("Exchange deploy and deploy", function () {

    it("Factory deploy", async function () {
        const Factory = await ethers.getContractFactory("DEXFactory");

        if (isDeploying)
            exchangeFactory = Factory.attach(exchangeFactory.address)
        else {
            exchangeFactory = await Factory.deploy(owner.address);
            await exchangeFactory.deployed();
            console.log(await exchangeFactory.INIT_CODE_PAIR_HASH())
            console.log(exchangeFactory.address);
        }
    });

    it("WETH deploy", async function () {
        const WETH = await ethers.getContractFactory("WETH");
        if (isDeploying)
            wETH = WETH.attach(wETH.address)
        else {
            wETH = await WETH.deploy();
            await wETH.deployed();
            console.log(wETH.address);
        }
    });

    it("Router deploy", async function () {
        const Router = await ethers.getContractFactory("DEXRouter");
        if (isDeploying)
            exchangeRouter = Router.attach(exchangeRouter.address)
        else {
            exchangeRouter = await Router.deploy(exchangeFactory.address, wETH.address);
            await exchangeRouter.deployed();
            console.log(exchangeRouter.address);
        }
    });

});

describe("Token contract deploy", function () {
    it(" Deploy and Initial", async function () {
        const Factory = await ethers.getContractFactory("CBetChip");
        testToken = await Factory.deploy("CBetChip",
            "CBC",
            parameters.totalSupply,
            parameters.decimals,
            exchangeRouter.address,
            parameters.numtokensellamount
        );
        await testToken.deployed();
        //set paircontract 
        pairAddress = await testToken.DexPair();
        console.log("pairAddress", pairAddress);
        console.log("testToken", testToken.address);
    });
    it("setFee and Addresses", async function () {
        //setFeeAddress
        var tx = await testToken.setFees(
            10000, //3%
            20000,
            10000,
            10000,
            20000,
            10000
        );
        await tx.wait();
        var tx = await testToken.setFeeWallets(
            process.env.MARKETINGADDRESS, //0.5%
            process.env.GAMINGADDRESS
        );
        await tx.wait();
    })
});

if (!isDeploying)
    describe("Token test", function () {

        it(" Add Liquidity", async function () {

            var tx = await testToken.approve(exchangeRouter.address, parameters.totalSupply);
            await tx.wait();
            tx = await exchangeRouter.addLiquidityETH(
                testToken.address,
                parameters.totalSupply,
                0,
                0,
                owner.address,
                "111111111111111111111",
                {
                    value:
                        parameters.liquidityAmount
                }
            );
            await tx.wait();
            // tx = await testToken.initialAddLiquidity(
            //     parseUnits("10000000", 18),
            //     { value: parseUnits("500", 18) }
            // );
            // await tx.wait();

        });
        // it("transfer test", async function () {
        //     var tx = await testToken.transfer(userWallet.address, parseUnits("1000000000", 18));
        //     await tx.wait();
        // });
        for (var i = 0; i < 1; i++) {
            it("buy eth-testToken test", async function () {
                var swapAmount = parameters.ethswapAmount;
                var tx = await (exchangeRouter.connect(userWallet)).swapExactETHForTokensSupportingFeeOnTransferTokens(
                    0,
                    [wETH.address, testToken.address],
                    userWallet.address,
                    "99000000000000000",
                    { value: swapAmount }
                )
                await tx.wait()

                console.log(fromBigNum(await testToken.balanceOf(userWallet.address)));
            });

            it("testToken-eth test", async function () {
                var swapAmount = await testToken.balanceOf(userWallet.address);//parameters.swapAmount;
                var tx = await (testToken.connect(userWallet)).approve(exchangeRouter.address, swapAmount);
                await tx.wait();
                tx = await (exchangeRouter.connect(userWallet)).swapExactTokensForETHSupportingFeeOnTransferTokens(
                    swapAmount,
                    0,
                    [testToken.address, wETH.address],
                    userWallet.address,
                    "99000000000000000"
                )
                await tx.wait()
            });
            it("fee test", async function () {
                console.log("marketing fee", fromBigNum(await ethers.provider.getBalance(process.env.MARKETINGADDRESS)));
                console.log("reserve fee", fromBigNum(await ethers.provider.getBalance(process.env.GAMINGADDRESS)));
                console.log("lp ETH amount", fromBigNum(await wETH.balanceOf(pairAddress)));
                console.log("lp token amount", fromBigNum(await testToken.balanceOf(pairAddress)));
            });
        }
    });
