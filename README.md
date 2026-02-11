
## Overview

This smart contract system enables filmmakers to distribute their content directly to viewers while automatically splitting streaming revenues among stakeholders. The platform handles film registration, access control, streaming payments, and real-time royalty distribution.

## Core Features

### Film Management
- Register films with metadata (title, description, creator, pricing)
- Set streaming access fees per view
- Track total views and revenue per film
- Support multiple revenue share participants per film

### Royalty Distribution
- Define custom revenue splits for each film (director, producers, actors, crew)
- Automatic payment distribution upon each stream purchase
- Track individual earnings per participant
- Transparent revenue accounting

### Access Control
- Purchase streaming access with STX tokens
- Time-based or permanent access options
- Viewer purchase history tracking
- Prevent duplicate payments for same access period

### Revenue Analytics
- Real-time earnings tracking per film
- Total platform revenue statistics
- Individual stakeholder earnings history
- View count analytics

## Architecture

The contract manages:
- Film catalog with pricing and metadata
- Royalty participant records with percentage splits
- Viewer access permissions and purchase records
- Payment processing and distribution logic
- Revenue tracking and analytics

## Usage

### For Filmmakers
1. Register your film with title, description, and price
2. Add royalty participants with their respective share percentages
3. Viewers purchase access and revenues are automatically distributed
4. Monitor earnings and view counts

### For Viewers
1. Browse available films
2. Purchase streaming access with STX
3. Access content for specified duration
4. Build viewing history

## Technical Details

**Language**: Clarity  
**Platform**: Stacks Blockchain  
**Token**: STX for payments

## Development

Built with Clarinet CLI for Clarity smart contract development.

```bash
clarinet check
clarinet test
```

## Security

- Only film creators can modify their film settings
- Royalty splits are validated to total 100%
- Access permissions are cryptographically verified
- All transactions are recorded on-chain
