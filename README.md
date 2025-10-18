# Offset Insurance

A Clarity smart contract providing decentralized insurance coverage for carbon credit delivery and project performance risks on the Stacks blockchain.

## Overview

Offset Insurance enables carbon credit projects to protect themselves against delivery failures and performance risks. The contract allows project operators to purchase insurance policies that cover potential losses from carbon credit shortfalls, with a transparent claims process managed on-chain.

## Features

- **Policy Creation**: Project operators can create insurance policies with customizable coverage amounts and durations
- **Premium Calculation**: Automated premium calculation based on coverage amount and policy duration (5% of coverage + 0.001% per block)
- **Claims Management**: Insured parties can file claims against active policies
- **Claims Approval Process**: Contract owner reviews and approves/rejects claims with specified amounts
- **Policy Lifecycle Management**: Track policies through active, expired, claimed, and cancelled states
- **Transparent Accounting**: On-chain tracking of total premiums collected and claims paid
- **STX-based Payments**: All premiums and payouts handled in STX tokens

## Technical Specifications

**Blockchain**: Stacks
**Language**: Clarity 3
**Token**: STX (native Stacks token)
**Contract Version**: 1.0.0

### Policy States

- **Active (1)**: Policy is valid and can accept claims
- **Expired (2)**: Policy duration has ended
- **Claimed (3)**: A claim has been approved for this policy
- **Cancelled (4)**: Policy was cancelled by the insured

### Claim States

- **Pending (1)**: Claim filed and awaiting review
- **Approved (2)**: Claim approved and payment issued
- **Rejected (3)**: Claim denied by contract owner

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- Node.js (v14 or higher)
- Git

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd offset-insurance
```

2. Navigate to the contract directory:
```bash
cd offset-insurance_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify installation:
```bash
clarinet --version
```

## Usage Examples

### Creating an Insurance Policy

```clarity
;; Create a policy for a carbon credit project
;; Parameters: project-name, coverage-amount (microSTX), duration-blocks, carbon-credits-expected
(contract-call? .offset-insurance create-policy
    "Amazon Reforestation Project"
    u10000000000  ;; 10,000 STX coverage
    u52560        ;; ~1 year (assuming 10 min blocks)
    u100000       ;; Expecting 100,000 carbon credits
)
;; Returns: (ok policy-id)
```

### Filing a Claim

```clarity
;; File a claim against an existing policy
;; Parameters: policy-id, claim-amount (microSTX), reason
(contract-call? .offset-insurance file-claim
    u1
    u5000000000  ;; Claiming 5,000 STX
    "Project delivered only 50% of expected carbon credits due to drought conditions"
)
;; Returns: (ok claim-id)
```

### Approving a Claim (Owner Only)

```clarity
;; Approve a claim and specify payout amount
(contract-call? .offset-insurance approve-claim
    u1            ;; claim-id
    u4500000000   ;; Approved amount (microSTX)
)
;; Returns: (ok true)
```

### Checking Policy Details

```clarity
;; Get policy information
(contract-call? .offset-insurance get-policy u1)
;; Returns: (some {policy-details})
```

## Contract Functions Documentation

### Public Functions

#### create-policy
```clarity
(create-policy (project-name (string-ascii 100)) (coverage-amount uint) (duration-blocks uint) (carbon-credits-expected uint))
```
Creates a new insurance policy. Automatically calculates and collects premium from the caller.

**Parameters:**
- `project-name`: Name of the carbon credit project
- `coverage-amount`: Maximum coverage in microSTX
- `duration-blocks`: Policy duration in blocks
- `carbon-credits-expected`: Expected number of carbon credits to be delivered

**Returns:** `(ok policy-id)` or error

**Errors:**
- `err-invalid-amount (u108)`: Invalid parameter values

---

#### file-claim
```clarity
(file-claim (policy-id uint) (claim-amount uint) (reason (string-ascii 200)))
```
Files a claim against an active policy. Only the insured party can file claims.

