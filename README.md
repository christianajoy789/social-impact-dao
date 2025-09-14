# Social Impact DAO

A decentralized autonomous organization enabling transparent, community-driven funding for social impact initiatives. The DAO empowers members to propose, vote on, and fund projects using on-chain governance with a transparent treasury and an inclusive participation model.

## Vision
- Fund measurable social impact with transparency and accountability
- Enable community ownership and governance
- Provide simple, auditable fund flows and reporting

## Architecture
- Governance Token (Fungible): Represents voting power and rewards for participation
- DAO Governance: Proposal lifecycle, voting, quorum/threshold checks, execution
- Treasury: Receives and disburses funds based on approved proposals

## Core Flows
1. Member acquires governance tokens (via distribution policy or community pool)
2. Member creates a proposal with metadata and requested funding
3. Members vote during the active window (1-address-1-vote in v1)
4. If quorum and approval threshold are met, proposal is executable
5. Treasury transfers approved funds to designated recipients

## Contract Summary
- contracts/governance-token.clar: Minimal fungible token for governance
- contracts/dao-governance.clar: Proposal, voting, and execution orchestration
- contracts/treasury.clar: Safe fund custody and controlled disbursement

## Parameters (v1 defaults)
- Voting period: 144 blocks (~24 hours on testnets)
- Quorum: 20% of registered members
- Approval threshold: >50% of votes cast in favor

## Security and Controls
- Explicit validation and safe math in contract logic
- Minimal trusted roles; admin only for one-time wiring and parameter updates
- Read-only views for transparency: proposal state, votes, treasury balance

## Roadmap
- v1: 1-address-1-vote, transparent treasury
- v2: Token-weighted voting and delegation
- v3: On-chain milestones and impact oracles

## Development
- clarinet check
- tests in tests/*.ts

## License
MIT