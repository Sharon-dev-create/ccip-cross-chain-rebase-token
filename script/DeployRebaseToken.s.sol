//SPDX-LIcense-Identoifier:MIT

pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {RebaseToken} from "../src/RebaseToken.sol";

contract DeployRebaseToken is Script {
    uint256 public constant INITIAL_SUPPLY = 100 ether;

    function run() external returns (RebaseToken) {
        vm.startBroadcast();
        RebaseToken rbToken = new RebaseToken();
        vm.stopBroadcast();
        return rbToken;
    }
}
