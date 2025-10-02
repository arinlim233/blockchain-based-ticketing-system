# Blockchain-Based Ticketing System

A decentralized platform for issuing, selling, and verifying event tickets to prevent fraud and scalping using Clarity smart contracts on the Stacks blockchain.

## 🎯 Overview

This system leverages blockchain technology to create tamper-proof event tickets that eliminate common issues like counterfeiting, unauthorized resales, and scalping. The platform consists of two main smart contracts that work together to provide a complete ticketing ecosystem.

## 🏗 Architecture

### Smart Contracts

1. **Ticket Registry Contract** (`ticket-registry.clar`)
   - Mints authentic event tickets as NFTs
   - Verifies ticket ownership and authenticity
   - Manages event creation and ticket allocation
   - Tracks ticket status and transfers

2. **Resale Contract** (`resale-contract.clar`)
   - Enables secure peer-to-peer ticket resales
   - Implements price caps to prevent excessive scalping
   - Manages escrow for safe transactions
   - Validates resale eligibility and terms

## ✨ Key Features

### Anti-Fraud Protection
- **Immutable Tickets**: Each ticket is minted as a unique NFT that cannot be duplicated
- **Cryptographic Verification**: Tickets are verifiable on-chain without intermediaries
- **Ownership Tracking**: Complete audit trail of ticket ownership and transfers

### Scalping Prevention
- **Price Capping**: Maximum resale prices enforced by smart contract logic
- **Authorized Resales**: Only legitimate ticket holders can initiate resales
- **Transfer Limits**: Configurable limits on ticket transfers per event

### Event Management
- **Flexible Event Creation**: Support for various event types and configurations
- **Dynamic Pricing**: Ability to adjust ticket prices based on demand
- **Capacity Management**: Automatic enforcement of venue capacity limits

## 🚀 Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) - Stacks smart contract development toolkit
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Git](https://git-scm.com/)

### Installation

1. Clone the repository:
```bash
git clone https://github.com/arinlim233/blockchain-based-ticketing-system.git
cd blockchain-based-ticketing-system
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

### Development Workflow

1. **Contract Development**: Smart contracts are located in the `contracts/` directory
2. **Testing**: Run tests using `clarinet test`
3. **Deployment**: Deploy to testnet/mainnet using Clarinet deployment plans

## 📋 Contract Functions

### Ticket Registry Contract

#### Core Functions
- `create-event`: Initialize a new event with ticket allocation
- `mint-ticket`: Issue a new ticket for an event
- `verify-ticket`: Validate ticket authenticity and ownership
- `transfer-ticket`: Transfer ticket ownership
- `get-ticket-info`: Retrieve ticket metadata and status

#### Administrative Functions
- `set-event-status`: Control event lifecycle (active, paused, cancelled)
- `update-event-details`: Modify event information
- `get-event-stats`: Retrieve event metrics and sales data

### Resale Contract

#### Core Functions
- `list-for-resale`: Put a ticket up for resale with price cap validation
- `purchase-resale`: Buy a ticket from the resale market
- `cancel-listing`: Remove a ticket from resale listings
- `get-listing-details`: Retrieve resale listing information

#### Market Functions
- `set-price-cap`: Configure maximum resale price multiplier
- `get-market-stats`: Retrieve resale market statistics
- `validate-resale`: Check if a resale meets all requirements

## 🔒 Security Features

### Access Control
- **Role-Based Permissions**: Different access levels for event organizers, ticket holders, and administrators
- **Ownership Validation**: All operations require proper ownership verification
- **Anti-Replay Protection**: Prevents duplicate transactions and replay attacks

### Economic Security
- **Escrow Mechanism**: Secure fund holding during resale transactions
- **Fee Structure**: Transparent fee collection for platform sustainability
- **Price Controls**: Built-in mechanisms to prevent price manipulation

## 🧪 Testing

The project includes comprehensive test suites for both contracts:

```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/ticket-registry_test.ts

# Check contract syntax
clarinet check
```

### Test Coverage
- Unit tests for all public functions
- Integration tests for cross-contract interactions
- Edge case testing for security vulnerabilities
- Performance benchmarks for gas optimization

## 🚀 Deployment

### Testnet Deployment
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## 📊 Use Cases

### Event Organizers
- Create secure, fraud-resistant ticketing systems
- Reduce costs associated with traditional ticketing platforms
- Gain better control over ticket distribution and resales
- Access real-time analytics and transparent reporting

### Ticket Buyers
- Guarantee ticket authenticity and ownership
- Participate in fair, regulated resale markets
- Benefit from transparent pricing and fee structures
- Enjoy seamless, trustless transactions

### Venues and Partners
- Implement standardized ticketing across multiple events
- Integrate with existing event management systems
- Reduce fraud-related losses and disputes
- Access valuable data insights for business optimization

## 🛣 Roadmap

### Phase 1: Core Infrastructure
- ✅ Basic ticket minting and verification
- ✅ Simple resale mechanism with price caps
- ✅ Event creation and management

### Phase 2: Advanced Features
- 🔄 Multi-tier ticket types and pricing
- 🔄 Dynamic pricing algorithms
- 🔄 Integration with payment providers

### Phase 3: Ecosystem Expansion
- 📋 Mobile app development
- 📋 Third-party integrations
- 📋 Cross-chain compatibility

## 🤝 Contributing

We welcome contributions from the community! Please read our contributing guidelines and submit pull requests for any improvements.

### Development Guidelines
- Follow Clarity best practices and style guidelines
- Include comprehensive tests for new features
- Update documentation for any API changes
- Ensure all security considerations are addressed

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🔗 Resources

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity/)
- [Clarinet Documentation](https://docs.hiro.so/clarinet/)
- [Smart Contract Security Guidelines](https://docs.stacks.co/clarity/security/)

## 📞 Support

For questions, issues, or contributions, please:
- Open an issue on GitHub
- Join our community discussions
- Review the documentation and examples

---

Built with ❤️ using Clarity and the Stacks blockchain ecosystem.