# Decentralized Wellness Rewards Smart Contract

A blockchain-based wellness tracking and rewards system built on the Stacks blockchain using Clarity smart contract language.

## Overview

This smart contract enables users to create wellness goals, track their progress, and earn rewards upon successful completion and verification. The system uses an escrow mechanism where users deposit rewards upfront and can claim them after achieving their goals and getting verification from trusted oracles.

## Features

- User registration and profile management
- Multiple wellness goal types (steps, weight loss, exercise, meditation, sleep)
- Progress tracking and automatic completion detection
- Oracle-based verification system
- Automatic reward distribution
- Goal expiration and refund mechanisms
- Comprehensive error handling and validation

## Goal Types

The contract supports the following wellness goal types:

- **Steps (Type 1)**: Daily or total step count goals
- **Weight Loss (Type 2)**: Weight reduction targets
- **Exercise Minutes (Type 3)**: Physical activity duration goals
- **Meditation (Type 4)**: Mindfulness and meditation practice
- **Sleep Hours (Type 5)**: Sleep duration targets

## Contract Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS (1000)`: Insufficient permissions
- `ERR-GOAL-NOT-FOUND (1001)`: Goal does not exist
- `ERR-ALREADY-EXISTS (1002)`: Resource already exists
- `ERR-INVALID-AMOUNT (1003)`: Invalid reward amount
- `ERR-INSUFFICIENT-FUNDS (1004)`: Insufficient balance
- `ERR-GOAL-EXPIRED (1005)`: Goal has expired
- `ERR-GOAL-NOT-ACTIVE (1006)`: Goal is not active
- `ERR-ALREADY-VERIFIED (1007)`: Goal already verified
- `ERR-INVALID-PARAMETER (1008)`: Invalid input parameter
- `ERR-USER-NOT-FOUND (1009)`: User not registered
- `ERR-REWARD-ALREADY-CLAIMED (1010)`: Reward already claimed

### Validation Limits
- Minimum goal duration: 1 block
- Maximum goal duration: 365 blocks
- Minimum reward amount: 1 STX
- Maximum reward amount: 1,000,000 STX

## Core Functions

### User Management

#### `register-user`
```clarity
(register-user (username (string-ascii 50)))
```
Registers a new user in the wellness system with a unique username.

**Parameters:**
- `username`: User's chosen display name (1-50 characters)

**Returns:** `(ok true)` on success

### Goal Management

#### `create-goal`
```clarity
(create-goal (goal-type uint) (target-value uint) (reward-amount uint) (duration-blocks uint))
```
Creates a new wellness goal and deposits reward amount into escrow.

**Parameters:**
- `goal-type`: Type of wellness goal (1-5)
- `target-value`: Target value to achieve
- `reward-amount`: STX amount to be rewarded upon completion
- `duration-blocks`: Goal duration in blocks

**Returns:** `(ok goal-id)` with the new goal ID

#### `update-progress`
```clarity
(update-progress (goal-id uint) (progress uint))
```
Updates progress on an existing goal. Automatically marks goal as completed when target is reached.

**Parameters:**
- `goal-id`: ID of the goal to update
- `progress`: Current progress value

**Returns:** `(ok new-progress)` with updated progress

#### `expire-goal`
```clarity
(expire-goal (goal-id uint))
```
Expires a goal that has passed its end block and refunds the reward to the creator.

**Parameters:**
- `goal-id`: ID of the goal to expire

**Returns:** `(ok true)` on success

### Verification and Rewards

#### `verify-goal-completion`
```clarity
(verify-goal-completion (goal-id uint) (user principal))
```
Oracle function to verify that a user has legitimately completed their goal.

**Parameters:**
- `goal-id`: ID of the completed goal
- `user`: Principal address of the user who completed the goal

**Returns:** `(ok true)` on successful verification

**Note:** Only authorized oracle verifiers can call this function.

#### `claim-reward`
```clarity
(claim-reward (goal-id uint))
```
Claims the reward for a completed and verified goal.

**Parameters:**
- `goal-id`: ID of the completed and verified goal

**Returns:** `(ok reward-amount)` with the amount claimed

### Oracle Management

#### `add-oracle-verifier`
```clarity
(add-oracle-verifier (verifier principal))
```
Adds a new oracle verifier (admin only).

#### `remove-oracle-verifier`
```clarity
(remove-oracle-verifier (verifier principal))
```
Removes an oracle verifier (admin only).

## Read-Only Functions

### User Information
- `get-user-info (user principal)`: Returns user profile data
- `get-user-active-goals-count (user principal)`: Returns count of active goals

### Goal Information
- `get-goal-info (goal-id uint)`: Returns complete goal details
- `get-goal-progress-percentage (goal-id uint)`: Calculates completion percentage

### Achievement Information
- `get-achievement-info (user principal) (goal-id uint)`: Returns achievement details

### System Information
- `get-contract-stats ()`: Returns overall contract statistics
- `is-oracle-verifier (verifier principal)`: Checks if address is authorized verifier

## Data Structures

### User Profile
```clarity
{
  username: (string-ascii 50),
  total-rewards: uint,
  goals-completed: uint,
  registration-block: uint
}
```

### Goal Record
```clarity
{
  creator: principal,
  goal-type: uint,
  target-value: uint,
  current-progress: uint,
  reward-amount: uint,
  start-block: uint,
  end-block: uint,
  status: uint,
  verified: bool,
  verifier: (optional principal)
}
```

### Achievement Record
```clarity
{
  completed-block: uint,
  reward-claimed: bool,
  progress-snapshots: (list 10 uint)
}
```

## Usage Flow

1. **User Registration**: Users register with `register-user` function
2. **Goal Creation**: Users create goals using `create-goal`, depositing reward amount
3. **Progress Updates**: Users update their progress with `update-progress`
4. **Verification**: Oracle verifiers confirm goal completion with `verify-goal-completion`
5. **Reward Claiming**: Users claim rewards with `claim-reward`
6. **Goal Expiration**: Expired goals can be processed for refunds

## Security Features

- Input validation for all parameters
- Authorization checks for sensitive functions
- Escrow system prevents reward manipulation
- Oracle verification prevents false completions
- Automatic refund mechanism for expired goals

## Deployment Requirements

- Stacks blockchain environment
- Clarity smart contract support
- STX tokens for rewards and transaction fees

## Contract Owner Functions

The contract owner (deployer) has special privileges for:
- Adding and removing oracle verifiers
- Emergency goal expiration (if needed)

## Error Handling

The contract includes comprehensive error handling with descriptive error codes. All public functions return either `(ok result)` on success or `(err error-code)` on failure.

## Gas Optimization

The contract is designed with gas efficiency in mind:
- Minimal storage operations
- Efficient data structures
- Batch operations where possible