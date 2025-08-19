# Buildbid - Open Construction Bidding System

A decentralized, anti-corruption infrastructure for transparent construction project bidding on the Stacks blockchain.

## Overview

Buildbid is a smart contract system that enables transparent, fair, and corruption-resistant bidding for construction projects. The system ensures accountability through blockchain transparency, reputation tracking, and mandatory deposits.

## Key Features

- **Transparent Bidding**: All bids and project details are publicly visible on the blockchain
- **Anti-Corruption**: Mandatory deposits and reputation system prevent fraudulent activity
- **Reputation Tracking**: Contractors build reputation through successful project completions
- **Deposit Protection**: Automated deposit management with refunds for non-winning bidders
- **Project Lifecycle**: Complete workflow from project creation to completion

## Core Functions

### Project Management

#### `create-project`
Creates a new construction project for bidding.

```clarity
(create-project "Highway Bridge Repair" "Repair of main highway bridge structure" u500000 u1440)
```

Parameters:
- `title`: Project name (max 128 characters)
- `description`: Project details (max 512 characters) 
- `budget`: Maximum project budget in microSTX
- `duration`: Bidding period in blocks (minimum 144 blocks)

#### `close-bidding`
Closes bidding period for a project (only project owner).

```clarity
(close-bidding u1)
```

#### `select-winner`
Selects winning bid for a project (only project owner).

```clarity
(select-winner u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Bidding

#### `submit-bid`
Submit a bid for an open project with required deposit.

```clarity
(submit-bid u1 u450000 "Experienced team with 10+ years in bridge construction")
```

Parameters:
- `project-id`: ID of the project to bid on
- `bid-amount`: Bid amount in microSTX (must be ≤ budget)
- `description`: Bid description (max 256 characters)

Note: Requires 10% deposit of project budget to be automatically transferred.

#### `withdraw-deposit`
Withdraw deposit after project completion or if bid didn't win.

```clarity
(withdraw-deposit u1)
```

### Project Completion

#### `complete-project`
Mark project as completed (only project owner). Releases winner's deposit.

```clarity
(complete-project u1)
```

## Read-Only Functions

### `get-project`
Retrieve project details by ID.

```clarity
(get-project u1)
```

### `get-bid`
Get bid information for specific project and bidder.

```clarity
(get-bid u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### `get-user-reputation`
Check reputation score for a contractor.

```clarity
(get-user-reputation 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### `is-bidding-open`
Check if bidding is currently open for a project.

```clarity
(is-bidding-open u1)
```

## Project States

1. **Open**: Bidding period is active, contractors can submit bids
2. **Closed**: Bidding period ended, waiting for winner selection
3. **Awarded**: Winner selected, project can begin
4. **Completed**: Project finished, deposits released

## Reputation System

Contractors earn reputation through:
- **+1 point** per bid submitted
- **+5 points** for winning a bid
- **+10 points** for completing a project

Higher reputation indicates more experienced and reliable contractors.

## Deposit System

- Projects require **10% deposit** of total budget from bidders
- Deposits are automatically transferred when submitting bids
- Non-winning bidders can withdraw deposits after project award/completion
- Winning contractor's deposit is released upon project completion

## Error Codes

- `u100`: Not authorized
- `u101`: Invalid project parameters
- `u102`: Invalid bid
- `u103`: Bidding period closed
- `u104`: Bidding period not yet closed
- `u105`: Project not found
- `u106`: Bid already exists for this bidder
- `u107`: Insufficient deposit
- `u108`: Invalid project status

## Usage Example

```clarity
;; 1. Create project
(contract-call? .Buildbid create-project 
  "School Construction" 
  "Build new elementary school with 20 classrooms"
  u2000000 
  u1440)

;; 2. Submit bid (with automatic deposit transfer)
(contract-call? .Buildbid submit-bid 
  u1 
  u1800000 
  "Certified school construction specialist")

;; 3. Close bidding (after period ends)
(contract-call? .Buildbid close-bidding u1)

;; 4. Select winner
(contract-call? .Buildbid select-winner u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; 5. Complete project
(contract-call? .Buildbid complete-project u1)

;; 6. Non-winners withdraw deposits
(contract-call? .Buildbid withdraw-deposit u1)
```

## Development

Built with Clarinet for Stacks blockchain development.

### Testing
```bash
npm install
npm test
```

### Compilation Check
```bash
clarinet check
```
