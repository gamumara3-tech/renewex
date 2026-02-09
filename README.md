## Overview

Renewex is a blockchain-based platform for conducting fair and transparent renewable energy auctions on the Stacks blockchain. The system enables energy producers to auction their renewable energy capacity while buyers can bid competitively for energy contracts.

## Features

### Core Auction System
- **Energy Auction Creation**: Energy producers can create auctions specifying energy type, capacity, duration, and minimum price
- **Competitive Bidding**: Buyers can place bids on energy auctions with automatic price validation
- **Automatic Settlement**: Auctions automatically close and settle to the highest bidder when the deadline is reached
- **Fair Pricing**: Transparent price discovery through competitive bidding mechanism

### Energy Management
- **Multiple Energy Types**: Support for solar, wind, hydro, and other renewable energy sources
- **Capacity Tracking**: Precise tracking of energy capacity in kilowatt-hours (kWh)
- **Duration Contracts**: Flexible contract durations from days to years
- **Producer Verification**: System for verifying and managing energy producer credentials

### Financial Operations
- **Secure Payments**: STX token-based payment system with escrow functionality
- **Bid Deposits**: Required deposits to prevent spam bidding
- **Automatic Refunds**: Failed bidders automatically receive their deposits back
- **Revenue Tracking**: Complete audit trail of all financial transactions

## Smart Contract Architecture

### Main Contract: `renewex-auction.clar`
The core contract handles all auction functionality including:
- Auction creation and management
- Bid placement and validation
- Automatic settlement and payment processing
- Producer and buyer registration
- Energy type and capacity validation

## Getting Started

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet) installed
- Node.js and npm
- Stacks wallet for testing

### Installation
```bash
git clone <repository-url>
cd renewex
npm install
```

### Running Tests
```bash
clarinet test
```

### Checking Contract Syntax
```bash
clarinet check
```

### Deploying Locally
```bash
clarinet integrate
```

## Usage

### For Energy Producers
1. Register as an energy producer with verification
2. Create energy auctions specifying type, capacity, and terms
3. Monitor bidding activity on your auctions
4. Receive payment automatically when auctions settle

### For Energy Buyers
1. Browse available energy auctions
2. Place bids with required deposits
3. Automatically win auctions if you're the highest bidder
4. Receive refunds if outbid or auction fails

## Energy Types Supported
- **Solar**: Photovoltaic solar energy systems
- **Wind**: Wind turbine generated energy
- **Hydro**: Hydroelectric power generation
- **Geothermal**: Geothermal energy systems
- **Biomass**: Organic material-based energy

## Technical Specifications

### Data Types
- Energy capacity measured in kWh (kilowatt-hours)
- Prices denominated in STX tokens
- Time periods in blocks for auction duration
- Producer IDs for verification and tracking

### Security Features
- Input validation for all parameters
- Overflow protection for arithmetic operations
- Authorization checks for all sensitive operations
- Reentrancy protection for payment functions

## Contract Functions

### Public Functions
- `create-auction`: Create a new energy auction
- `place-bid`: Place a bid on an existing auction
- `finalize-auction`: Finalize and settle completed auctions
- `register-producer`: Register as an energy producer
- `withdraw-funds`: Withdraw earned funds from completed auctions

### Read-Only Functions
- `get-auction`: Retrieve auction details
- `get-highest-bid`: Get current highest bid for an auction
- `get-producer-info`: Get producer registration details
- `get-user-balance`: Check user's balance in the system

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests and ensure `clarinet check` passes
5. Submit a pull request

## Support

For questions and support, please open an issue on the GitHub repository.