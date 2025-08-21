# 💊 Medical Prescription Tokenization

A secure blockchain-based system for issuing, verifying, and filling medical prescriptions using Clarity smart contracts on Stacks.

## 🏥 Overview

This smart contract enables doctors to issue digital prescription tokens that pharmacies can verify and fill, preventing fraud and ensuring prescription authenticity.

## ✨ Features

- 👨‍⚕️ **Doctor Registration**: Authorized medical professionals can issue prescriptions
- 🏪 **Pharmacy Verification**: Licensed pharmacies can fill prescriptions
- 🔒 **Secure Tokenization**: Each prescription is a unique, verifiable token
- ⏰ **Expiration Control**: Prescriptions have configurable validity periods
- 🚫 **Anti-Fraud**: Prevents double-filling and unauthorized access
- 📋 **Patient History**: Track all prescriptions per patient

## 🚀 Quick Start

### Deploy Contract
```bash
clarinet deploy
```

### Register Stakeholders
```clarity
;; Register a doctor (owner only)
(contract-call? .Medical-Prescription-Tokenization register-doctor 'SP1234...)

;; Register a pharmacy (owner only)  
(contract-call? .Medical-Prescription-Tokenization register-pharmacy 'SP5678...)
```

### Issue Prescription
```clarity
;; Doctor issues prescription (validity in blocks)
(contract-call? .Medical-Prescription-Tokenization issue-prescription
  'SP-PATIENT-ADDRESS
  "Amoxicillin"
  "500mg twice daily"
  u20
  u144) ;; ~1 day validity
```

### Fill Prescription
```clarity
;; Pharmacy fills prescription
(contract-call? .Medical-Prescription-Tokenization fill-prescription u1 'SP-PATIENT-ADDRESS)
```

## 📚 Contract Functions

### Public Functions

| Function | Description | Access |
|----------|-------------|--------|
| `register-doctor` | Register authorized doctor | Owner only |
| `register-pharmacy` | Register licensed pharmacy | Owner only |
| `issue-prescription` | Create new prescription token | Doctors |
| `fill-prescription` | Fill valid prescription | Pharmacies |
| `revoke-prescription` | Cancel unfilled prescription | Issuing doctor |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-prescription` | Get prescription details |
| `get-patient-prescriptions` | List patient's prescriptions |
| `is-prescription-valid` | Check if prescription is valid |
| `get-prescription-status` | Get current status |
| `verify-prescription` | Verify prescription authenticity |

## 🔍 Usage Examples

### Check Prescription Status
```clarity
(contract-call? .Medical-Prescription-Tokenization get-prescription-status u1)
;; Returns: "active", "filled", "expired", or "not-found"
```

### Verify Before Filling
```clarity
(contract-call? .Medical-Prescription-Tokenization verify-prescription 
  u1 
  'SP-PATIENT-ADDRESS 
  "Amoxicillin")
;; Returns: true if valid, false otherwise
```

### View Patient History
```clarity
(contract-call? .Medical-Prescription-Tokenization get-patient-prescriptions 'SP-PATIENT-ADDRESS)
;; Returns: list of prescription IDs
```

## 🛡️ Security Features

- ✅ Role-based access control
- ✅ Prescription expiration
- ✅ Patient identity verification  
- ✅ Double-spending prevention
- ✅ Doctor authorization checks

## 🧪 Testing

Run the test suite:
```bash
clarinet test
```

## 📝 Error Codes

| Code | Description |
|------|-------------|
| u100 | Owner only operation |
| u101 | Not authorized |
| u102 | Prescription not found |
| u103 | Already filled |
| u104 | Prescription expired |
| u105 | Invalid patient |
| u106 | Doctor not registered |
| u107 | Pharmacy not registered |

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## 📄 License

MIT License - see LICENSE file for details.
