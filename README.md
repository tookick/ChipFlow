# ChipFlow

A traceability protocol that tokenizes electronic component data, proving on-chain authenticity and origin against counterfeit threats.

## Overview

ChipFlow is a blockchain-based supply chain traceability solution built on the Stacks blockchain using Clarity smart contracts. It enables manufacturers, distributors, and verifiers to track electronic components throughout their lifecycle, providing immutable proof of authenticity and complete chain of custody records.

## Features

### Component Registration and Tracking
- Register electronic components with unique serial numbers, part numbers, and batch identifiers
- Store cryptographic hashes of detailed off-chain specifications for data integrity verification
- Track component status through the supply chain lifecycle (Manufactured, In-Transit, Delivered, Installed)

### Manufacturer Management
- Contract owner can register and manage authorized manufacturers
- Manufacturers can only register components when their accounts are active
- Track total components registered per manufacturer

### Chain of Custody
- Complete transfer history for each component
- Location tracking via cryptographic hashes
- Transfer notes for additional context
- Immutable audit trail of all ownership changes

### Authenticity Verification
- Authorized third-party verifiers can validate component authenticity
- Components can be flagged as counterfeit by manufacturers or contract owner
- Verification records stored permanently on-chain
- Data integrity verification against stored hashes

### Counterfeit Protection
- Flagged components cannot be transferred
- Status updates blocked for flagged components
- Permanent counterfeit status prevents further supply chain movement

## Technical Specifications

| Specification | Details |
|--------------|---------|
| Blockchain | Stacks |
| Smart Contract Language | Clarity |
| Version | 1.0.0 |
| Contract File | `ChipFlow_contract/contracts/ChipFlow.clar` |

### Component Status Codes

| Status Code | Description |
|-------------|-------------|
| 1 | Manufactured |
| 2 | In-Transit |
| 3 | Delivered |
| 4 | Installed |
| 5 | Flagged as Counterfeit |

### Error Codes

