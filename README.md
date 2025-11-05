# Photography Licensing Smart Contract

A comprehensive Clarity smart contract for managing photography licensing on the Stacks blockchain. This contract enables photographers to register their work, set flexible pricing, and sell time-bound licenses while automatically handling payments and royalties.

## Features

### Core Functionality
- **Photo Registration**: Upload photography metadata with IPFS hashes
- **Multi-tier Licensing**: 4 license types (Personal, Commercial, Editorial, Exclusive)
- **Time-bound Licenses**: Set expiration periods in blocks
- **Exclusive Rights**: Prevent multiple licenses when exclusive is purchased
- **Automated Payments**: Instant STX distribution to photographers
- **Platform Revenue**: Configurable platform fee (default 5%, max 20%)

### Security Features
- Input validation for all user-provided data
- Authorization checks on all sensitive operations
- Overflow/underflow protection
- Active status validation
- Exclusive license conflict prevention

## Contract Architecture

### Data Structures

**Photos Map**
```clarity
{
  photographer: principal,
  title: string-ascii(100),
  description: string-utf8(500),
  ipfs-hash: string-ascii(64),
  thumbnail-hash: string-ascii(64),
  personal-price: uint,
  commercial-price: uint,
  editorial-price: uint,
  exclusive-price: uint,
  active: bool,
  created-at: uint,
  total-licenses: uint
}
```

**Licenses Map**
```clarity
{
  photo-id: uint,
  licensee: principal,
  license-type: uint,
  price-paid: uint,
  start-block: uint,
  duration-blocks: uint,
  active: bool,
  exclusive: bool
}
```

## Usage Guide

### For Photographers

**1. Register a Photo**
```clarity
(contract-call? .photo-license register-photo
  "Sunset Over Mountains"
  "Beautiful landscape captured at golden hour"
  "QmX7k9h2F3pL8mN6vR4tY9wZ5"
  "QmT3b6N8kL2jR9hM4cV7xF5"
  u1000000  ;; 1 STX personal
  u5000000  ;; 5 STX commercial
  u3000000  ;; 3 STX editorial
  u50000000 ;; 50 STX exclusive
)
```

**2. Update Photo Prices**
```clarity
(contract-call? .photo-license update-photo-prices
  u1  ;; photo-id
  u1500000  ;; new personal price
  u6000000  ;; new commercial price
  u4000000  ;; new editorial price
  u60000000 ;; new exclusive price
)
```

**3. Deactivate/Activate Photo**
```clarity
(contract-call? .photo-license update-photo-status u1 false)
```

**4. Revoke a License**
```clarity
(contract-call? .photo-license revoke-license u5)
```

### For Licensees

**Purchase a License**
```clarity
(contract-call? .photo-license purchase-license
  u1  ;; photo-id
  u2  ;; license-type (commercial)
  u144 ;; duration in blocks (~1 day)
)
```

**Check License Validity**
```clarity
(contract-call? .photo-license is-license-valid u3)
```

**View Your Licenses**
```clarity
(contract-call? .photo-license get-user-licenses tx-sender u1)
```

### For Platform Owners

**Adjust Platform Fee**
```clarity
(contract-call? .photo-license set-platform-fee u10) ;; Set to 10%
```

**Withdraw Revenue**
```clarity
(contract-call? .photo-license withdraw-platform-revenue 
  u50000000 
  'SP2ADMIN...
)
```

## License Types

| Type | ID | Use Case |
|------|-----|----------|
| **Personal** | `u1` | Non-commercial, personal use |
| **Commercial** | `u2` | Business and marketing use |
| **Editorial** | `u3` | News, blogs, educational content |
| **Exclusive** | `u4` | Sole rights, blocks all other licenses |

## Read-Only Functions

- `(get-photo photo-id)` - Retrieve photo details
- `(get-license license-id)` - Retrieve license details
- `(get-photographer-stats photographer)` - View earnings and stats
- `(get-user-licenses user photo-id)` - List user's licenses
- `(is-license-valid license-id)` - Check if license is active and not expired
- `(has-exclusive-license photo-id)` - Check exclusive status
- `(get-platform-fee)` - Current platform fee percentage
- `(get-total-revenue)` - Total platform earnings

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| `u100` | `err-owner-only` | Caller is not contract owner |
| `u101` | `err-not-found` | Resource does not exist |
| `u102` | `err-unauthorized` | Caller lacks permission |
| `u103` | `err-already-exists` | Resource already exists |
| `u104` | `err-invalid-price` | Price is zero or invalid |
| `u105` | `err-insufficient-payment` | Payment amount too low |
| `u106` | `err-expired` | License has expired |
| `u107` | `err-inactive` | Photo or license is inactive |
| `u108` | `err-transfer-failed` | STX transfer failed |
| `u109` | `err-invalid-duration` | Duration is zero or invalid |
| `u110` | `err-invalid-license-type` | License type not recognized |
| `u111` | `err-invalid-input` | Input validation failed |

## Payment Flow

1. User calls `purchase-license` with total price in STX
2. Contract receives payment
3. Platform fee calculated (default 5%)
4. Photographer receives (price - fee)
5. Platform fee stored in contract
6. License NFT created and tracked

## Best Practices

### For Photographers
- Use descriptive titles and detailed descriptions
- Store high-res images on IPFS, reference in contract
- Set competitive pricing across license tiers
- Monitor `photographer-stats` for performance tracking
- Deactivate photos if needed (doesn't affect existing licenses)

### For Licensees
- Always check license validity before use
- Purchase appropriate license type for your use case
- Note license duration (measured in blocks, ~10 min per block)
- Keep license IDs for verification purposes

### For Platform Operators
- Keep platform fee reasonable (recommended 5-10%)
- Regularly withdraw accumulated revenue
- Monitor `total-revenue` for financial tracking

## Block Time Reference

Stacks blocks average ~10 minutes:
- **1 hour**: ~6 blocks
- **1 day**: ~144 blocks
- **1 week**: ~1,008 blocks
- **30 days**: ~4,320 blocks
- **1 year**: ~52,560 blocks

## Development & Testing

```bash
# Check contract syntax
clarinet check

# Run test suite
clarinet test

# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Security Considerations

- All STX transfers use built-in `stx-transfer?` with error handling
- Input validation prevents malformed data injection
- Authorization checks prevent unauthorized modifications
- Exclusive licenses are strictly enforced
- No reentrancy vulnerabilities (Clarity's design prevents this)

## Future Enhancements

- Royalty splits for collaborative work
- Batch license purchases
- License transferability
- Watermark verification
- Integration with NFT standards (SIP-009)
- Geographic restrictions
- Usage analytics and reporting