**Parameters:**
- `policy-id`: ID of the policy to claim against
- `claim-amount`: Amount claimed in microSTX
- `reason`: Description of the claim reason

**Returns:** `(ok claim-id)` or error

**Errors:**
- `err-not-found (u101)`: Policy not found
- `err-unauthorized (u107)`: Caller is not the insured party
- `err-policy-not-active (u105)`: Policy is not in active state
- `err-claim-too-high (u106)`: Claim exceeds coverage amount
- `err-claim-already-filed (u109)`: Policy already has a pending claim
- `err-invalid-amount (u108)`: Invalid claim amount

---

#### approve-claim
```clarity
(approve-claim (claim-id uint) (approved-amount uint))
```
Approves a claim and transfers the approved amount to the claimant. Owner only.

**Parameters:**
- `claim-id`: ID of the claim to approve
- `approved-amount`: Amount to pay out in microSTX

**Returns:** `(ok true)` or error

**Errors:**
- `err-owner-only (u100)`: Caller is not the contract owner
- `err-not-found (u101)`: Claim or policy not found
- `err-claim-not-pending (u110)`: Claim is not in pending state
- `err-claim-too-high (u106)`: Approved amount exceeds claim or coverage amount

---

#### reject-claim
```clarity
(reject-claim (claim-id uint))
```
Rejects a pending claim. Owner only.

**Parameters:**
- `claim-id`: ID of the claim to reject

**Returns:** `(ok true)` or error

**Errors:**
- `err-owner-only (u100)`: Caller is not the contract owner
- `err-not-found (u101)`: Claim not found
- `err-claim-not-pending (u110)`: Claim is not in pending state

---

#### cancel-policy
```clarity
(cancel-policy (policy-id uint))
```
Cancels an active policy before expiration. Only the insured party can cancel their own policy.

**Parameters:**
- `policy-id`: ID of the policy to cancel

**Returns:** `(ok true)` or error

**Errors:**
- `err-not-found (u101)`: Policy not found
- `err-unauthorized (u107)`: Caller is not the insured party
- `err-policy-not-active (u105)`: Policy is not in active state
- `err-policy-expired (u104)`: Policy has already expired

---

#### mark-policy-expired
```clarity
(mark-policy-expired (policy-id uint))
```
Marks a policy as expired once the end block is reached. Can be called by anyone.

**Parameters:**
- `policy-id`: ID of the policy to mark as expired

**Returns:** `(ok true)` or error

**Errors:**
- `err-not-found (u101)`: Policy not found
- `err-policy-not-active (u105)`: Policy is not active or already past end block

---

### Read-Only Functions

#### calculate-premium
```clarity
(calculate-premium (coverage-amount uint) (duration-blocks uint))
```
Calculates the premium for a given coverage amount and duration.

**Formula:** `(coverage-amount * 5%) + (coverage-amount * duration-blocks * 0.001%)`

**Returns:** Premium amount in microSTX

---

#### get-policy
```clarity
(get-policy (policy-id uint))
```
Retrieves policy details.

**Returns:** `(some policy-data)` or `none`

---

#### get-claim
```clarity
(get-claim (claim-id uint))
```
Retrieves claim details.

**Returns:** `(some claim-data)` or `none`

---

#### get-policy-claim
```clarity
(get-policy-claim (policy-id uint))
```
Retrieves the claim associated with a specific policy.

**Returns:** `(some claim-data)` or `none`

---

#### get-total-policies
```clarity
(get-total-policies)
```
Returns the total number of policies created.

**Returns:** `(ok total-count)`

---

#### get-total-claims
```clarity
(get-total-claims)
```
Returns the total number of claims filed.

**Returns:** `(ok total-count)`

---

#### get-total-premium-collected
```clarity
(get-total-premium-collected)
```
Returns the total premiums collected by the contract.

