
# Ethernaut Level 19 — Magic Number

## Introduction

**Magic Number** is Level 19 of OpenZeppelin's Ethernaut Web3 CTF.

The objective of this level is to create a contract that returns the number `42` when its `whatIsTheMeaningOfLife()` function is called.

However, there is a restriction: the deployed contract's runtime bytecode must be **no more than 10 bytes**.

At first, this seems like a simple Solidity problem. I could write a contract with a function that returns `42`, but the Solidity compiler would generate runtime bytecode much larger than the allowed limit.

So instead of writing a normal Solidity function, I need to understand how the EVM executes opcodes and construct the runtime bytecode manually.

### What this level teaches

- How the EVM executes opcodes.
- How the EVM stack works.
- How `PUSH1`, `MSTORE`, and `RETURN` work.
- The difference between initialization code and runtime code.
- How `assembly` can be used to construct bytecode.
- How contract creation works at the EVM level.
- How to deploy a contract with custom runtime bytecode.

---

## Objective

The challenge expects a contract that implements the `whatIsTheMeaningOfLife()` function and returns:

```solidity
42
```

The important restriction is that the deployed contract must have no more than **10 bytes of runtime bytecode**.

Instead of compiling a normal Solidity function, I will directly construct the bytecode that performs the required operation.

---

## 1. Understanding How the EVM Works

Before writing the exploit, I first needed to understand how the EVM executes smart contracts.

The EVM does not understand Solidity. It executes **bytecode**, which consists of instructions called opcodes.

For example:

| Opcode | Hexadecimal | Purpose |
|---|---|---|
| STOP | `0x00` | Stops execution |
| ADD | `0x01` | Adds two values |
| MSTORE | `0x52` | Stores a value in memory |
| PUSH1 | `0x60` | Pushes a 1-byte value onto the stack |
| RETURN | `0xf3` | Returns data from memory |

Each opcode has a hexadecimal representation.

For example:

```text
PUSH1 0x2a
```

means push the value `0x2a` onto the stack.

Since `0x2a` is `42` in decimal, this instruction pushes the number 42.

### Understanding the EVM Stack

The EVM uses a stack-based execution model.

Values are pushed onto the stack and instructions consume them in Last In, First Out (LIFO) order.

For example:

```text
PUSH1 0x2a
PUSH1 0x40
```

The stack now looks like:

| Stack position | Value |
|---|---|
| Top | `0x40` |
| Below | `0x2a` |

The next opcode can use these values.

Understanding this is important because the order in which values are pushed determines how the next opcode uses them.

---

## 2. Understanding Memory and MSTORE

The next important concept is EVM memory.

Memory is temporary storage used while a contract is executing.

The `MSTORE` opcode stores a 32-byte value in memory.

Its syntax is:

```text
MSTORE(offset, value)
```

It takes two values from the stack:

1. The memory offset.
2. The value to store.

The value is stored as a 32-byte word beginning at the specified memory offset.

Consider:

```text
PUSH1 0x2a
PUSH1 0x00
MSTORE
```

The stack changes as follows:

**After the first instruction:**

```text
PUSH1 0x2a
```

| Stack position | Value |
|---|---|
| Top | `0x2a` |

**After the second instruction:**

```text
PUSH1 0x00
```

| Stack position | Value |
|---|---|
| Top | `0x00` |
| Below | `0x2a` |

**Finally:**

```text
MSTORE
```

The EVM pops the offset first (`0x00`) and then the value (`0x2a`).

It stores the value at memory offset `0x00`.

Since `MSTORE` stores a full 32-byte word, the memory contains:

```text
000000000000000000000000000000000000000000000000000000000000002a
```

The important thing is that the number `42` is now stored in memory.

---

## 3. Understanding the RETURN Opcode

After storing the value in memory, I need to return it.

This is where the `RETURN` opcode comes in.

Its syntax is:

```text
RETURN(offset, size)
```

It takes two arguments:

1. The starting memory offset.
2. The number of bytes to return.

For example:

```text
PUSH1 0x20
PUSH1 0x00
RETURN
```

The stack looks like:

| Stack position | Value |
|---|---|
| Top | `0x00` |
| Below | `0x20` |

`RETURN` pops the memory offset first and then the size.

Therefore, it returns 32 bytes starting from memory offset `0x00`.

This is exactly what I need because `MSTORE` stored the number `42` as a 32-byte word.

---

## 4. Constructing the 10-Byte Runtime Bytecode

Now that I understand `PUSH1`, `MSTORE`, and `RETURN`, I can combine them to construct the runtime bytecode.

The required instructions are:

```text
PUSH1 0x2a
PUSH1 0x00
MSTORE
PUSH1 0x20
PUSH1 0x00
RETURN
```

Let's break down the execution.

### Step 1 — Push the value 42

```text
PUSH1 0x2a
```

Pushes `42` onto the stack.

### Step 2 — Push the memory offset

```text
PUSH1 0x00
```

Pushes memory offset `0x00` onto the stack.

### Step 3 — Store the value in memory

```text
MSTORE
```

Stores the value `0x2a` at memory offset `0x00`.

### Step 4 — Push the return size

```text
PUSH1 0x20
```

Pushes `0x20`, which is 32 bytes.

### Step 5 — Push the return offset

```text
PUSH1 0x00
```

Pushes the starting memory offset.

### Step 6 — Return the stored value

```text
RETURN
```

Returns 32 bytes from memory offset `0x00`.

