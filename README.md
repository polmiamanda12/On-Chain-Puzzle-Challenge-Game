# 🧩 On-Chain Puzzle Challenge Game

Welcome to the ultimate blockchain puzzle experience! Solve cryptographic challenges, unlock stages, and win STX rewards. 🏆

## 🎮 Game Overview

Players must solve increasingly difficult cryptographic puzzles to progress through 5 stages. Each solved puzzle unlocks the next stage and awards STX tokens. Complete all stages to claim the final bonus from the reward pool!

## 🚀 Getting Started

### Prerequisites
- Clarinet CLI installed
- STX wallet with sufficient balance
- Basic understanding of hash functions

### 📦 Installation

```bash
git clone <repository-url>
cd On-Chain-Puzzle-Challenge-Game
clarinet check
```

## 🎯 How to Play

### 1. Register as Player 👤
Pay the entry fee to join the game:
```clarity
(contract-call? .On-Chain-Puzzle-Challenge-Game register-player)
```
Default entry fee: **1 STX**

### 2. Solve Puzzles 🔍
Submit solutions to unlock stages:
```clarity
(contract-call? .On-Chain-Puzzle-Challenge-Game solve-puzzle u1 0x<your-solution>)
```

### 3. Progress Through Stages 📈
- **Stage 1**: 5 STX reward 💰
- **Stage 2**: 10 STX reward 💰
- **Stage 3**: 15 STX reward 💰
- **Stage 4**: 25 STX reward 💰
- **Stage 5**: 50 STX reward 💰

### 4. Claim Final Bonus 🎊
Complete all stages to claim 50% of the reward pool:
```clarity
(contract-call? .On-Chain-Puzzle-Challenge-Game claim-final-reward)
```

## 🔧 Contract Functions

### Public Functions

| Function | Description | Parameters |
|----------|-------------|------------|
| `initialize-puzzles` | Setup all puzzle stages (owner only) | None |
| `register-player` | Pay entry fee and join game | None |
| `solve-puzzle` | Submit solution for a stage | `stage: uint`, `solution: buff` |
| `claim-final-reward` | Claim bonus after completing all stages | None |
| `update-entry-fee` | Modify entry fee (owner only) | `new-fee: uint` |
| `emergency-withdraw` | Emergency fund withdrawal (owner only) | None |

### Read-Only Functions

| Function | Description | Returns |
|----------|-------------|---------|
| `get-puzzle-info` | Get puzzle details for a stage | Puzzle info |
| `get-player-progress` | Check player's current progress | Progress data |
| `get-stage-solution` | View solution for completed stage | Solution info |
| `get-contract-stats` | Get contract statistics | Stats object |

## 🧮 Puzzle Mechanics

### Solution Format
Solutions must be provided as 32-byte buffers. The contract uses SHA256 hashing to verify solutions.

### Stage Unlocking
- Stage 1 is always unlocked
- Subsequent stages unlock after solving the previous stage
- Players can only access one stage ahead of their progress

### Reward Distribution
- Immediate rewards upon solving each puzzle
- Entry fees contribute to the shared reward pool
- Final bonus: 50% of reward pool for completing all stages

## 📊 Contract Stats

Check current game state:
```clarity
(contract-call? .On-Chain-Puzzle-Challenge-Game get-contract-stats)
```

Returns:
- Total stages available
- Current entry fee
- Reward pool balance
- Current block height

## 🔒 Security Features

- Owner-only administrative functions
- Solution verification using cryptographic hashes
- Protected stage progression
- Emergency withdrawal capability
- Duplicate solution prevention

## 🛠️ Development

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy --testnet
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

## 📝 License

This project is open source and available under the MIT License.

## 🎉 Happy Puzzling!

Challenge your mind, earn rewards, and climb the leaderboard! Good luck, puzzle masters! 🧠✨
