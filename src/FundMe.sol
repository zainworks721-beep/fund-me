// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/**
 * @title FundMe
 * @notice Crowdfunding contract that accepts ETH contributions, tracks per-address and total
 *         historical contributions, and allows only the owner to withdraw accumulated funds.
 */
contract FundMe is Ownable, ReentrancyGuard {
    error ZeroContribution();
    error NoFundsToWithdraw();
    error WithdrawalFailed();

    mapping(address contributor => uint256 amount) public contributions;
    uint256 public totalContributions;

    event Funded(address indexed contributor, uint256 amount);
    event Withdrawn(address indexed owner, uint256 amount);

    constructor() Ownable(msg.sender) {}

    /// @notice Contribute ETH to the contract and record historical contribution accounting.
    function fund() public payable {
        if (msg.value == 0) revert ZeroContribution();

        contributions[msg.sender] += msg.value;
        totalContributions += msg.value;

        emit Funded(msg.sender, msg.value);
    }

    /// @notice Withdraw the full ETH balance of the contract to the owner.
    /// @dev Historical `contributions` and `totalContributions` remain preserved after withdrawal.
    function withdraw() external nonReentrant onlyOwner {
        uint256 balance = address(this).balance;
        if (balance == 0) revert NoFundsToWithdraw();

        emit Withdrawn(owner(), balance);

        (bool success,) = payable(owner()).call{value: balance}("");
        if (!success) revert WithdrawalFailed();
    }

    /// @notice Returns the total ETH historically contributed by `contributor`.
    function getContribution(address contributor) external view returns (uint256) {
        return contributions[contributor];
    }

    /// @notice Forward plain ETH transfers to `fund()` so contributions are always accounted for.
    receive() external payable {
        fund();
    }

    /// @notice Forward fallback ETH transfers to `fund()` when ETH is sent with unrecognized calldata.
    fallback() external payable {
        fund();
    }
}
