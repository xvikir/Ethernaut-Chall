
# Ethernaut Level 15 — Naught Coin

## Objective

Naught Coin is an ERC-20 token contract where the player receives the entire initial token supply. However, there is a restriction: the player cannot transfer their tokens for the first 10 years.

The objective is to bypass this restriction and transfer all the Naught Coins out of the player's account, making their token balance zero.

The interesting part of this challenge is that the developer restricts the `transfer()` function but forgets to apply the same restriction to `transferFrom()`.

---

## 1. Understanding the Challenge

Before interacting with the contract, I first examined how the Naught Coin contract was implemented.

The contract inherits from OpenZeppelin's ERC-20 implementation.

This is important because the contract doesn't implement all the ERC-20 functionality itself. It inherits functions such as:

- `totalSupply()`
- `balanceOf()`
- `transfer()`
- `approve()`
- `allowance()`
- `transferFrom()`

The developer only overrides the `transfer()` function to introduce a 10-year time lock.

This immediately makes me interested in understanding whether the other inherited token-transfer functions have the same restriction.

---

## 2. Understanding the Source Contract

### A. Initial Supply

The contract initializes the following variables:

```solidity
uint256 public timeLock = block.timestamp + 10 * 365 days;
uint256 public INITIAL_SUPPLY;
address public player;
```

Let's understand what each variable represents.

**`timeLock`**

Stores the timestamp at which the 10-year lock period expires.

`block.timestamp` represents the timestamp of the block in which the contract is being deployed.

`10 * 365 days` calculates the number of seconds in 10 years, assuming 365 days per year.

Therefore, the contract calculates an unlock timestamp 10 years after deployment.

**`INITIAL_SUPPLY`**

Represents the initial supply of Naught Coins.

**`player`**

Stores the address of the player who receives the initial token supply.

### B. Constructor

```solidity
constructor(address _player) ERC20("NaughtCoin", "NC") {
    player = _player;

    INITIAL_SUPPLY = 1000000 * (10 ** uint256(decimals()));

    _mint(player, INITIAL_SUPPLY);
}
```

The constructor performs three operations:

1. Stores the player's address.
2. Calculates the initial token supply.
3. Mints all the tokens to the player.

The ERC-20 standard commonly uses 18 decimal places.

Therefore:

```solidity
INITIAL_SUPPLY = 1000000 * 10**18;
```

The actual integer value is:

```text
1000000000000000000000000
```

This represents 1,000,000 NC tokens.

### C. The transfer Function

This is the most important part of the challenge.

```solidity
function transfer(
    address _to,
    uint256 _value
)
    public
    override
    lockTokens
    returns (bool)
{
    return super.transfer(_to, _value);
}
```

Let's break this down.

**`override`**

The ERC-20 parent contract already implements `transfer()`.

By using `override`, Naught Coin replaces the inherited implementation with its own implementation.

**`lockTokens`**

This is a modifier that introduces the 10-year restriction.

**`super.transfer(_to, _value)`**

Calls the inherited ERC-20 implementation of `transfer()`.

The parent implementation handles the actual token transfer, including updating balances and emitting the `Transfer` event.

The child contract adds a restriction before allowing that implementation to execute.

### D. The lockTokens Modifier

```solidity
modifier lockTokens() {
    if (msg.sender == player) {
        require(block.timestamp > timeLock, "Tokens are locked");
    }
    _;
}
```

This modifier checks whether the caller is the original player.

If the caller is the player, the contract checks:

```solidity
block.timestamp > timeLock
```

If the current block timestamp has not passed the stored unlock timestamp, the transaction reverts.

Notice that the condition uses `>` rather than `>=`.

Therefore, the transfer is allowed only after the time-lock timestamp has been passed.

If the caller is not the player, the `if` condition is skipped and the function body executes.

This is an important detail when analysing the challenge.

---

## 3. Identifying the Vulnerability

After examining the source code, I noticed something interesting.

The developer has overridden and restricted:

```solidity
transfer()
```

But what about the other ERC-20 functions?

In particular:

```solidity
transferFrom()
```

The inherited ERC-20 implementation of `transferFrom()` is still available because Naught Coin has not overridden it with the `lockTokens` modifier.

This is the vulnerability.

The developer restricted one way of transferring tokens but forgot that ERC-20 provides another mechanism for transferring tokens.

To understand how this works, I needed to understand two ERC-20 functions:

### A. approve()

```solidity
function approve(address spender, uint256 value)
    public
    returns (bool);
```

The `approve()` function allows an address to spend tokens on behalf of another address.

For example:

```solidity
approve(spender, 100);
```

This allows `spender` to spend up to 100 tokens from the caller's account.

The allowance is stored conceptually as:

```solidity
allowance[owner][spender] = value;
```

Important: approving someone does not immediately transfer tokens to them. It only grants spending permission.

### B. transferFrom()

```solidity
function transferFrom(
    address from,
    address to,
    uint256 value
)
    public
    returns (bool);
```

This function allows an approved spender to transfer tokens from another address.

For example:

