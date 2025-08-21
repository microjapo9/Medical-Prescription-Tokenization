(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-prescription-not-found (err u102))
(define-constant err-already-filled (err u103))
(define-constant err-expired (err u104))
(define-constant err-invalid-patient (err u105))
(define-constant err-doctor-not-registered (err u106))
(define-constant err-pharmacy-not-registered (err u107))

(define-data-var next-prescription-id uint u0)

(define-map doctors principal bool)
(define-map pharmacies principal bool)

(define-map prescriptions
  uint
  {
    doctor: principal,
    patient: principal,
    medication: (string-ascii 50),
    dosage: (string-ascii 30),
    quantity: uint,
    issue-block: uint,
    expiry-block: uint,
    filled: bool,
    pharmacy: (optional principal)
  }
)

(define-map patient-prescriptions principal (list 50 uint))

(define-public (register-doctor (doctor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set doctors doctor true))
  )
)

(define-public (register-pharmacy (pharmacy principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set pharmacies pharmacy true))
  )
)

(define-public (issue-prescription 
  (patient principal)
  (medication (string-ascii 50))
  (dosage (string-ascii 30))
  (quantity uint)
  (validity-blocks uint))
  (let
    (
      (prescription-id (var-get next-prescription-id))
      (current-block stacks-block-height)
      (expiry-block (+ current-block validity-blocks))
      (patient-prescriptions-list (default-to (list) (map-get? patient-prescriptions patient)))
    )
    (asserts! (default-to false (map-get? doctors tx-sender)) err-doctor-not-registered)
    (map-set prescriptions prescription-id
      {
        doctor: tx-sender,
        patient: patient,
        medication: medication,
        dosage: dosage,
        quantity: quantity,
        issue-block: current-block,
        expiry-block: expiry-block,
        filled: false,
        pharmacy: none
      }
    )
    (map-set patient-prescriptions patient 
      (unwrap-panic (as-max-len? (append patient-prescriptions-list prescription-id) u50))
    )
    (var-set next-prescription-id (+ prescription-id u1))
    (ok prescription-id)
  )
)

(define-public (fill-prescription (prescription-id uint) (patient principal))
  (let
    (
      (prescription (unwrap! (map-get? prescriptions prescription-id) err-prescription-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (default-to false (map-get? pharmacies tx-sender)) err-pharmacy-not-registered)
    (asserts! (is-eq (get patient prescription) patient) err-invalid-patient)
    (asserts! (not (get filled prescription)) err-already-filled)
    (asserts! (< current-block (get expiry-block prescription)) err-expired)
    
    (map-set prescriptions prescription-id
      (merge prescription { filled: true, pharmacy: (some tx-sender) })
    )
    (ok true)
  )
)

(define-public (revoke-prescription (prescription-id uint))
  (let
    (
      (prescription (unwrap! (map-get? prescriptions prescription-id) err-prescription-not-found))
    )
    (asserts! (is-eq tx-sender (get doctor prescription)) err-not-authorized)
    (asserts! (not (get filled prescription)) err-already-filled)
    
    (map-set prescriptions prescription-id
      (merge prescription { expiry-block: stacks-block-height })
    )
    (ok true)
  )
)

(define-read-only (get-prescription (prescription-id uint))
  (map-get? prescriptions prescription-id)
)

(define-read-only (get-patient-prescriptions (patient principal))
  (map-get? patient-prescriptions patient)
)

(define-read-only (is-doctor (address principal))
  (default-to false (map-get? doctors address))
)

(define-read-only (is-pharmacy (address principal))
  (default-to false (map-get? pharmacies address))
)

(define-read-only (is-prescription-valid (prescription-id uint))
  (match (map-get? prescriptions prescription-id)
    prescription 
      (and 
        (not (get filled prescription))
        (< stacks-block-height (get expiry-block prescription))
      )
    false
  )
)

(define-read-only (get-prescription-status (prescription-id uint))
  (match (map-get? prescriptions prescription-id)
    prescription
      (if (get filled prescription)
        "filled"
        (if (>= stacks-block-height (get expiry-block prescription))
          "expired"
          "active"
        )
      )
    "not-found"
  )
)

(define-read-only (verify-prescription 
  (prescription-id uint) 
  (patient principal) 
  (expected-medication (string-ascii 50)))
  (match (map-get? prescriptions prescription-id)
    prescription
      (and
        (is-eq (get patient prescription) patient)
        (is-eq (get medication prescription) expected-medication)
        (not (get filled prescription))
        (< stacks-block-height (get expiry-block prescription))
      )
    false
  )
)

(define-read-only (get-next-prescription-id)
  (var-get next-prescription-id)
)
