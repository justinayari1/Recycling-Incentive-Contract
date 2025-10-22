# ♻️ Recycling Incentive Smart Contract

A blockchain-based incentive system that rewards users for recycling different materials, built on the Stacks blockchain using Clarity smart contracts.

## 🌟 Features

- 📊 **Material-Based Rewards**: Different recycling materials earn different reward rates
- 🏆 **Verified Recycler System**: Bonus rewards for verified recyclers  
- 📈 **Session Tracking**: Complete history of all recycling activities
- 💱 **Point Transfer**: Transfer reward points between users
- 🔄 **Point Redemption**: Redeem accumulated points for rewards
- 📋 **Comprehensive Statistics**: User stats, leaderboards, and global metrics

## 🎯 Supported Materials & Rates

| Material | Points per Unit | Emoji |
|----------|----------------|--------|
| Electronics | 20 pts | 📱 |
| Metal | 12 pts | 🔧 |
| Glass | 8 pts | 🍾 |
| Plastic | 5 pts | 🥤 |
| Paper | 3 pts | 📄 |
| Organic | 2 pts | 🍃 |

## 🚀 Quick Start

### Prerequisites
- Clarinet CLI installed
- Node.js and npm for testing

### Installation

```bash
git clone <repository-url>
cd Recycling-Incentive-Contract
clarinet check
npm install
npm test
```

## 📖 Usage Guide

### 🏗️ Contract Initialization

```clarity
;; Initialize the contract with default material rates
(contract-call? .recycling-incentive-contract initialize-contract)
```

### ♻️ Submit Recycling Session

```clarity
;; Submit 50 units of plastic recycling
(contract-call? .recycling-incentive-contract submit-recycling-session "plastic" u50)
;; Returns: (ok session-id)
```

### ✅ Verify Recycling Session (Admin Only)

```clarity
;; Verify a user's recycling session
(contract-call? .recycling-incentive-contract verify-session user-principal session-id)
```

### 🎁 Redeem Points

```clarity
;; Redeem 100 points
(contract-call? .recycling-incentive-contract redeem-points u100)
```

### 🔄 Transfer Points

```clarity
;; Transfer 50 points to another user
(contract-call? .recycling-incentive-contract transfer-points recipient-principal u50)
```

## 📊 Read-Only Functions

### 👤 Get User Statistics
```clarity
(contract-call? .recycling-incentive-contract get-user-stats user-principal)
;; Returns: {balance: uint, total-recycled: uint, session-count: uint, verified-recycler: bool}
```

### 📈 Get Contract Statistics
```clarity
(contract-call? .recycling-incentive-contract get-contract-stats)
;; Returns global stats including total recycled materials and rewards issued
```

### 🏅 Calculate Potential Reward
```clarity
(contract-call? .recycling-incentive-contract calculate-potential-reward "metal" u25)
;; Returns estimated reward points for recycling amount
```

## 🔧 Admin Functions

### ⚙️ Set Material Rate
```clarity
;; Update reward rate for a material (admin only)
(contract-call? .recycling-incentive-contract set-material-rate "new-material" u15)
```

### 👥 Verify Recycler Status
```clarity
;; Grant verified recycler status (admin only)
(contract-call? .recycling-incentive-contract verify-recycler user-principal)
```

### 🎛️ Toggle Contract Status
```clarity
;; Enable/disable the contract (admin only)
(contract-call? .recycling-incentive-contract toggle-contract-status)
```

## 🎮 Testing

Run the test suite:
```bash
npm test
```

Tests cover:
- ✅ Contract initialization
- ♻️ Recycling session submission
- 🔐 Access control and permissions
- 💰 Reward calculations
- 📊 Statistics and leaderboard functions

## 🔒 Security Features

- **Owner-Only Functions**: Critical operations restricted to contract owner
- **Input Validation**: All user inputs validated for correctness
- **Balance Checks**: Prevents overdraft scenarios
- **Session Verification**: Prevents duplicate session verification
- **Minimum Thresholds**: Configurable minimum recycling amounts

## 🏆 Bonus System

Verified recyclers receive:
- 📈 **10% bonus** on all reward points
- 🎖️ **Special status** in leaderboard calculations
- 🚀 **Priority verification** for sessions

## 📱 Error Codes

| Code | Description |
|------|-------------|
| u100 | Owner-only function |
| u101 | Resource not found |
| u102 | Resource already exists |
| u103 | Invalid amount |
| u104 | Insufficient balance |
| u105 | Invalid material type |
| u106 | Below minimum threshold |



## 📄 License

This project is licensed under the MIT License.

---

**🌍 Help save the planet while earning rewards! Start recycling today! ♻️**
