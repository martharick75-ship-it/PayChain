
A comprehensive blockchain-based payroll management system built on Stacks blockchain using Clarity smart contracts. PayChain automates salary disbursement, employee management, and payroll operations with complete transparency and security.

## Overview

PayChain revolutionizes traditional payroll systems by leveraging blockchain technology to create a trustless, automated, and transparent salary disbursement platform. The system eliminates intermediaries, reduces processing costs, and ensures timely payments to employees.

## System Architecture

The PayChain system consists of two main smart contracts:

### 1. Employee Registry Contract (`employee-registry.clar`)
- **Employee Management**: Register, update, and manage employee profiles
- **Salary Configuration**: Set and modify employee salary amounts
- **Status Tracking**: Monitor employee status (active, inactive, suspended)
- **Access Control**: Admin-only functions for employee management

### 2. Payroll Manager Contract (`payroll-manager.clar`)
- **Automated Disbursement**: Schedule and execute salary payments
- **Fund Management**: Handle company funds and payment pools
- **Payment History**: Track all salary transactions and payment records
- **Emergency Controls**: Pause/resume payroll operations when needed

## Key Features

### 🔐 **Security & Access Control**
- Multi-level permission system with admin and employee roles
- Secure fund management with withdrawal controls
- Emergency pause mechanisms for critical situations

### 💰 **Automated Payments**
- Scheduled salary disbursements based on predefined intervals
- Batch payment processing for multiple employees
- Automatic fund allocation and distribution

### 📊 **Transparency & Tracking**
- Complete payment history on-chain
- Real-time employee status monitoring
- Audit trails for all financial transactions

### ⚡ **Efficiency**
- Reduced administrative overhead
- Instant payment processing
- Lower transaction costs compared to traditional systems

## Smart Contract Functions

### Employee Registry Functions
- `register-employee`: Add new employee to the system
- `update-salary`: Modify employee salary amount
- `set-employee-status`: Change employee active/inactive status
- `get-employee-info`: Retrieve employee details
- `get-total-employees`: Get count of registered employees

### Payroll Manager Functions
- `deposit-funds`: Add funds to the payroll pool
- `process-payroll`: Execute salary payments for all active employees
- `pay-employee`: Process individual salary payment
- `emergency-pause`: Pause all payroll operations
- `get-payment-history`: Retrieve payment records
- `get-fund-balance`: Check available payroll funds

## Installation & Setup

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm/yarn
- Stacks wallet for testing

### Setup Steps

1. **Clone/Navigate to Project Directory**
   ```bash
   cd PayChain
   ```

2. **Install Dependencies**
   ```bash
   npm install
   ```

3. **Check Contract Syntax**
   ```bash
   clarinet check
   ```

4. **Run Tests**
   ```bash
   clarinet test
   ```

5. **Deploy to Local Network**
   ```bash
   clarinet console
   ```

## Usage Examples

### Registering an Employee
```clarity
(contract-call? .employee-registry register-employee 
    'SP1HTBVD3S4F1JW89ZA7G9P8MSX6P8T6E3H9F4HJ8 
    u100000000)  ;; 100 STX salary
```

### Processing Payroll
```clarity
(contract-call? .payroll-manager process-payroll)
```

### Depositing Funds
```clarity
(contract-call? .payroll-manager deposit-funds u10000000000) ;; 10,000 STX
```

## Technical Specifications

### Data Types Used
- **uint**: For salary amounts and fund values
- **principal**: For employee wallet addresses
- **bool**: For status flags and operational states
- **optional**: For nullable data fields
- **response**: For function return values with error handling

### Error Handling
- Comprehensive error codes for different failure scenarios
- Input validation for all public functions
- Safe arithmetic operations to prevent overflow/underflow

### Gas Optimization
- Efficient data structures for minimal storage costs
- Batch operations to reduce transaction fees
- Optimized read operations for frequent queries

## Security Considerations

### Access Control
- Admin-only functions protected by contract deployer checks
- Employee data protected from unauthorized access
- Fund withdrawal restrictions to prevent misuse

### Fund Safety
- Separate fund pools for different operational needs
- Multi-signature requirements for large withdrawals
- Emergency pause functionality for critical situations

### Data Integrity
- Input validation for all user-provided data
- Consistent state management across contracts
- Atomic operations to prevent partial updates

## Development & Testing

### Contract Testing
- Unit tests for all major functions
- Integration tests for cross-contract interactions
- Edge case testing for error conditions

### Local Development
```bash
# Start local blockchain
clarinet integrate

# Deploy contracts
clarinet deploy --network=devnet

# Run specific tests
clarinet test tests/payroll-manager_test.ts
```

## Deployment

### Testnet Deployment
```bash
clarinet deploy --network=testnet
```

### Mainnet Deployment
```bash
clarinet deploy --network=mainnet
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For questions or support:
- Create an issue in the GitHub repository
- Join our Discord community
- Email: support@paychain.dev

## Roadmap

### Phase 1 (Current)
- ✅ Basic employee registration
- ✅ Automated salary disbursement
- ✅ Fund management system

### Phase 2 (Upcoming)
- 🔄 Multi-token salary payments
- 🔄 Advanced reporting dashboard
- 🔄 Integration with HR systems

### Phase 3 (Future)
- 🔮 Cross-chain compatibility
- 🔮 DeFi yield integration
- 🔮 Mobile application

---

Built with ❤️ using Stacks blockchain and Clarity smart contracts.