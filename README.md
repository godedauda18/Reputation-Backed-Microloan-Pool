# 🏦 Reputation-Backed Microloan Pool

A Clarity smart contract that enables **decentralized microloans** based on **on-chain reputation** and **social guarantees**, promoting financial inclusion through community-backed lending.

## ✨ Features

- 🎯 **Reputation-Based Lending**: Loans issued based on borrower's on-chain reputation score
- 🤝 **Social Guarantees**: Community members can vouch for borrowers by staking reputation
- 💰 **Community Pool**: Contributors earn reputation points for funding the loan pool
- 📈 **Dynamic Reputation**: Scores update based on repayment history and loan performance
- 🔒 **Smart Enforcement**: Automated repayment tracking and default management

## 🚀 Quick Start

### Prerequisites
- [Clarinet CLI](https://github.com/hirosystems/clarinet) installed
- STX tokens for testing

### Installation
```bash
git clone <repository-url>
cd Reputation-Backed-Microloan-Pool
clarinet check
```

## 📋 Usage

### 💵 Contributing to the Pool
```bash
(contract-call? .reputation-backed-microloan-pool contribute-to-pool u1000000)
```
- Transfers STX to the loan pool
- Increases contributor's reputation score

### 🎯 Requesting a Loan
```bash
(contract-call? .reputation-backed-microloan-pool request-loan u500000 u1000 u10)
```
- `amount`: Loan amount in microSTX
- `duration-blocks`: Loan duration in blocks
- `interest-rate`: Interest rate percentage

### 🤝 Guaranteeing a Loan
```bash
(contract-call? .reputation-backed-microloan-pool guarantee-loan u1 u25)
```
- `loan-id`: ID of the loan to guarantee
- `reputation-stake`: Amount of reputation to stake

### ✅ Approving a Loan (Owner Only)
```bash
(contract-call? .reputation-backed-microloan-pool approve-loan u1)
```

### 💳 Repaying a Loan
```bash
(contract-call? .reputation-backed-microloan-pool repay-loan u1 u100000)
```

## 📊 Read Functions

### Check Pool Balance
```bash
(contract-call? .reputation-backed-microloan-pool get-pool-balance)
```

### Get User Reputation
```bash
(contract-call? .reputation-backed-microloan-pool get-user-reputation 'SP1ABC...)
```

### View Loan Details
```bash
(contract-call? .reputation-backed-microloan-pool get-loan u1)
```

### Get User Statistics
```bash
(contract-call? .reputation-backed-microloan-pool get-user-stats 'SP1ABC...)
```

## 🔧 Contract Parameters

- **Minimum Reputation Score**: 50 (required to request loans)
- **Maximum Guarantors**: 5 per loan
- **Minimum Guarantors**: 2 (required for loan approval)
- **Reputation Calculation**: Based on loan history and defaults

## 🔄 Loan Lifecycle

1. 📝 **Request**: Borrower requests loan (requires min reputation)
2. 🤝 **Guarantee**: Community members provide social guarantees
3. ✅ **Approve**: Owner approves loan with sufficient guarantees
4. 💰 **Disburse**: Funds transferred to borrower
5. 💳 **Repay**: Borrower makes payments
6. ✨ **Complete**: Loan completed, reputation updated

## 🎖️ Reputation System

- **Base Score**: 50 points for new users
- **Pool Contribution**: +1 point per 1000 microSTX contributed
- **Successful Repayment**: Maintains/improves score
- **Default**: Significantly reduces reputation score
- **Formula**: `100 - (defaults * 100 / total_loans)`

## ⚡ Error Codes

- `u100`: Owner only function
- `u101`: Resource not found  
- `u102`: Insufficient funds
- `u103`: Unauthorized access
- `u104`: Loan already exists
- `u105`: Insufficient reputation
- `u106`: Loan not active
- `u107`: Already guaranteed

## 🎯 Benefits

- 🌍 **Financial Inclusion**: Access to credit without traditional collateral
- 🤝 **Community Building**: Social guarantees strengthen local networks  
- 📈 **Reputation Building**: Good borrowers build valuable on-chain reputation
- 💰 **Yield Generation**: Pool contributors earn from interest payments
- 🔒 **Transparency**: All transactions and reputation scores on-chain

## 🧪 Testing

```bash
clarinet test
```

## 📄 License

MIT License - see LICENSE file for details.

---

**Made with ❤️ for financial inclusion and community lending**
