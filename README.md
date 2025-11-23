# CreatorScore

A comprehensive NFT creator reputation tracking system built on the Stacks blockchain using Clarity smart contracts. CreatorScore provides transparent, on-chain reputation metrics for NFT creators by tracking authenticity, royalty compliance, collection performance, and metadata quality through oracle integration.

## Overview

CreatorScore addresses the need for reliable creator reputation in the NFT ecosystem by providing verifiable, on-chain metrics that help collectors, marketplaces, and platforms assess creator trustworthiness and collection quality. The system tracks multiple dimensions of creator behavior and combines them into a weighted reputation score.

## Features

### Creator Reputation Tracking
- Creator registration and profile management
- Multi-dimensional reputation scoring system
- Verification status for creator authenticity
- Historical tracking from registration block height
- Total sales volume and collection count metrics

### Collection Management
- Create and track multiple collections per creator
- Record collection metadata including name and total items
- Track sales metrics (items sold, total volume, average price)
- Performance scoring based on sell-through rate and volume
- Configurable royalty percentages (0-25%)

### Royalty Compliance Monitoring
- Automated tracking of expected vs. received royalty payments
- Per-sale royalty record maintenance
- Compliance scoring based on payment fulfillment
- Transparent royalty payment history

### Metadata Quality Verification
- Oracle-based metadata verification system
- IPFS verification status tracking
- Standards compliance checking
- Quality scoring (0-100 scale)
- Timestamped verification records

### Weighted Reputation Scoring
The overall creator reputation score is calculated using four weighted components:
- **Authenticity Score** (30%): Manual verification by contract owner
- **Royalty Compliance Score** (30%): Automated calculation based on payment history
- **Performance Score** (25%): Collection sales metrics and market performance
- **Metadata Quality Score** (15%): Oracle-verified metadata standards compliance

## Technical Specifications

### Platform
- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity v3
- **Contract Version**: 1.0.0

### Data Structures

#### Creator Profile
```clarity
{
  verified: bool,
  authenticity-score: uint,
  royalty-compliance-score: uint,
  total-collections: uint,
  total-sales-volume: uint,
  joined-height: uint
}
```

#### Collection Data
```clarity
{
  name: (string-ascii 50),
  total-items: uint,
  items-sold: uint,
  total-volume: uint,
  avg-sale-price: uint,
  performance-score: uint,
  metadata-quality-score: uint,
  metadata-verified: bool,
  royalty-percentage: uint,
  royalty-payments-received: uint,
  royalty-payments-expected: uint
}
```

#### Metadata Verification
```clarity
{
  oracle: principal,
  verified-at: uint,
  quality-score: uint,
  ipfs-verified: bool,
  standards-compliant: bool
}
```

### Error Codes
- `u100`: Owner-only function
- `u101`: Not authorized
- `u102`: Creator not found
- `u103`: Collection not found
- `u104`: Invalid score value
- `u105`: Oracle not authorized
- `u106`: Already verified
- `u107`: Not verified

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js (for testing)
- Git

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd CreatorScore
```

2. Navigate to the contract directory:
```bash
cd CreatorScore_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract setup:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Register as a Creator

```clarity
(contract-call? .CreatorScore register-creator)
```

New creators start with default scores:
- Authenticity score: 50
- Royalty compliance score: 50
- Verified status: false

### Create a Collection

```clarity
(contract-call? .CreatorScore create-collection
  "My NFT Collection"  ;; Collection name
  u1000                ;; Total items
  u500)                ;; 5% royalty (500 basis points)
```

Returns the new collection ID (starting from 1).

### Record a Sale

```clarity
(contract-call? .CreatorScore record-sale
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; Creator address
  u1                                              ;; Collection ID
  u10000000)                                      ;; Sale price in microSTX
```

Updates collection metrics and creator total volume.

### Record Royalty Payment

```clarity
(contract-call? .CreatorScore record-royalty-payment
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; Creator address
  u1                                              ;; Collection ID
  u1                                              ;; Sale ID
  u10000000                                       ;; Sale price
  u500000)                                        ;; Royalty paid (5% of sale)
```

Automatically updates royalty compliance score.

### Oracle Metadata Verification

```clarity
(contract-call? .CreatorScore verify-metadata
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; Creator address
  u1                                              ;; Collection ID
  u95                                             ;; Quality score (0-100)
  true                                            ;; IPFS verified
  true)                                           ;; Standards compliant
```

