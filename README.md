A blockchain-based podcast platform where listeners can stake tokens to support their favorite podcast creators, earning rewards and governance rights while creators receive sustainable funding.

## Overview

PodDAO transforms podcast monetization by creating direct economic relationships between creators and listeners through a staking mechanism. Listeners stake STX tokens on podcasts they believe in, earning rewards from the creator's revenue share while gaining voting power in podcast direction decisions.

## Core Features

### For Listeners
- **Stake on Podcasts**: Lock STX tokens to support specific podcast creators
- **Earn Rewards**: Receive proportional shares from creator revenue pools
- **Governance Rights**: Vote weight scales with stake amount
- **Flexible Withdrawal**: Unstake with a cooldown period to maintain ecosystem stability

### For Creators
- **Register Podcasts**: Establish verified podcast identities on-chain
- **Receive Funding**: Collect staked tokens as operational capital
- **Distribute Rewards**: Allocate revenue shares to stakers automatically
- **Build Community**: Engage loyal listeners through economic incentives

### Platform Mechanics
- **Staking Pools**: Each podcast maintains an isolated staking pool
- **Reward Distribution**: Time-weighted rewards favor long-term supporters
- **Anti-Spam Protection**: Minimum stake requirements prevent manipulation
- **Emergency Controls**: Administrative functions for platform integrity

## Technical Architecture

### Smart Contract Components

1. **Podcast Registry**: Creator registration and metadata management
2. **Staking Engine**: Token locking and reward calculation logic
3. **Reward Distribution**: Automated payout mechanisms based on stake duration
4. **Governance System**: Weighted voting for podcast decisions
5. **Admin Controls**: Platform-wide parameter adjustments and emergency stops

### Data Structures

- **Podcast Records**: Creator info, total stakes, reward pools, status flags
- **Stake Positions**: User stakes with timestamps, amounts, and claimed rewards
- **Reward Cycles**: Periodic distribution windows for fair allocation

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts
- STX tokens for testing

### Installation

```bash
cd poddao
clarinet check
clarinet test
```

### Contract Deployment

1. Review and customize parameters in `Clarinet.toml`
2. Test thoroughly using `clarinet test`
3. Deploy to testnet first for validation
4. Migrate to mainnet after security audit

## Usage Examples

### Creator Registration
Creators call `register-podcast` with podcast metadata and initial parameters.

### Listener Staking
Listeners use `stake-on-podcast` to lock tokens for a specific podcast, receiving a staking position.

### Claiming Rewards
Stakers periodically call `claim-rewards` to withdraw earned tokens from the reward pool.

### Unstaking
Unstake requests initiate a cooldown period before tokens become withdrawable.

## Security Considerations

- All token transfers use safe arithmetic with overflow checks
- Reentrancy protection on withdrawal functions
- Time-locked administrative changes
- Minimum stake thresholds prevent dust attacks
- Emergency pause functionality for critical situations

## Future Enhancements

- Multi-token reward support
- Tiered staking benefits
- Cross-podcast collaboration pools
- NFT badges for top supporters
- Integration with podcast RSS feeds

## License

MIT License - Open source for the decentralized community

## Contributing

Community contributions welcome. Submit issues and pull requests on the repository.

---

Built with Clarity for the Stacks blockchain ecosystem.
