# Ethernaut — Recovery

## Introduction

**Recovery** is an Ethernaut Web3 CTF level.

The objective is to recover the Ether stored in a `SimpleToken` contract whose address is not stored in the `Recovery` contract.

When I first went through the source code, I noticed that `generateToken()` creates a new `SimpleToken` contract using the `new` keyword:

```solidity
new SimpleToken(_name, msg.sender, _initialSupply);
```

However, the function does not store the address of the newly created contract or return it.

So the `SimpleToken` contract gets deployed, but the `Recovery` contract does not keep a reference to its address.

I used Etherscan to find the contract creation transaction and recover the missing address.

---

## Objective

The objective is to find the address of the lost `SimpleToken` contract and recover the Ether stored in it.

The address I found through Etherscan was:

```text
0xacdEeBA85B0321e3Ae9DC31E2Bf44a0b0500f9b1
```

The `SimpleToken` contract has a `destroy()` function that allows its Ether balance to be sent to a specified address.

---

## 1. Going Through the Recovery Contract

I first went through the source code provided by Ethernaut.

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

contract Recovery {
    //generate tokens
    function generateToken(string memory _name, uint256 _initialSupply) public {
        new SimpleToken(_name, msg.sender, _initialSupply);
    }
}
```

### Understanding generateToken()

```solidity
function generateToken(string memory _name, uint256 _initialSupply) public {
    new SimpleToken(_name, msg.sender, _initialSupply);
}
```

This function creates a new instance of the `SimpleToken` contract.

It takes two parameters:

- `_name`: The name assigned to the token.
- `_initialSupply`: The initial token balance assigned to the creator.

The `new` keyword deploys a new contract.

The constructor of `SimpleToken` receives:

```solidity
_name
msg.sender
_initialSupply
```

Here, `msg.sender` is the account that called `generateToken()`, so that account becomes the creator of the new token contract.

The important thing I noticed is that the newly created contract address is not assigned to a variable or returned by the function.

That means the `Recovery` contract does not keep the address of the `SimpleToken` it creates.

---

## 2. Going Through the SimpleToken Contract

The second contract in the source code is `SimpleToken`.

```solidity
contract SimpleToken {
    string public name;
    mapping(address => uint256) public balances;

    // constructor
    constructor(string memory _name, address _creator, uint256 _initialSupply) {
        name = _name;
        balances[_creator] = _initialSupply;
    }

    // collect ether in return for tokens
    receive() external payable {
        balances[msg.sender] = msg.value * 10;
    }

    // allow transfers of tokens
    function transfer(address _to, uint256 _amount) public {
        require(balances[msg.sender] >= _amount);
        balances[msg.sender] = balances[msg.sender] - _amount;
        balances[_to] = _amount;
    }

    // clean up after ourselves
    function destroy(address payable _to) public {
        selfdestruct(_to);
    }
}
```

### Understanding the constructor

```solidity
constructor(string memory _name, address _creator, uint256 _initialSupply) {
    name = _name;
    balances[_creator] = _initialSupply;
}
```

When `Recovery` creates a new `SimpleToken`, this constructor executes.

It assigns the supplied name to `name` and gives the initial token balance to `_creator`.

Since `Recovery` passes `msg.sender` as `_creator`, the account that called `generateToken()` receives the initial token balance.

### Understanding the receive() function

```solidity
receive() external payable {
    balances[msg.sender] = msg.value * 10;
}
```

This function allows the contract to receive Ether.

Whenever Ether is sent directly to the contract without calldata, this function can execute. It updates the sender's token balance based on the amount of Ether received.

### Understanding the destroy() function

```solidity
function destroy(address payable _to) public {
    selfdestruct(_to);
}
```

This is the function I needed for the exploit.

The `selfdestruct()` operation transfers the Ether balance of the current contract to the address supplied as `_to`.

The function does not have an access-control check, so anyone can call it with a destination address.

I only needed to find the address of the lost `SimpleToken` contract and call this function with my wallet address.

---

## 3. Finding the Lost Contract Address

Since `Recovery` does not store the address of the `SimpleToken` contract, I needed another way to find it.

I went to Etherscan and opened the transaction in which I had called `generateToken()`.

I then checked the **Internal Transactions** section.

The `SimpleToken` contract was created during the execution of the `generateToken()` transaction. Its creation appeared in the transaction details, allowing me to identify its contract address.

The address I found was:

```text
0xacdEeBA85B0321e3Ae9DC31E2Bf44a0b0500f9b1
```

This was the address of the `SimpleToken` contract that I had created earlier.

---

## 4. Connecting to the SimpleToken Contract in Remix

After finding the address, I went back to Remix.

I selected the `SimpleToken` contract from the compiled contracts and used **At Address**.

I entered the recovered contract address:

```text
0xacdEeBA85B0321e3Ae9DC31E2Bf44a0b0500f9b1
```

This connected Remix to the existing `SimpleToken` contract.

I did not deploy another contract here. I was attaching the `SimpleToken` contract's interface to the contract that was already deployed at the recovered address.

Now I could interact with its functions through Remix.

---

## 5. Executing the Exploit

The `destroy()` function accepts a payable address:

```solidity
function destroy(address payable _to) public {
    selfdestruct(_to);
}
```

I called `destroy()` through Remix and supplied my own wallet address as `_to`.

The call was:

```text
destroy(my_wallet_address)
```

This executes `selfdestruct()` on the recovered `SimpleToken` contract and sends its Ether balance to my wallet.

---

## 6. Verifying the Recovery

After executing `destroy()`, I checked my wallet balance to verify that the Ether had been transferred.

The important part was that I had recovered the address of the contract created by `Recovery`, connected to that existing contract in Remix, and called its `destroy()` function with my own address as the destination.

## Recovery — Completed ✅