### Complete runtime bytecode

When these instructions are converted into hexadecimal bytecode, we get:

```text
602a60005260206000f3
```

Let's count the bytes:

| Instruction | Bytecode | Size |
|---|---|---:|
| PUSH1 0x2a | `602a` | 2 |
| PUSH1 0x00 | `6000` | 2 |
| MSTORE | `52` | 1 |
| PUSH1 0x20 | `6020` | 2 |
| PUSH1 0x00 | `6000` | 2 |
| RETURN | `f3` | 1 |
| **Total** | | **10 bytes** |

The runtime bytecode is now exactly 10 bytes.

---

## 5. Understanding Initialization Code and Runtime Code

There is one more important concept before writing the exploit.

When a contract is deployed, the EVM executes initialization code.

This initialization code is responsible for preparing and returning the runtime bytecode that will be stored at the deployed contract's address.

There are two different types of code involved:

**Initialization Code**

- Executes only during deployment.
- Can contain constructor logic.
- Returns the runtime bytecode using the EVM `RETURN` opcode.

**Runtime Code**

- Stored at the deployed contract's address.
- Executes when someone interacts with the contract.
- In this challenge, it must be no more than 10 bytes.

Normally, Solidity generates both of these automatically.

But here, I am going to construct the runtime bytecode myself and use assembly to return it directly during deployment.

---

## 6. Building the Exploit Contract

Instead of manually writing the initialization bytecode, I can use Solidity assembly to construct the required runtime bytecode.

My exploit contract is:

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract MagicAttack {
    constructor() {
        assembly {
            mstore(0x00, 0x602a60005260206000f3)
            return(0x16, 0x0a)
        }
    }
}
```

Let's understand exactly what happens.

### Understanding MSTORE

```solidity
mstore(0x00, 0x602a60005260206000f3)
```

This stores the runtime bytecode in memory.

The first argument:

```solidity
0x00
```

is the memory offset.

The second argument:

```solidity
0x602a60005260206000f3
```

is the 10-byte runtime bytecode I constructed earlier.

Since `MSTORE` stores a full 32-byte word, the value is left-padded with zeros.

The memory layout becomes:

```text
Offset 0x00:

000000000000000000000000000000000000000000000000
602a60005260206000f3
```

The runtime bytecode occupies the final 10 bytes of this 32-byte word.

### Understanding RETURN

```solidity
return(0x16, 0x0a)
```

This is the assembly `RETURN` instruction.

It takes:

```text
return(offset, size)
```

Here:

- `0x16` is the starting memory offset.
- `0x0a` is the number of bytes to return (10 bytes).

Why `0x16`?

Because:

```text
0x20 - 0x0a = 0x16
```

`MSTORE` wrote 32 bytes starting at offset `0x00`.

Our runtime bytecode occupies the last 10 bytes of that word, so it begins at offset `0x16`.

Therefore:

```solidity
return(0x16, 0x0a)
```

returns exactly these 10 bytes:

```text
602a60005260206000f3
```

The EVM treats the data returned by the constructor as the deployed contract's runtime bytecode.

This is the key to solving the challenge.

---

## 7. Deploying the Exploit Contract

After writing the exploit contract, I deployed `MagicAttack` using Remix.

The constructor executes during deployment.

It performs two operations:

```solidity
mstore(0x00, 0x602a60005260206000f3)
```

Stores the runtime bytecode in memory.

Then:

```solidity
return(0x16, 0x0a)
```

Returns exactly 10 bytes to the EVM.

The EVM stores those 10 bytes as the deployed contract's runtime code.

The deployed contract does not contain the normal Solidity-generated runtime code for `MagicAttack`.

It contains only:

```text
602a60005260206000f3
```

---

## 8. Connecting the Exploit to Ethernaut

After deployment, I copied the address of the deployed `MagicAttack` contract.

I then used the Ethernaut instance's `setSolver()` function:

```javascript
await contract.setSolver("MAGIC_ATTACK_ADDRESS")
```

I replaced `MAGIC_ATTACK_ADDRESS` with the actual deployed contract address.

The challenge checks the deployed contract's runtime bytecode and verifies that it returns the expected value.

Since the runtime bytecode is exactly 10 bytes and returns the 32-byte representation of `42`, the objective is satisfied.

---

## 9. Complete Execution Flow

The entire solution works as follows:

```text
Deploy MagicAttack
       |
       v
Constructor executes
       |
       v
MSTORE stores runtime bytecode in memory
       |
       v
RETURN extracts the final 10 bytes
       |
       v
EVM stores those 10 bytes as runtime code
       |
       v
Deployed contract contains:
602a60005260206000f3
       |
       v
Runtime code executes
       |
       v
Stores 42 in memory
       |
       v
Returns 32 bytes
       |
       v
setSolver(address)
       |
       v
Level completed
```

---

## 10. What I Learned

This level was mainly about understanding how smart contracts work below the Solidity level.

The most important realization was that I do not always need to write a normal Solidity function to create a working contract.

By understanding the EVM opcodes, I could manually construct the runtime bytecode and return it directly during deployment.

The key instructions used in this challenge were:

- `PUSH1` — Pushes a value onto the stack.
- `MSTORE` — Stores a 32-byte word in memory.
- `RETURN` — Returns a specified section of memory.

I also learned the difference between initialization code and runtime code, and how assembly can be used to control the bytecode deployed by a contract.

---

## Level 19 — Completed ✅