| Error Code | Constant | Description |
|------------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-COMPONENT-NOT-FOUND | Component ID does not exist |
| u102 | ERR-COMPONENT-ALREADY-EXISTS | Serial number already registered |
| u103 | ERR-INVALID-STATUS | Invalid status code provided |
| u104 | ERR-MANUFACTURER-NOT-REGISTERED | Caller is not a registered manufacturer |
| u105 | ERR-INVALID-TRANSFER | Invalid transfer operation |
| u106 | ERR-COMPONENT-FLAGGED | Component is flagged as counterfeit |
| u107 | ERR-ALREADY-REGISTERED | Entity already registered |
| u108 | ERR-INVALID-INPUT | Invalid input parameter |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v16 or higher)
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-username/ChipFlow.git
cd ChipFlow
```

2. Install dependencies:
```bash
cd ChipFlow_contract
npm install
```

3. Verify Clarinet installation:
```bash
clarinet --version
```

4. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Using Clarinet Console

Start the Clarinet console for interactive testing:

```bash
cd ChipFlow_contract
clarinet console
```

### Register a Manufacturer (Contract Owner Only)

```clarity
(contract-call? .ChipFlow register-manufacturer 'ST1MANUFACTURER... "Acme Electronics")
```

### Register a Component (Registered Manufacturers Only)

```clarity
(contract-call? .ChipFlow register-component
    "SN-2024-001234"           ;; serial-number
    "IC-7400"                  ;; part-number
    "BATCH-2024-Q1"            ;; batch-id
    u1704067200                ;; manufacture-date (Unix timestamp)
    0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef  ;; data-hash
)
```

### Transfer Component Ownership

```clarity
(contract-call? .ChipFlow transfer-component
    u1                         ;; component-id
    'ST1NEWOWNER...            ;; new-owner
    0xabcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890  ;; location-hash
    "Shipped via carrier XYZ"  ;; notes
)
```

### Update Component Status

```clarity
(contract-call? .ChipFlow update-component-status
    u1    ;; component-id
    u3    ;; new-status (Delivered)
)
```

### Verify Component Authenticity (Authorized Verifiers Only)

```clarity
(contract-call? .ChipFlow verify-component
    u1                                      ;; component-id
    true                                    ;; is-authentic
    "Visual inspection passed. Markings verified against manufacturer records."
)
```

### Query Component Information

```clarity
;; Get component by ID
(contract-call? .ChipFlow get-component u1)

;; Get component by serial number
(contract-call? .ChipFlow get-component-by-serial "SN-2024-001234")

;; Check if component is authentic
(contract-call? .ChipFlow is-component-authentic u1)

;; Get chain of custody entry
(contract-call? .ChipFlow get-custody-entry u1 u0)

;; Verify data integrity
(contract-call? .ChipFlow verify-data-integrity u1 0x1234567890abcdef...)
```

## Contract Functions Documentation

### Administrative Functions (Contract Owner Only)

#### `register-manufacturer`
Registers a new manufacturer authorized to create components.
```clarity
(register-manufacturer (manufacturer principal) (name (string-ascii 64))) -> (response bool uint)
```

#### `deactivate-manufacturer`
Deactivates a manufacturer, preventing them from registering new components.
```clarity
(deactivate-manufacturer (manufacturer principal)) -> (response bool uint)
```

#### `authorize-verifier`
Authorizes a third-party entity to verify component authenticity.
```clarity
(authorize-verifier (verifier principal) (name (string-ascii 64))) -> (response bool uint)
```

#### `revoke-verifier`
Revokes a verifier's authorization.
```clarity
(revoke-verifier (verifier principal)) -> (response bool uint)
```

### Component Management Functions

#### `register-component`
Registers a new electronic component (manufacturers only).
```clarity
(register-component
    (serial-number (string-ascii 64))
    (part-number (string-ascii 32))
    (batch-id (string-ascii 32))
    (manufacture-date uint)
    (data-hash (buff 32))) -> (response uint uint)
```

#### `transfer-component`
Transfers component ownership to a new principal (current owner only).
```clarity
(transfer-component
    (component-id uint)
    (new-owner principal)
    (location-hash (buff 32))
    (notes (string-ascii 128))) -> (response bool uint)
```

#### `update-component-status`
Updates the status of a component (current owner only).
```clarity
(update-component-status (component-id uint) (new-status uint)) -> (response bool uint)
```

### Verification Functions

#### `verify-component`
Records an authenticity verification (authorized verifiers or contract owner).
```clarity
(verify-component
    (component-id uint)
    (is-authentic bool)
    (verification-notes (string-ascii 256))) -> (response bool uint)
```

#### `flag-counterfeit`
Flags a component as potentially counterfeit (manufacturer or contract owner).
```clarity
(flag-counterfeit (component-id uint) (reason (string-ascii 256))) -> (response bool uint)
```

### Read-Only Functions

| Function | Description | Returns |
|----------|-------------|---------|
| `get-component` | Get component details by ID | `(optional {...})` |
| `get-component-by-serial` | Get component by serial number | `(optional {...})` |
| `get-id-from-serial` | Get component ID from serial number | `(optional uint)` |
| `get-manufacturer` | Get manufacturer details | `(optional {...})` |
| `get-verifier` | Get verifier details | `(optional {...})` |
| `get-custody-entry` | Get specific custody chain entry | `(optional {...})` |
| `get-transfer-count` | Get number of transfers for a component | `uint` |
| `get-verification` | Get verification record | `(optional {...})` |
| `is-component-authentic` | Check if component is not flagged | `bool` |
| `get-component-status` | Get component's current status | `(optional uint)` |
| `get-total-components` | Get total registered components | `uint` |
| `get-total-manufacturers` | Get total registered manufacturers | `uint` |
| `check-manufacturer-status` | Check if address is active manufacturer | `bool` |
| `check-verifier-status` | Check if address is authorized verifier | `bool` |
| `get-contract-owner` | Get contract owner principal | `principal` |
| `verify-data-integrity` | Verify component data hash | `bool` |

## Deployment Guide

### Local Development

1. Start a local Stacks node with Clarinet:
```bash
cd ChipFlow_contract
clarinet integrate
```

2. Deploy contracts to the local network using the Clarinet console.

### Testnet Deployment

1. Configure your deployment wallet in `settings/Testnet.toml`

2. Generate deployment transactions:
```bash
clarinet deployments generate --testnet
```

3. Apply the deployment:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure your deployment wallet in `settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Generate and review deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Apply the deployment (requires confirmation):
```bash
clarinet deployments apply --mainnet
```

## Testing

Run the test suite using Vitest:

```bash
cd ChipFlow_contract
npm test
```

Tests are located in the `tests/` directory.

## Security Notes

### Access Control
- Only the contract owner (deployer) can register manufacturers and verifiers
- Only active manufacturers can register new components
- Only the current owner of a component can transfer or update its status
- Only authorized verifiers or the contract owner can verify components
- Manufacturers can flag their own components; contract owner can flag any component

### Immutability Considerations
- Once a component is flagged as counterfeit (status 5), it cannot be transferred or have its status updated
- All chain of custody entries are permanent and cannot be modified
- Verification records are permanent

### Data Integrity
- Off-chain component specifications should be hashed using SHA-256 or similar
- The `verify-data-integrity` function allows verification against stored hashes
- Location data is stored as hashes to maintain privacy while ensuring integrity

### Best Practices
- Always verify manufacturer registration before accepting components
- Implement off-chain data storage with hash verification for detailed specifications
- Regularly audit chain of custody records
- Use the verification system for third-party authenticity confirmation
- Store sensitive location data off-chain, only storing hashes on-chain

### Known Limitations
- Component data cannot be updated after registration (by design for immutability)
- Deactivated manufacturers and verifiers cannot be reactivated through the current implementation
- Serial numbers must be unique across all manufacturers

## Project Structure

```
ChipFlow/
├── README.md
├── .gitignore
└── ChipFlow_contract/
    ├── Clarinet.toml          # Clarinet configuration
    ├── package.json           # Node.js dependencies
    ├── tsconfig.json          # TypeScript configuration
    ├── vitest.config.js       # Test configuration
    ├── contracts/
    │   └── ChipFlow.clar      # Main smart contract
    ├── settings/              # Network configurations
    └── tests/                 # Test files
```

## License

This project is open source. See the LICENSE file for details.

## Contributing

Contributions are welcome. Please submit issues and pull requests to the repository.

## Support

For questions and support, please open an issue in the GitHub repository.
