# GigPay

A decentralized micro-invoicing protocol for gig workers built on the Stacks blockchain. GigPay enables instant settlement of payments with integrated reputation scoring, providing a trustless platform for freelancers and clients.

## Overview

GigPay solves the payment friction in the gig economy by providing:
- Instant settlement of invoices through smart contracts
- Transparent reputation system for workers
- Low platform fees (2% default)
- Trustless escrow-free payments
- On-chain invoice tracking and verification

## Features

### Core Functionality
- **Worker Registration**: Gig workers can register on the platform to create invoices and build reputation
- **Client Registration**: Clients can register to track their payment history and invoices
- **Invoice Creation**: Workers create invoices with customizable amounts, descriptions, and due dates
- **Instant Payment Settlement**: Clients pay invoices with automatic fund distribution to workers and platform
- **Reputation Scoring**: 5-star rating system (scaled by 100) for workers based on completed jobs
- **Invoice Management**: Workers can cancel unpaid invoices

### Key Features
- **Automatic Fee Distribution**: Platform fee (default 2%) automatically deducted and distributed
- **Expiration Handling**: Invoices cannot be paid after their due date
- **Worker Statistics Tracking**: Total earnings, completed jobs, and average ratings
- **Client Statistics Tracking**: Total spending and invoice count
- **One-time Ratings**: Each invoice can only be rated once to prevent manipulation

## Technical Specifications

### Blockchain
- **Network**: Stacks
- **Language**: Clarity
- **Clarity Version**: 2
- **Epoch**: 2.5

### Smart Contract Details
- **Contract Name**: GigPay
- **File**: `GigPay_contract/contracts/GigPay.clar`

### Data Structures

#### Worker Profile
```clarity
{
    total-earned: uint,
    total-jobs: uint,
    average-rating: uint,      // Scaled by 100 (e.g., 450 = 4.50 stars)
    total-ratings: uint,
    joined-at: uint
}
```

#### Client Profile
```clarity
{
    total-spent: uint,
    total-invoices: uint,
    joined-at: uint
}
```

#### Invoice
```clarity
{
    worker: principal,
    client: principal,
    amount: uint,
    description: (string-ascii 256),
    created-at: uint,
    due-at: uint,
    paid: bool,
    paid-at: (optional uint),
    rated: bool
}
```

### Error Codes
- `u100`: Owner only
- `u101`: Not found
- `u102`: Unauthorized
- `u103`: Already paid
- `u104`: Invalid amount
- `u105`: Insufficient payment
- `u106`: Invoice expired
- `u107`: Already exists
- `u108`: Invalid rating

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v14 or higher)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd GigPay
```

2. Navigate to the contract directory:
```bash
cd GigPay_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests with Clarinet:
```bash
clarinet test
```

5. Check the contract:
```bash
clarinet check
```

## Usage Examples

### Worker Registration

Register as a worker to start creating invoices:

```clarity
(contract-call? .GigPay register-worker)
```

### Create an Invoice

Workers create invoices specifying the client, amount, description, and due date:

```clarity
(contract-call? .GigPay create-invoice
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; client address
    u1000000                                      ;; amount in microSTX
    "Website design services"                     ;; description
    u144                                          ;; due in 144 blocks (~24 hours)
)
```

### Pay an Invoice

Clients pay invoices by invoice ID:

```clarity
(contract-call? .GigPay pay-invoice u1)  ;; Pay invoice #1
```

Payment automatically:
- Transfers funds to worker (minus platform fee)
- Transfers platform fee to contract owner
- Updates worker and client statistics
- Marks invoice as paid

### Rate a Worker

After payment, clients can rate workers (100-500, representing 1.00-5.00 stars):

```clarity
(contract-call? .GigPay rate-worker
    u1      ;; invoice ID
    u450    ;; 4.5 stars
)
```

### Query Functions