Requires caller to be an authorized oracle.

### Query Creator Reputation

```clarity
(contract-call? .CreatorScore get-creator-reputation-score
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

Returns the weighted overall reputation score.

### Query Collection Details

```clarity
(contract-call? .CreatorScore get-collection
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; Creator address
  u1)                                             ;; Collection ID
```

Returns complete collection data including performance and metadata scores.

## Contract Functions Documentation

### Public Functions

#### Creator Management

**register-creator**
- Parameters: None
- Returns: `(response bool uint)`
- Description: Registers the transaction sender as a new creator
- Initial scores: authenticity (50), royalty compliance (50)

**verify-creator**
- Parameters: `(creator principal) (authenticity-score uint)`
- Returns: `(response bool uint)`
- Access: Owner only
- Description: Verifies a creator's authenticity and sets their authenticity score (0-100)

#### Collection Functions

**create-collection**
- Parameters: `(name (string-ascii 50)) (total-items uint) (royalty-percentage uint)`
- Returns: `(response uint uint)`
- Description: Creates a new collection for the caller
- Constraints: Royalty percentage must be ≤ 2500 (25%)

**update-performance-score**
- Parameters: `(creator principal) (collection-id uint)`
- Returns: `(response bool uint)`
- Description: Recalculates performance score based on sell-through rate and volume

#### Sales and Royalty Tracking

**record-sale**
- Parameters: `(creator principal) (collection-id uint) (sale-price uint)`
- Returns: `(response bool uint)`
- Description: Records a sale, updates volume metrics and expected royalties

**record-royalty-payment**
- Parameters: `(creator principal) (collection-id uint) (sale-id uint) (sale-price uint) (royalty-paid uint)`
- Returns: `(response bool uint)`
- Description: Records royalty payment and updates compliance score

#### Metadata Verification

**verify-metadata**
- Parameters: `(creator principal) (collection-id uint) (quality-score uint) (ipfs-verified bool) (standards-compliant bool)`
- Returns: `(response bool uint)`
- Access: Authorized oracles only
- Description: Submits metadata verification results for a collection

#### Oracle Management

**authorize-oracle**
- Parameters: `(oracle principal)`
- Returns: `(response bool uint)`
- Access: Owner only
- Description: Authorizes an address to perform metadata verification

**revoke-oracle**
- Parameters: `(oracle principal)`
- Returns: `(response bool uint)`
- Access: Owner only
- Description: Revokes oracle authorization

**set-oracle-fee**
- Parameters: `(new-fee uint)`
- Returns: `(response bool uint)`
- Access: Owner only
- Description: Updates the oracle verification fee

#### Score Updates

**update-royalty-compliance-score**
- Parameters: `(creator principal) (collection-id uint)`
- Returns: `(response uint uint)`
- Description: Recalculates royalty compliance score based on payments received vs. expected

**update-creator-score**
- Parameters: `(creator principal)`
- Returns: `(response bool uint)`
- Description: Updates the creator's overall reputation scores based on all collections

### Read-Only Functions

**get-creator**
- Parameters: `(creator principal)`
- Returns: `(optional creator-data)`
- Description: Retrieves complete creator profile

**get-collection**
- Parameters: `(creator principal) (collection-id uint)`
- Returns: `(optional collection-data)`
- Description: Retrieves collection details and metrics

**get-metadata-verification**
- Parameters: `(creator principal) (collection-id uint)`
- Returns: `(optional verification-data)`
- Description: Retrieves metadata verification record

**get-royalty-record**
- Parameters: `(creator principal) (collection-id uint) (sale-id uint)`
- Returns: `(optional royalty-data)`
- Description: Retrieves specific royalty payment record

**is-oracle-authorized**
- Parameters: `(oracle principal)`
- Returns: `bool`
- Description: Checks if an address is an authorized oracle

**get-oracle-fee**
- Parameters: None
- Returns: `uint`
- Description: Returns current oracle verification fee (default: 1 STX)

**get-creator-reputation-score**
- Parameters: `(creator principal)`
- Returns: `(response uint uint)`
- Description: Calculates and returns weighted overall reputation score

**get-creator-collection-count**
- Parameters: `(creator principal)`
- Returns: `uint`
- Description: Returns total number of collections created by the creator

## Deployment Guide

### Local Development (Devnet)

1. Start a local Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
(contract-call? .CreatorScore register-creator)
```

