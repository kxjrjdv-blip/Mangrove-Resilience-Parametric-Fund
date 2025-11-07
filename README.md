# Mangrove Resilience Parametric Fund

## Overview

The Mangrove Resilience Parametric Fund is a blockchain-based parametric insurance system designed to protect and restore mangrove ecosystems through automated payouts triggered by environmental data. This system enables rapid response to storm damage and sediment loss, ensuring timely funding for mangrove restoration efforts.

## Problem Statement

Mangrove forests are critical coastal ecosystems that protect shorelines from storm surges, prevent erosion, and support biodiversity. However, these ecosystems face increasing threats from:

- **Storm Damage**: Hurricanes and tropical storms cause significant destruction to mangrove stands
- **Sediment Loss**: Erosion and turbidity reduce the sediment base necessary for mangrove survival
- **Restoration Delays**: Traditional insurance and funding mechanisms are slow, leaving damaged areas vulnerable

## Solution

This parametric fund provides automated, data-driven payouts to verified restoration crews and nurseries when predefined environmental thresholds are breached. By leveraging smart contracts on the Stacks blockchain, the system ensures:

- **Rapid Response**: Automatic disbursements within hours of triggering events
- **Transparency**: All transactions and oracle data are publicly verifiable
- **Efficiency**: No lengthy claims processes or manual assessments required
- **Trust**: Immutable smart contracts eliminate intermediaries

## System Architecture

### Core Components

#### 1. Storm Surge Oracle
Monitors and reports real-time meteorological and oceanographic data near mangrove stands:
- Wave height and energy metrics
- Wind field measurements and sustained wind speeds
- Storm surge height relative to baseline
- Geographic coordinates of affected areas

#### 2. Sediment Retention Index
Tracks indicators of erosion risk and sediment stability:
- Suspended sediment concentration (SSC)
- Water turbidity levels
- Shoreline retreat measurements
- Sediment deposition rates

#### 3. Restoration Payouts
Manages the automated disbursement system:
- Registration of verified restoration crews and nurseries
- Payout calculation based on damage severity
- Fund pool management and contribution tracking
- Disbursement history and audit trails

## How It Works

### 1. Fund Initialization
- Project administrators deploy the smart contracts
- Contributors deposit STX tokens into the fund pool
- Restoration organizations register and verify their credentials

### 2. Monitoring Phase
- Oracles continuously collect environmental data from monitoring stations
- Data is validated and recorded on-chain at regular intervals
- Baseline conditions are established for each monitored location

### 3. Event Detection
- When storm surge heights exceed thresholds (e.g., >2 meters)
- When sediment loss indicators breach critical levels
- When combined risk factors meet triggering criteria

### 4. Automatic Payout
- Smart contract calculates payout amounts based on damage severity
- Funds are automatically transferred to registered restoration crews
- Payout details are recorded immutably on the blockchain

### 5. Restoration & Reporting
- Recipients use funds for immediate restoration activities
- Progress reports are submitted (optional, for transparency)
- System tracks restoration outcomes over time

## Technical Specifications

### Blockchain
- **Network**: Stacks (Bitcoin-secured L2)
- **Language**: Clarity smart contracts
- **Consensus**: Proof of Transfer (PoX)

### Smart Contracts
- **storm-surge-oracle.clar**: Oracle data management and validation
- **sediment-retention-index.clar**: Erosion metrics tracking
- **restoration-payouts.clar**: Payout logic and fund distribution

### Data Sources
- NOAA tide gauges and weather stations
- Remote sensing satellites (Landsat, Sentinel)
- Local environmental monitoring equipment
- Coastal erosion surveys

## Benefits

### For Mangrove Ecosystems
- Faster restoration after damaging events
- Reduced long-term degradation
- Enhanced resilience to future storms

### For Restoration Organizations
- Guaranteed funding when damage occurs
- No paperwork or claims delays
- Predictable cash flow for emergency response

### For Funders & Donors
- Complete transparency of fund usage
- Verifiable impact on ecosystem health
- Lower administrative overhead

## Use Cases

1. **Post-Hurricane Response**: Immediate funding for replanting after major storms
2. **Erosion Mitigation**: Proactive sediment stabilization when erosion accelerates
3. **Climate Adaptation**: Building resilient coastal buffers in vulnerable regions
4. **Conservation Finance**: New funding mechanism for ecosystem-based adaptation

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm/yarn
- Stacks wallet (Hiro Wallet or Leather)

### Installation

```bash
# Clone the repository
git clone https://github.com/kxjrjdv-blip/Mangrove-Resilience-Parametric-Fund.git

# Navigate to project directory
cd Mangrove-Resilience-Parametric-Fund

# Install dependencies
npm install

# Run tests
clarinet test

# Check contracts
clarinet check
```

### Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet (requires configuration)
clarinet deploy --mainnet
```

## Contract Interactions

### Contributing to the Fund
```clarity
(contract-call? .restoration-payouts contribute-to-fund u1000000)
```

### Registering as a Restoration Crew
```clarity
(contract-call? .restoration-payouts register-crew "Coastal Restoration Co" "Location details")
```

### Submitting Oracle Data
```clarity
(contract-call? .storm-surge-oracle report-surge-data u250 u150 u200 latitude longitude)
```

## Security Considerations

- Oracle data must be validated before triggering payouts
- Multi-signature requirements for administrative functions
- Rate limiting to prevent oracle manipulation
- Time locks on critical parameter changes
- Regular security audits recommended

## Roadmap

- **Phase 1**: Core contract deployment and testing (Current)
- **Phase 2**: Oracle integration with real-world data sources
- **Phase 3**: Pilot program with selected restoration organizations
- **Phase 4**: Expansion to multiple geographic regions
- **Phase 5**: DAO governance for parameter adjustments

## Contributing

Contributions are welcome! Please see our contributing guidelines and submit pull requests for review.

## License

MIT License - See LICENSE file for details

## Contact

For questions, partnerships, or support:
- GitHub Issues: [Project Issues](https://github.com/kxjrjdv-blip/Mangrove-Resilience-Parametric-Fund/issues)
- Email: Via GitHub profile

## Acknowledgments

- NOAA for environmental data standards
- Stacks Foundation for blockchain infrastructure
- Mangrove conservation organizations worldwide
- Climate adaptation research community

---

**Disclaimer**: This is a parametric system based on predefined triggers. It does not replace comprehensive insurance or guarantee specific restoration outcomes. Always conduct proper due diligence before contributing funds or relying on payouts.
