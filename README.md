# ImpactFi - NGO Impact Tokens System

## Overview

ImpactFi is a blockchain-based system that creates verifiable proof of delivered aid through Impact Tokens. This system enables NGOs to register, track aid distribution, and issue cryptographic tokens that prove actual impact delivery to beneficiaries.

## System Architecture

The ImpactFi system consists of two main smart contracts:

### 1. Impact Registry Contract (`impact-registry.clar`)
- **NGO Registration**: Manages NGO registration and verification
- **Impact Token Management**: Issues and tracks Impact Tokens
- **Beneficiary Management**: Maintains beneficiary records
- **Impact Metrics**: Tracks total impact delivered per NGO

### 2. Aid Verification Contract (`aid-verification.clar`)
- **Aid Campaign Creation**: NGOs can create aid distribution campaigns
- **Delivery Verification**: Multi-signature verification of aid delivery
- **Token Issuance**: Automatic Impact Token generation upon verified delivery
- **Audit Trail**: Immutable record of all aid transactions

## Key Features

### 🌍 NGO Registration & Verification
- NGOs register with verified credentials
- Admin approval process for legitimacy
- Reputation scoring based on successful deliveries

### 📦 Aid Campaign Management
- Create structured aid campaigns with specific goals
- Define aid types, quantities, and target beneficiaries
- Set verification requirements and timelines

### ✅ Multi-Signature Verification
- Required signatures from NGO, beneficiary, and independent verifier
- Prevents fraud and ensures actual delivery
- Timestamped verification records

### 🪙 Impact Token Generation
- ERC-20 style tokens representing verified impact
- Each token tied to specific aid delivery event
- Tradeable proof of social impact

### 📊 Transparency & Auditability
- All transactions recorded on blockchain
- Public query functions for impact verification
- Real-time tracking of NGO performance metrics

## Smart Contract Functions

### Impact Registry Contract

#### Public Functions
- `register-ngo`: Register a new NGO with credentials
- `approve-ngo`: Admin function to approve registered NGOs
- `update-ngo-info`: Update NGO information
- `add-beneficiary`: Register beneficiaries in the system
- `mint-impact-tokens`: Issue Impact Tokens for verified aid

#### Read-Only Functions
- `get-ngo-info`: Retrieve NGO details and status
- `get-beneficiary-info`: Get beneficiary information
- `get-impact-token-balance`: Check Impact Token balance
- `get-total-impact`: Get total impact delivered by NGO

### Aid Verification Contract

#### Public Functions
- `create-aid-campaign`: Create new aid distribution campaign
- `submit-delivery-proof`: Submit proof of aid delivery
- `verify-delivery`: Verify aid delivery (multi-sig required)
- `close-campaign`: Close completed campaigns

#### Read-Only Functions
- `get-campaign-info`: Retrieve campaign details
- `get-delivery-status`: Check delivery verification status
- `get-campaign-impact`: Calculate total campaign impact
- `is-delivery-verified`: Check if specific delivery is verified

## Data Structures

### NGO Registration
```clarity
{
  ngo-id: uint,
  name: (string-ascii 100),
  registration-date: uint,
  total-impact-tokens: uint,
  reputation-score: uint,
  is-approved: bool,
  contact-info: (string-ascii 200)
}
```

### Aid Campaign
```clarity
{
  campaign-id: uint,
  ngo-id: uint,
  title: (string-ascii 100),
  description: (string-ascii 500),
  aid-type: (string-ascii 50),
  target-beneficiaries: uint,
  total-budget: uint,
  start-date: uint,
  end-date: uint,
  is-active: bool
}
```

### Delivery Record
```clarity
{
  delivery-id: uint,
  campaign-id: uint,
  beneficiary-id: uint,
  aid-amount: uint,
  delivery-date: uint,
  ngo-signature: bool,
  beneficiary-signature: bool,
  verifier-signature: bool,
  is-verified: bool,
  impact-tokens-issued: uint
}
```

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js for testing
- Stacks wallet for interaction

### Installation
1. Clone this repository
2. Navigate to the project directory
3. Run `clarinet check` to verify contract syntax
4. Run `clarinet test` to execute test suite

### Testing
```bash
# Check contract syntax
clarinet check

# Run all tests
clarinet test

# Run specific test file
clarinet test tests/impact-registry_test.ts
```

### Deployment
```bash
# Deploy to devnet
clarinet deploy --devnet

# Deploy to testnet
clarinet deploy --testnet
```

## Usage Examples

### Register an NGO
```clarity
(contract-call? .impact-registry register-ngo 
  "Global Aid Foundation" 
  "Providing emergency aid worldwide" 
  "contact@globalaid.org")
```

### Create Aid Campaign
```clarity
(contract-call? .aid-verification create-aid-campaign 
  u1 ; ngo-id
  "Emergency Food Distribution" 
  "Providing meals to flood victims" 
  "food-packages" 
  u1000 ; target beneficiaries
  u50000) ; budget in STX
```

### Verify Delivery
```clarity
(contract-call? .aid-verification verify-delivery 
  u1 ; delivery-id
  true) ; verification status
```

## Token Economics

- **Impact Tokens** are minted upon verified aid delivery
- Token amount correlates with aid value and impact measurement
- Tokens can be used for:
  - Funding future campaigns
  - Trading on secondary markets
  - Reputation building for NGOs
  - Donor confidence and transparency

## Security Features

- Multi-signature verification prevents single points of failure
- Admin controls for NGO approval and system management
- Immutable audit trail for all transactions
- Role-based access control for different user types

## Roadmap

- [ ] Integration with real-world identity verification
- [ ] Mobile app for beneficiaries and field workers
- [ ] Advanced analytics and impact measurement
- [ ] Cross-chain compatibility
- [ ] Government partnership integrations

## Contributing

1. Fork the repository
2. Create your feature branch
3. Write comprehensive tests
4. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contact

For questions, suggestions, or partnerships, please contact:
- Email: hello@impactfi.org
- Twitter: @ImpactFiDAO
- Discord: discord.gg/impactfi

---

**ImpactFi - Proving Impact, Building Trust** 🌍✨