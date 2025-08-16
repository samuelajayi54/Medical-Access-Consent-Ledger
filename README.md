# 🏥 Medical Access Consent Ledger

A blockchain-based smart contract for managing patient consent and healthcare provider access to off-chain medical records. Built on the Stacks blockchain using Clarity.

## 🎯 Overview

The Medical Access Consent Ledger enables patients to maintain complete control over their medical data by managing access permissions through an immutable, transparent smart contract system. Healthcare providers can securely access authorized medical records while maintaining a comprehensive audit trail.

## ✨ Features

- 👤 **Patient Registration**: Secure patient onboarding with emergency contact designation
- 🏥 **Healthcare Provider Registration**: Provider verification system with license tracking  
- 🔐 **Permission Management**: Time-limited access grants with granular control
- 📋 **Access Logging**: Immutable audit trail of all medical record access
- 🚨 **Emergency Access**: Special provisions for emergency medical situations
- ⏰ **Time-Based Expiration**: Automatic permission expiration for enhanced security
- 🔄 **Permission Revocation**: Instant access revocation capabilities

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Node.js](https://nodejs.org/) (for testing)

### Installation

1. Clone the repository
```bash
git clone <repository-url>
cd medical-access-consent-ledger
```

2. Install dependencies
```bash
npm install
```

3. Run tests
```bash
clarinet test
```

## 📖 Usage

### For Patients 👩‍⚕️

#### Register as a Patient
```clarity
(contract-call? .Medical-Access-Consent-Ledger register-patient "John Doe" 'SP2EMERGENCY-CONTACT-ADDRESS)
```

#### Grant Access Permission to a Healthcare Provider
```clarity
(contract-call? .Medical-Access-Consent-Ledger grant-access-permission 
  'SP2HEALTHCARE-PROVIDER-ADDRESS 
  u1440   ;; Duration in blocks (approximately 10 days)
  "consultation"
  "medical-record-hash-abc123"
)
```

#### Revoke Access Permission
```clarity
(contract-call? .Medical-Access-Consent-Ledger revoke-access-permission 'SP2HEALTHCARE-PROVIDER-ADDRESS)
```

#### Update Emergency Contact
```clarity
(contract-call? .Medical-Access-Consent-Ledger update-emergency-contact 'SP2NEW-EMERGENCY-CONTACT)
```

### For Healthcare Providers 🏥

#### Register as a Healthcare Provider
```clarity
(contract-call? .Medical-Access-Consent-Ledger register-healthcare-provider "Dr. Smith Medical Practice" "LICENSE123456")
```

#### Access Medical Records
```clarity
(contract-call? .Medical-Access-Consent-Ledger access-medical-record 
  'SP2PATIENT-ADDRESS 
  "medical-record-hash-abc123"
)
```

### For Emergency Contacts 🚨

#### Emergency Access (during declared emergencies)
```clarity
(contract-call? .Medical-Access-Consent-Ledger emergency-access-by-contact 
  'SP2PATIENT-ADDRESS 
  "medical-record-hash-emergency"
)
```

### For Contract Administrator 👑

#### Verify Healthcare Provider
```clarity
(contract-call? .Medical-Access-Consent-Ledger verify-healthcare-provider 'SP2HEALTHCARE-PROVIDER-ADDRESS)
```

#### Declare Emergency
```clarity
(contract-call? .Medical-Access-Consent-Ledger declare-emergency)
```

#### End Emergency
```clarity
(contract-call? .Medical-Access-Consent-Ledger end-emergency)
```

## 🔍 Read-Only Functions

### Check Patient Information
```clarity
(contract-call? .Medical-Access-Consent-Ledger get-patient 'SP2PATIENT-ADDRESS)
```

### Check Healthcare Provider Information
```clarity
(contract-call? .Medical-Access-Consent-Ledger get-healthcare-provider 'SP2PROVIDER-ADDRESS)
```

### Check Access Permission
```clarity
(contract-call? .Medical-Access-Consent-Ledger get-permission 'SP2PATIENT-ADDRESS 'SP2PROVIDER-ADDRESS)
```

### Verify Current Access
```clarity
(contract-call? .Medical-Access-Consent-Ledger check-access-permission 'SP2PATIENT-ADDRESS 'SP2PROVIDER-ADDRESS)  
```

### Check Emergency Status
```clarity
(contract-call? .Medical-Access-Consent-Ledger is-emergency-active)
```

### View Access Logs
```clarity
(contract-call? .Medical-Access-Consent-Ledger get-access-log u1)
```

## 🔐 Security Features

- **Time-Limited Access**: All permissions have automatic expiration
- **Immutable Audit Trail**: Every access is permanently logged
- **Emergency Provisions**: Special access during declared emergencies
- **Patient Control**: Only patients can grant/revoke their own permissions
- **Provider Verification**: Healthcare providers must be verified by contract owner

## ⚙️ Configuration

### Constants
- `MAX-PERMISSION-DURATION`: Maximum permission duration (525,600 blocks ≈ 1 year)
- `EMERGENCY-DURATION`: Emergency access duration (144 blocks ≈ 1 day)

### Error Codes
- `u100`: Not authorized
- `u101`: Patient not found
- `u102`: Provider not found  
- `u103`: Permission already exists
- `u104`: Permission not found
- `u105`: Permission expired
- `u106`: Invalid duration
- `u107`: Emergency not active
- `u108`: Already registered

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

Generate coverage report:
```bash
clarinet test --coverage
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- Built on the [Stacks](https://www.stacks.co/) blockchain
- Powered by [Clarity](https://clarity-lang.org/) smart contracts
- Developed with [Clarinet](https://github.com/hirosystems/clarinet)

---

Made with ❤️ for secure healthcare data management
