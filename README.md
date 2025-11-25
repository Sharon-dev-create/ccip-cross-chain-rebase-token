# Cross-chain Rebase Token

1. A protocol that allows users to deposit into a vault and in return, receiver rebase tokens that represent their underlying balsnce
2. Rebase token -> balance function is dynamic to show the increasing balance with time.
    - Balance increases linearly with time 
    - Mint tokens to our users every time they perform an action (minting, brurning or bridging)
3. Interest rate 
    - Individually set an interest rate for each users based on some global interesr rate of the protocol at the user deposits into the vault.
    -This global interest rate can only decrease to incentive/reward early adapters
    - Increase token adaption    