
A decentralized platform for buying and selling access to academic and health research datasets using blockchain technology. This system enables researchers, institutions, and data providers to monetize their datasets while maintaining control over access rights and pricing.

## Overview

The Research Data Marketplace smart contract provides a secure, transparent mechanism for trading access to research datasets. Dataset owners can list their data with custom pricing, access duration, and licensing terms, while buyers can purchase time-limited access tokens using STX.

## Key Features

- **Dataset Registration**: Publishers can register datasets with metadata, pricing, and access terms
- **Token-Based Access**: Buyers purchase time-limited access passes to specific datasets
- **Revenue Tracking**: Automatic payment distribution and revenue tracking for publishers
- **Access Verification**: On-chain verification of valid access rights
- **Dataset Updates**: Publishers can update pricing and availability
- **Access Revocation**: Publishers can revoke individual access grants when needed
- **Purchase History**: Complete transaction history for buyers and sellers

## How It Works

1. **Publishing**: Data providers register their datasets on-chain with title, description, price, and access duration
2. **Discovery**: Buyers browse available datasets and view metadata
3. **Purchase**: Buyers pay STX to receive time-limited access tokens
4. **Access**: The contract validates access rights based on purchase timestamp and duration
5. **Revenue**: Publishers receive payments directly and can track total earnings

## Contract Functions

### Publisher Functions
- `register-dataset`: List a new dataset with pricing and terms
- `update-dataset-price`: Modify the cost of dataset access
- `toggle-dataset-availability`: Enable or disable purchases
- `revoke-access`: Remove access rights from specific buyer
- `withdraw-earnings`: Claim accumulated revenue

### Buyer Functions
- `purchase-access`: Buy time-limited access to a dataset
- `check-access`: Verify current access rights to a dataset
- `get-access-expiry`: View when access expires

### Query Functions
- `get-dataset-info`: Retrieve full dataset metadata
- `get-publisher-stats`: View publisher's total datasets and revenue
- `get-buyer-purchases`: List all datasets a buyer has accessed

## Technical Details

- Built with Clarity smart contract language
- Deployed on Stacks blockchain
- STX-based payments
- Block-height based access duration
- Owner-controlled administration

## Use Cases

- Academic institutions selling research data
- Healthcare organizations monetizing anonymized patient datasets
- Scientific studies offering raw experimental data
- Market research firms licensing survey results
- Genomics companies providing DNA analysis datasets
- Climate research organizations sharing environmental data

## Getting Started

```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Deploy to testnet
clarinet deploy --testnet
```

## Security Considerations

- Publishers maintain full control over their datasets
- Access rights are immutable once purchased (unless revoked)
- All transactions are recorded on-chain
- Price updates don't affect existing purchases
- Revenue can only be withdrawn by dataset publisher

## License

MIT License