```solidity
transferFrom(alice, bob, 100);
```

The caller must have sufficient allowance from Alice.

The ERC-20 implementation checks the allowance and the token balance before completing the transfer.

The important distinction:

| Function | Purpose |
|---|---|
| `transfer()` | Transfers tokens from the caller's balance |
| `approve()` | Authorizes a spender to use tokens |
| `transferFrom()` | Uses an allowance to transfer tokens from another address |

---

## 4. Understanding the Exploit

Now that I understood the vulnerability, the next step was to bypass the time lock.

The key observation is that `transferFrom()` does not execute the overridden `transfer()` function.

It uses its own inherited implementation.

Therefore, the `lockTokens` modifier attached to `transfer()` does not automatically apply to `transferFrom()`.

I can exploit this using the ERC-20 allowance mechanism.

### Step 1: Approve a spender

First, I need to authorize an address to spend all my Naught Coins.

For the simplest approach, I can approve my own wallet address as the spender.

```javascript
const amount = await contract.INITIAL_SUPPLY();

await contract.approve(player, amount);
```

Here:

- `player` is my wallet address.
- `amount` is the complete initial token supply.
- I am approving myself to spend my own tokens.

This creates the following allowance:

```solidity
allowance[player][player] = INITIAL_SUPPLY;
```

Notice that approving yourself is perfectly valid.

The spender does not necessarily have to be a different address.

### Step 2: Use transferFrom()

Now that I have approved myself, I can call:

```javascript
await contract.transferFrom(
    player,
    recipient,
    amount
);
```

Here:

- `player` is the address whose tokens are being transferred.
- `recipient` is another valid address that will receive the tokens.
- `amount` is the entire token supply.

Since I am calling `transferFrom()` from my own wallet, the token contract sees:

```solidity
msg.sender == player;
```

The allowance check succeeds because I previously approved myself.

The inherited `transferFrom()` implementation transfers the tokens without executing the time-lock modifier.

### Step 3: Verify the Balance

After the transaction succeeds, I check the player's token balance:

```javascript
(await contract.balanceOf(player)).toString();
```

Expected output:

```text
0
```

All the tokens have been transferred to the recipient.

The objective of the challenge is achieved.

---

## 5. Alternative Approach — Using an Exploit Contract

I can also solve the challenge by deploying a separate helper contract.

This approach demonstrates how one contract can use ERC-20 allowances to transfer tokens belonging to another address.

The execution flow is:

1. Deploy the exploit contract.
2. Approve the exploit contract to spend the player's tokens.
3. Call the exploit contract's attack function.
4. The exploit contract calls `transferFrom()` on Naught Coin.
5. All the player's tokens are transferred to the chosen recipient.

The important allowance relationship becomes:

```solidity
allowance[player][exploitContract] = INITIAL_SUPPLY;
```

The exploit contract is now the authorized spender.

The source code is provided in `NaughtCoinExploit.sol`.

---

## 6. Why Does the Exploit Work?

The root cause is an incomplete implementation of the intended security restriction.

The developer restricted:

```solidity
transfer()
```

But did not restrict:

```solidity
transferFrom()
```

These are separate functions with separate execution paths.

Overriding one function does not automatically override or modify the behaviour of other inherited functions.

The ERC-20 implementation of `transferFrom()` can therefore still move tokens when sufficient allowance exists.

### Execution Comparison

| Operation | Time-lock applied? |
|---|---|
| `transfer()` | Yes |
| `approve()` | No |
| `transferFrom()` | No |

The restriction on `transfer()` does not protect the other token-transfer mechanism.

---

## 7. Security Lessons Learned

This challenge taught me several important concepts about ERC-20 and Solidity security.

**1. Inheritance**

A child contract inherits functionality from its parent contract. Not every function used by a contract needs to be implemented directly inside it.

**2. Function Overriding**

Overriding one function does not automatically change the implementation of other inherited functions.

**3. ERC-20 Allowances**

The `approve()` and `transferFrom()` combination allows one address to spend tokens belonging to another address.

**4. Modifiers**

A modifier only applies to the functions where it is explicitly used. It does not automatically protect other functions.

**5. Attack Surface**

When auditing a contract, I should examine every possible execution path that can affect a protected resource.

If a developer restricts token transfers, I should inspect all functions capable of moving tokens, including `transfer()`, `transferFrom()` and any custom transfer mechanisms.

### Main Takeaway

Never assume that restricting one function automatically restricts every other function that can perform the same operation.

Security restrictions must be applied consistently across all relevant execution paths.

---

## Useful References

- [ERC-20 Token Standard — EIP-20](https://eips.ethereum.org/EIPS/eip-20)
- [OpenZeppelin ERC-20 Documentation](https://docs.openzeppelin.com/contracts/5.x/erc20)
- [OpenZeppelin ERC-20 Implementation](https://github.com/OpenZeppelin/openzeppelin-contracts/blob/master/contracts/token/ERC20/ERC20.sol)
- [Ethernaut — Naught Coin](https://ethernaut.openzeppelin.com/)

---

## Level 15 — Completed ✅