3. Test contract functions in the console environment.

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p testnet
```

3. Note the deployed contract address for integration.

### Mainnet Deployment

1. Review and audit the contract thoroughly

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p mainnet
```

4. Verify deployment on Stacks Explorer

### Post-Deployment Setup

1. Authorize initial oracles:
```clarity
(contract-call? .CreatorScore authorize-oracle 'SP...)
```

2. Set appropriate oracle fee if different from default:
```clarity
(contract-call? .CreatorScore set-oracle-fee u2000000) ;; 2 STX
```

3. Document the contract address for integration partners

## Integration Guide

### For NFT Marketplaces

1. Call `record-sale` when a sale completes
2. Call `record-royalty-payment` when royalties are distributed
3. Display `get-creator-reputation-score` on creator profiles
4. Show collection metadata verification status from `get-collection`

### For Creator Platforms

1. Guide creators to call `register-creator` during onboarding
2. Help creators call `create-collection` when launching new collections
3. Display reputation scores prominently on creator dashboards
4. Provide transparency into score calculation components

### For Oracle Services

1. Obtain authorization from contract owner via `authorize-oracle`
2. Implement metadata verification logic (IPFS availability, standard compliance)
3. Submit verification results via `verify-metadata`
4. Handle oracle fee payments appropriately

## Security Considerations

### Access Control
- Only the contract owner can verify creator authenticity
- Only authorized oracles can verify metadata
- Creators cannot manipulate their own scores directly
- All score updates are based on verifiable on-chain data

### Input Validation
- Royalty percentages capped at 25% (2500 basis points)
- Quality scores validated to 0-100 range
- All score calculations use safe math operations
- Principal verification for all creator and collection queries

### Data Integrity
- Immutable historical records for all sales and royalty payments
- Timestamped verification records
- Atomic updates for related data structures
- Prevention of duplicate creator registration

### Best Practices
- Audit contract code before mainnet deployment
- Use multi-sig wallet for contract owner operations
- Establish oracle authorization criteria
- Monitor oracle verification quality
- Regularly review oracle authorization status
- Implement off-chain verification of oracle results
- Consider rate limiting for oracle submissions
- Maintain backup oracle services for redundancy

### Known Limitations
- Collection limit per creator: 10 (based on fold implementation)
- Historical data limited to on-chain storage constraints
- Score updates may require explicit function calls
- Oracle centralization risk if single oracle authorized

## Reputation Score Calculation

The overall reputation score uses a weighted average formula:

```
Reputation Score = (Authenticity × 30%) + (Royalty Compliance × 30%) +
                   (Performance × 25%) + (Metadata Quality × 15%)
```

### Component Scores

**Authenticity Score (0-100)**
- Manually set by contract owner
- Based on off-chain identity verification
- Default: 50 (unverified)

**Royalty Compliance Score (0-100)**
- Calculated as: (Royalties Received / Royalties Expected) × 100
- Averaged across all creator collections
- Default: 50 or 100 if no royalties expected

**Performance Score (0-100)**
- Based on: (Sell-through Rate + Volume Score) / 2
- Sell-through Rate: (Items Sold / Total Items) × 100
- Volume Score: Scaled based on total volume thresholds
- Default: 50

**Metadata Quality Score (0-100)**
- Set by authorized oracles
- Based on IPFS verification and standards compliance
- Averaged across verified collections
- Default: 0 (unverified)

## Development

### Project Structure
```
CreatorScore/
├── README.md
└── CreatorScore_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── contracts/
    │   └── CreatorScore.clar
    └── settings/
        ├── Devnet.toml
        ├── Testnet.toml
        └── Mainnet.toml
```

### Contributing

When contributing to this project:

1. Review the contract code thoroughly
2. Follow Clarity best practices
3. Add comprehensive test coverage
4. Document all changes
5. Consider gas optimization
6. Maintain backward compatibility when possible

## License

This project is provided as-is for educational and development purposes. Review and audit thoroughly before production use.

## Support

For questions, issues, or contributions:
- Review the contract code in `CreatorScore_contract/contracts/CreatorScore.clar`
- Check Clarity documentation: https://docs.stacks.co/clarity
- Stacks blockchain documentation: https://docs.stacks.co

## Acknowledgments

Built with Clarinet and the Stacks blockchain ecosystem tools.
