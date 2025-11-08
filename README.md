# Hurricane Landfall Protection Cover

A decentralized parametric insurance system built on Stacks blockchain that provides automated hurricane protection coverage based on verifiable weather data.

## Overview

The Hurricane Landfall Protection Cover is a smart contract-based parametric insurance solution that automatically triggers payouts based on objective, verifiable hurricane data. Unlike traditional insurance that requires lengthy claims processing, this system provides instant settlements when predetermined hurricane conditions are met at specified trigger zones.

## System Architecture

The system consists of three interconnected smart contracts:

### 1. NHC Storm Data Oracle (`nhc-storm-data-oracle.clar`)
Acts as the primary data feed for hurricane information from the National Hurricane Center (NHC). This oracle contract stores and manages:
- Hurricane tracking data with sustained wind speeds
- Geographic coordinates of storm positions
- Storm identification and classification
- Timestamp verification for data freshness

### 2. Landfall Verification Attestation (`landfall-verification-attestation.clar`)
Provides authoritative verification of hurricane landfall events. This contract:
- Records confirmed landfall events at designated trigger zones
- Categorizes hurricanes using the Saffir-Simpson scale (Category 1-5)
- Validates geographic proximity to insured locations
- Maintains immutable landfall records for audit purposes

### 3. Business Interruption Payouts (`business-interruption-payouts.clar`)
Manages the insurance policies and automated payout distribution. This contract:
- Handles policy registration and premium payments
- Defines coverage zones and payout tiers
- Executes automatic payouts based on verified landfall data
- Calculates payout amounts based on hurricane category and proximity

## Key Features

### Parametric Insurance Model
- **Objective Triggers**: Payouts are triggered by measurable parameters (wind speed, category, location)
- **No Claims Process**: Automated execution eliminates traditional claims paperwork
- **Transparent Rules**: All payout conditions are encoded in smart contracts
- **Instant Settlement**: Immediate payout upon verification of trigger conditions

### Hurricane Coverage Parameters
- **Wind Speed Monitoring**: Tracks sustained wind speeds from NHC advisories
- **Category-Based Payouts**: Tiered compensation based on Saffir-Simpson category
- **Geographic Precision**: GPS coordinate verification for landfall locations
- **Proximity Calculation**: Distance-based payout adjustments

### Decentralized Verification
- **Oracle-Based Data**: Reliable hurricane data from National Hurricane Center
- **Multi-Step Attestation**: Independent verification before payout execution
- **Immutable Records**: Blockchain-stored evidence for all transactions
- **Trustless Automation**: Smart contract execution without intermediaries

## How It Works

### For Policyholders

1. **Purchase Coverage**
   - Specify insured location coordinates
   - Select coverage tier and trigger zone radius
   - Pay premium to activate policy

2. **Automatic Monitoring**
   - NHC Storm Data Oracle continuously updates hurricane information
   - System monitors proximity to your insured location
   - No action required from policyholder

3. **Instant Payout**
   - When hurricane makes landfall within trigger zone
   - Payout automatically calculated based on category and proximity
   - Funds transferred immediately to policyholder wallet

### Payout Calculation

Payouts are determined by:
- **Hurricane Category**: Higher categories trigger larger payouts
  - Category 1: Base payout
  - Category 2: 1.5x base payout
  - Category 3: 2.5x base payout
  - Category 4: 4x base payout
  - Category 5: 6x base payout
- **Proximity Factor**: Closer impacts receive higher compensation
- **Coverage Tier**: Premium level determines maximum payout

## Use Cases

### Coastal Businesses
Protect against revenue loss from hurricane-related closures and disruptions.

### Property Owners
Supplement traditional insurance with fast liquidity for immediate storm recovery needs.

### Event Organizers
Cover cancellation costs when hurricanes threaten outdoor events in coastal areas.

### Supply Chain Management
Compensate for logistics disruptions caused by hurricane landfalls.

## Technical Specifications

- **Blockchain**: Stacks (Bitcoin settlement layer)
- **Smart Contract Language**: Clarity
- **Data Source**: National Hurricane Center (NHC)
- **Coordinate System**: Decimal degrees GPS coordinates
- **Hurricane Scale**: Saffir-Simpson Hurricane Wind Scale (1-5)

## Benefits

### Speed
Instant payout upon verified landfall event—no waiting for adjusters or paperwork.

### Transparency
All rules, data, and transactions visible on the blockchain.

### Trust
Smart contracts execute exactly as programmed—no discretionary denials.

### Accessibility
Anyone can purchase coverage without traditional insurance intermediaries.

### Cost Efficiency
Automated execution reduces administrative overhead and premiums.

## Security Considerations

- **Oracle Integrity**: Data feeds from authoritative NHC sources
- **Verification Layer**: Multi-contract attestation prevents fraudulent triggers
- **Immutable Contracts**: Code auditable and unchangeable after deployment
- **Bitcoin Finality**: Settlement security inherited from Bitcoin blockchain

## Getting Started

### Prerequisites
- Stacks wallet (Hiro Wallet, Xverse, or compatible)
- STX tokens for premium payments and gas fees
- Understanding of parametric insurance principles

### Development Setup
```bash
# Install Clarinet
curl -L https://github.com/hirosystems/clarinet/releases/download/v2.0.0/clarinet-linux-x64.tar.gz | tar xz

# Clone repository
git clone https://github.com/xbsjznzn-ai/Hurricane-Landfall-Protection-Cover.git
cd Hurricane-Landfall-Protection-Cover

# Check contracts
clarinet check

# Run tests
clarinet test
```

## Contract Deployment

Contracts must be deployed in the following order:
1. `nhc-storm-data-oracle` (data foundation)
2. `landfall-verification-attestation` (verification layer)
3. `business-interruption-payouts` (payout execution)

## Governance

Contract parameters that may be updated through governance:
- Oracle data sources and update frequency
- Hurricane category payout multipliers
- Trigger zone radius definitions
- Premium calculation formulas

## Future Enhancements

- Integration with additional weather data oracles for redundancy
- Expansion to other parametric coverages (floods, earthquakes, wildfires)
- Dynamic pricing based on historical storm patterns
- Reinsurance pool for large-scale events
- Multi-signature oracle verification

## License

MIT License - See LICENSE file for details

## Disclaimer

This is a parametric insurance product that pays based on verified hurricane parameters, not actual losses incurred. Policyholders should understand that payouts may not correspond to actual damages. This product does not replace comprehensive property insurance and should be considered supplemental coverage.

## Contact & Support

- **GitHub**: https://github.com/xbsjznzn-ai/Hurricane-Landfall-Protection-Cover
- **Issues**: Report bugs and feature requests via GitHub Issues
- **Documentation**: Full API documentation available in `/docs` folder

## Acknowledgments

- National Hurricane Center for authoritative storm data
- Stacks Foundation for blockchain infrastructure
- Clarity language design team for smart contract security
- Open-source contributors to the parametric insurance ecosystem

---

**Built with Clarity on Stacks • Powered by Bitcoin Security**
