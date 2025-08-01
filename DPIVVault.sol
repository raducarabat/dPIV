// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/extensions/ERC4626.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract DPIVVault is ERC4626, Ownable {
    address public stateWallet;
    uint256 public profitShareBasisPoints = 1000; // 10%
    uint256 public activeCapital;

    event CapitalWithdrawnToBot(address indexed bot, uint256 amount);
    event BotReturned(uint256 initial, uint256 returned, uint256 profit, uint256 toState, uint256 toUsers);

    constructor(IERC20 asset_, address stateWallet_)
        ERC20("dPIV Vault Share", "dPIV")
        ERC4626(asset_)
        Ownable(msg.sender)
    {
        require(stateWallet_ != address(0), "Invalid state wallet");
        stateWallet = stateWallet_;
    }

    /// @notice Admin sends funds to the bot for trading
    function withdrawToBot(address bot, uint256 amount) external onlyOwner {
        require(bot != address(0), "Invalid bot address");
        require(amount <= totalAssets(), "Not enough assets in vault");

        IERC20(asset()).transfer(bot, amount);
        activeCapital += amount;

        emit CapitalWithdrawnToBot(bot, amount);
    }

    /// @notice Bot returns funds after trading
    function returnFromBot(uint256 initialAmount, uint256 totalReturned) external {
        require(totalReturned >= initialAmount, "Returned less than borrowed");

        // Bot must approve vault to pull the tokens
        IERC20(asset()).transferFrom(msg.sender, address(this), totalReturned);

        activeCapital -= initialAmount;

        uint256 profit = totalReturned - initialAmount;
        uint256 stateCut = (profit * profitShareBasisPoints) / 10000;
        uint256 userProfit = profit - stateCut;

        if (stateCut > 0) {
            IERC20(asset()).transfer(stateWallet, stateCut);
        }

        emit BotReturned(initialAmount, totalReturned, profit, stateCut, userProfit);
    }

    function totalAssets() public view override returns (uint256) {
        return IERC20(asset()).balanceOf(address(this));
    }
}