#### Get Worker Profile
```clarity
(contract-call? .GigPay get-worker-profile 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### Get Client Profile
```clarity
(contract-call? .GigPay get-client-profile 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### Get Invoice Details
```clarity
(contract-call? .GigPay get-invoice u1)
```

#### Get Worker Reputation
```clarity
(contract-call? .GigPay get-worker-reputation 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### Calculate Platform Fee
```clarity
(contract-call? .GigPay calculate-platform-fee u1000000)  ;; Returns fee for 1 STX
```

### Cancel an Invoice

Workers can cancel unpaid invoices:

```clarity
(contract-call? .GigPay cancel-invoice u1)
```

## Contract Functions Documentation

### Public Functions

#### `register-worker`
Registers the caller as a worker in the platform.
- **Parameters**: None
- **Returns**: `(response bool uint)`
- **Errors**: `err-already-exists` if worker already registered

#### `register-client`
Registers the caller as a client in the platform.
- **Parameters**: None
- **Returns**: `(response bool uint)`
- **Errors**: `err-already-exists` if client already registered

#### `create-invoice`
Creates a new invoice from a worker to a client.
- **Parameters**:
  - `client`: principal - Client's address
  - `amount`: uint - Invoice amount in microSTX
  - `description`: (string-ascii 256) - Invoice description
  - `due-blocks`: uint - Number of blocks until invoice expires
- **Returns**: `(response uint uint)` - Invoice ID on success
- **Errors**:
  - `err-invalid-amount` if amount is 0
  - `err-unauthorized` if worker not registered

#### `pay-invoice`
Pays an invoice and distributes funds.
- **Parameters**:
  - `invoice-id`: uint - ID of the invoice to pay
- **Returns**: `(response bool uint)`
- **Errors**:
  - `err-not-found` if invoice doesn't exist
  - `err-unauthorized` if caller is not the client
  - `err-already-paid` if invoice already paid
  - `err-invoice-expired` if invoice past due date

#### `rate-worker`
Rates a worker after invoice payment.
- **Parameters**:
  - `invoice-id`: uint - ID of the paid invoice
  - `rating`: uint - Rating from 100-500 (1.00-5.00 stars)
- **Returns**: `(response uint uint)` - New average rating
- **Errors**:
  - `err-not-found` if invoice or worker not found
  - `err-invalid-rating` if rating outside 100-500 range
  - `err-unauthorized` if caller is not client or invoice unpaid
  - `err-already-exists` if invoice already rated

#### `cancel-invoice`
Cancels an unpaid invoice (worker only).
- **Parameters**:
  - `invoice-id`: uint - ID of the invoice to cancel
- **Returns**: `(response bool uint)`
- **Errors**:
  - `err-not-found` if invoice doesn't exist
  - `err-unauthorized` if caller is not the worker
  - `err-already-paid` if invoice already paid

#### `set-platform-fee`
Updates the platform fee percentage (owner only).
- **Parameters**:
  - `new-fee`: uint - New fee percentage (max 10)
- **Returns**: `(response bool uint)`
- **Errors**:
  - `err-owner-only` if caller is not contract owner
  - `err-invalid-amount` if fee exceeds 10%

### Read-Only Functions

#### `get-worker-profile`
Retrieves a worker's profile data.
- **Parameters**: `worker`: principal
- **Returns**: `(optional worker-profile)`

#### `get-client-profile`
Retrieves a client's profile data.
- **Parameters**: `client`: principal
- **Returns**: `(optional client-profile)`

#### `get-invoice`
Retrieves invoice details.
- **Parameters**: `invoice-id`: uint
- **Returns**: `(optional invoice)`

#### `get-platform-fee-percentage`
Returns the current platform fee percentage.
- **Parameters**: None
- **Returns**: `uint`

#### `calculate-platform-fee`
Calculates the platform fee for a given amount.
- **Parameters**: `amount`: uint
- **Returns**: `uint`

#### `get-invoice-nonce`
Returns the current invoice nonce (total invoices created).
- **Parameters**: None
- **Returns**: `uint`

#### `get-worker-reputation`
Returns a worker's average rating.
- **Parameters**: `worker`: principal
- **Returns**: `(response uint uint)`

## Deployment Guide

### Local Development with Clarinet

1. Start the Clarinet console:
```bash
clarinet console
```

2. Deploy and interact with the contract in the REPL:
```clarity
(contract-call? .GigPay register-worker)
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p testnet
```

### Mainnet Deployment

1. Configure your mainnet settings in `settings/Mainnet.toml`

2. Review deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Deploy to mainnet:
```bash
clarinet deployments apply -p mainnet
```

**Warning**: Ensure thorough testing on testnet before mainnet deployment.

## Security Notes

### Contract Security Features

1. **Authorization Checks**: All sensitive functions verify caller permissions
2. **Payment Validation**: Invoices cannot be paid twice or after expiration
3. **Fee Limits**: Platform fee capped at 10% maximum
4. **Rating Integrity**: One rating per invoice to prevent manipulation
5. **State Consistency**: Worker and client statistics automatically updated

### Best Practices

- **Worker Registration**: Always register as a worker before creating invoices
- **Client Registration**: Register as a client for proper statistics tracking (optional but recommended)
- **Invoice Amounts**: Verify amounts are correct before invoice creation
- **Due Dates**: Set reasonable due dates considering block times (~10 minutes per block on Stacks)
- **Ratings**: Only rate after verifying work quality; ratings are permanent
- **Private Keys**: Never share your private keys or seed phrases
- **Testing**: Always test on testnet with small amounts before mainnet use

### Known Limitations

1. **No Dispute Resolution**: Payments are instant and irreversible; implement off-chain dispute handling if needed
2. **No Partial Payments**: Invoices must be paid in full
3. **No Invoice Editing**: Once created, invoice details cannot be modified (must cancel and recreate)
4. **Block Time Dependency**: Due dates based on block height, which may vary in real time
5. **Rating Scale**: Fixed 1-5 star scale, scaled by 100 for precision

### Audit Recommendations

Before production use, consider:
- Third-party smart contract audit
- Comprehensive test coverage including edge cases
- Load testing for high-volume scenarios
- Review of economic incentives and fee structure
- Formal verification of critical functions

## License

This project is provided as-is for educational and commercial use. Review the license file for specific terms.

## Support

For issues, questions, or contributions, please open an issue in the repository or contact the development team.

## Roadmap

Potential future enhancements:
- Multi-currency support (SIP-010 tokens)
- Escrow functionality for larger projects
- Dispute resolution mechanism
- Bulk invoice creation
- Recurring invoice support
- Worker portfolio/skills tracking
- Client review system
- Integration with external identity verification