**Returns:** `(ok total-amount)`

---

#### get-total-claims-paid
```clarity
(get-total-claims-paid)
```
Returns the total amount paid out in claims.

**Returns:** `(ok total-amount)`

---

#### is-policy-active
```clarity
(is-policy-active (policy-id uint))
```
Checks if a policy is currently active and not expired.

**Returns:** `(ok true/false)` or error

---

#### get-contract-balance
```clarity
(get-contract-balance)
```
Returns the current STX balance held by the contract.

**Returns:** `(ok balance)`

---

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`:
```toml
[network]
name = "testnet"
```

2. Check the contract for errors:
```bash
clarinet check
```

3. Test the contract locally:
```bash
clarinet console
```

4. Deploy to testnet:
```bash
clarinet deploy --testnet
```

### Mainnet Deployment

1. Thoroughly test on testnet first
2. Configure mainnet settings in `settings/Mainnet.toml`
3. Perform security audit
4. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

### Local Development

Run the Clarinet console for interactive testing:
```bash
clarinet console
```

Run automated tests:
```bash
clarinet test
```

## Security Notes

### Access Control
- Only the contract owner can approve or reject claims
- Only insured parties can file claims on their own policies
- Only insured parties can cancel their own policies

### Important Considerations

1. **Premium Custody**: Premiums are held in the contract until claims are paid. Ensure sufficient contract balance for claim payouts.

2. **Single Claim Per Policy**: Each policy can only have one claim filed against it. Design your coverage strategy accordingly.

3. **Irreversible Actions**: Claim approvals and rejections are final. Review carefully before processing.

4. **Block Height Dependency**: Policy duration is measured in blocks. Stacks block times can vary, plan accordingly.

5. **Owner Responsibility**: The contract owner has significant authority over claim approvals. Implement proper operational security for the owner account.

6. **No Partial Claims**: Only one claim can be filed per policy. If approved for less than requested, no additional claims can be filed.

7. **Premium Calculation**: The premium formula is fixed in the contract. Changing it requires deploying a new contract version.

### Recommended Practices

- Conduct thorough testing on testnet before mainnet deployment
- Implement a multi-signature wallet for the contract owner account
- Establish clear claim review procedures and documentation
- Monitor contract balance to ensure sufficient funds for potential claims
- Regular audits of policy and claim data
- Consider implementing a time-lock mechanism for large claim approvals

### Audit Status

This contract has not been formally audited. Users should conduct their own security review before using in production.

## Error Codes Reference

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action requires contract owner privileges |
| u101 | err-not-found | Policy or claim not found |
| u102 | err-already-exists | Resource already exists |
| u103 | err-insufficient-premium | Premium payment insufficient |
| u104 | err-policy-expired | Policy has expired |
| u105 | err-policy-not-active | Policy is not in active state |
| u106 | err-claim-too-high | Claim amount exceeds coverage |
| u107 | err-unauthorized | Caller not authorized for this action |
| u108 | err-invalid-amount | Invalid amount provided |
| u109 | err-claim-already-filed | Policy already has a claim |
| u110 | err-claim-not-pending | Claim is not in pending state |

## Project Structure

```
offset-insurance/
├── offset-insurance_contract/
│   ├── contracts/
│   │   └── offset-insurance.clar    # Main contract
│   ├── settings/
│   │   ├── Devnet.toml              # Devnet configuration
│   │   ├── Testnet.toml             # Testnet configuration
│   │   └── Mainnet.toml             # Mainnet configuration
│   ├── Clarinet.toml                # Project configuration
│   └── package.json                 # Node dependencies
└── README.md                        # This file
```

## Contributing

Contributions are welcome. Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with a clear description

## License

[Specify your license here]

## Support

For issues, questions, or contributions, please [open an issue](link-to-issues) or contact the maintainers.

## Acknowledgments

Built on the Stacks blockchain using Clarity smart contract language.
