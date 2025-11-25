// SPDX-License-Identifier: MIT

pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/*
 * @title RebaseToken
 * @author Emmanuel Sharon
 * @notice This is going to be a rebase token that incentivices users to deposits into a vault
 * @notice The interest rate in the smart contract can only decrease
 * @notice Each will allow user have their own interest rate that is the global
 * interest rate that is the global interest rate at the time of depositing
 * @notice Set the interest rate in the contract
 * @param _user -newInterestRate the new interest rate to set
 * @dev The interest rate can only decrease
 */
contract RebaseToken is ERC20, Ownable, AccessControl {
    /// ERROR ///
    error RebaseToken__InterestRateCanOnlyDecrease(uint256 oldInterestRate, uint256 newIntrestRate);

    uint256 private constant PRECISION_FACTOR = 1e18;
    bytes32 private constant MINT_AND_BURN_ROLE = keccak256("MINT_AND_BURN_ROLE");
    uint256 private s_interestRate = (5 * PRECISION_FACTOR) / 1e8; // 10^-8 == 1/10^8
    mapping(address => uint256) private s_userInterestRate;
    mapping(address => uint256) private s_userLastUpdatedTimestamp;

    /// EVENTS ///
    event InterestRateSet(uint256 newInterestRate);

    constructor() ERC20("Rebase", "RBT") Ownable(msg.sender) {}

    function grantMintAndBurnRole(address _account) external onlyOwner {
        _grantRole(MINT_AND_BURN_ROLE, _account);
    }

    function setInterestRate(uint256 _newInterestRate) external onlyOwner {
        // Set the interest Rate
        if (_newInterestRate >= s_interestRate) {
            revert RebaseToken__InterestRateCanOnlyDecrease(s_interestRate, _newInterestRate);
        }
        s_interestRate = _newInterestRate;
        emit InterestRateSet(_newInterestRate);
    }

    /*
     * @notice Get the principal balance of the user. This is the number of tokens that have been minted to the user 
     not including any interest that has accrued since the last time the user interacted with the protocol.
     * @param _user The user to get the principal balance for
     * @return The principle balance of the user
     */
    // Number of tokens that are minted to the user
    function principleBalanceOf(address _user) external view returns (uint256) {
        return super.balanceOf(_user);
    }

    function mint(address _to, uint256 _amount, uint256 _userInterestRate) external onlyRole(MINT_AND_BURN_ROLE) {
        _mintAccruedInterest(_to); // mint any interest that is accrued
        s_userInterestRate[_to] = s_interestRate; // mint the interest rate
        _mint(_to, _amount);
    }

    /**
     * @notice Burn the user tokens when they withdraw from the vault
     * @param _from the user to burn the tokens from
     * @param _amount The amount of tokens to burn
     */
    function burn(address _from, uint256 _amount) external onlyRole(MINT_AND_BURN_ROLE) {
        if (_amount == type(uint256).max) {
            _amount = balanceOf(_from);
        }
        _mintAccruedInterest(_from);
        _burn(_from, _amount);
    }
    /*
     * calculate the balance of the user including the interest that has accumulated since the last update
     * (Principle balance) + some interest that has accrued
     * @param _user The user to calculate the balance for 
     * @return The balance of the user including the interest that has accumulated since the 
     */

    function balanceOf(address _user) public view override returns (uint256) {
        // get the current principle balance(the number of tokens that have been actually minted to the user)
        // multiply th principle balance by the interest that has accumulated
        return super.balanceOf(_user) * _calculateUsersAccumulatedInterestSinceLastUpdate(_user) / PRECISION_FACTOR;
    }
    /*
     * @notice Transfer tokens from one user to another
     * @param _recipient  The user to transfer the tokens to 
     * @param _amount amount of tokens to transfer
     * @return True if the transfer was successful
     */

    function transfer(address _recipient, uint256 _amount) public override returns (bool) {
        _mintAccruedInterest(msg.sender);
        _mintAccruedInterest(_recipient);
        if (_amount == type(uint256).max) {
            _amount = balanceOf(msg.sender);
        }
        if (balanceOf(_recipient) == 0) {
            s_userInterestRate[_recipient] = s_userInterestRate[msg.sender];
        }
        return super.transfer(_recipient, _amount);
    }

    /*
     * @notice Transfer takes from one user to another
     * @param _sender The user to transfer the tokens from
     * @param _recipient The user to transfer the tokens to
     * @param _amount The amount of tokens to transfer
     * @return True if the transfer was successful
     */
    function transferFrom(address _sender, address _recipient, uint256 _amount) public override returns (bool) {
        _mintAccruedInterest(_sender);
        _mintAccruedInterest(_recipient);
        if (_amount == type(uint256).max) {
            _amount = balanceOf(_sender);
        }
        if (balanceOf(_recipient) == 0) {
            s_userInterestRate[_recipient] = s_userInterestRate[_sender];
        }
        return super.transferFrom(_sender, _recipient, _amount);
    }

    /*
     * @notice calculate the interest that has accumulated since the last update
     * @param _user The user to calculate the interes acumulated for
     * @return the interest that has accumulated since the last update
     */
    function _calculateUsersAccumulatedInterestSinceLastUpdate(address _user)
        internal
        view
        returns (uint256 linearInterest)
    {
        // we need to calculate the interest that has accumulated since the last update
        // this is going to be linear growth with time
        // 1. calculate the time since the last update
        // 2. calculate the amount of linear growth
        // (principal amount)* (1 + (user interestRate * time elapsed));
        // deposit: 10 tokens
        // interest rate: 0.5 tokens per second
        // time elapsed is 2 seconds
        // 10 + (10 * 0.5)* 2 = 20 tokens.
        // calculate the time elasped first
        uint256 timeElapsed = block.timestamp - s_userLastUpdatedTimestamp[_user];
        linearInterest = PRECISION_FACTOR + (s_userInterestRate[_user] * timeElapsed);
    }

    /*
     * @notice Mint the accrued interest to the user since the last time they interacted with the protocol
     * @param _user The user to mint the accreud interest to 
     */
    function _mintAccruedInterest(address _user) internal {
        // find their current balance of rebase tokens that have been minted to the user --> principal balance
        uint256 previousPrincipalBalance = super.balanceOf(_user);
        // calculate their current balance including their interest
        uint256 currentBalance = balanceOf(_user);
        // calculate the number of tokens that need to be minted to the user --.
        uint256 balanceIncrease = currentBalance - previousPrincipalBalance;
        // set the users lastUpdated to timestamp
        s_userLastUpdatedTimestamp[_user] = block.timestamp;
        // call _mint to mint the tokens to the user
        _mint(_user, balanceIncrease);
    }

    /*
     * @notice Get the interest rate taht is currently set for the contract. Any future depoaitors
       will recieve this interest
     * @return The interest rate for the contract
     */
    function getUserInterestRate(address _user) external view returns (uint256) {
        return s_userInterestRate[_user];
    }

    /*
     * @notice Get the interest rate that is currentlyset for the contract.
     Any future depositors will receive this interes rate
     * @param _user The user to get the interest rate for
     * @return the interest rate for the user
     */
    function getInterestRate() external view returns (uint256) {
        return s_interestRate;
    }
}
