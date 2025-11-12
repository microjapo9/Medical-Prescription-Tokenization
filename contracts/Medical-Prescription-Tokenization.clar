(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-prescription-not-found (err u102))
(define-constant err-already-filled (err u103))
(define-constant err-expired (err u104))
(define-constant err-invalid-patient (err u105))
(define-constant err-doctor-not-registered (err u106))
(define-constant err-pharmacy-not-registered (err u107))

(define-constant err-no-refills-remaining (err u108))
(define-constant err-refill-not-found (err u109))
(define-constant err-original-not-filled (err u110))


(define-constant err-transfer-not-authorized (err u111))
(define-constant err-already-transferred (err u112))
(define-constant err-cannot-transfer-to-self (err u113))
(define-constant err-transfer-not-found (err u114))

(define-constant err-not-medical-professional (err u115))
(define-constant err-interaction-not-found (err u116))
(define-constant err-adverse-event-not-found (err u117))

(define-data-var next-interaction-id uint u0)
(define-data-var next-adverse-event-id uint u0)

(define-data-var next-refill-id uint u0)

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


(define-map prescription-refills
  uint
  {
    max-refills: uint,
    refills-used: uint,
    refill-history: (list 10 uint)
  }
)

(define-map refill-records
  uint
  {
    prescription-id: uint,
    pharmacy: principal,
    patient: principal,
    refill-block: uint,
    quantity-dispensed: uint
  }
)

(define-public (issue-prescription-with-refills
  (patient principal)
  (medication (string-ascii 50))
  (dosage (string-ascii 30))
  (quantity uint)
  (validity-blocks uint)
  (max-refills uint))
  (let
    (
      (prescription-id (unwrap! (issue-prescription patient medication dosage quantity validity-blocks) (err u999)))
    )
    (map-set prescription-refills prescription-id
      {
        max-refills: max-refills,
        refills-used: u0,
        refill-history: (list)
      }
    )
    (ok prescription-id)
  )
)

(define-public (process-refill (prescription-id uint) (patient principal) (quantity uint))
  (let
    (
      (prescription (unwrap! (map-get? prescriptions prescription-id) err-prescription-not-found))
      (refill-info (unwrap! (map-get? prescription-refills prescription-id) err-refill-not-found))
      (refill-id (var-get next-refill-id))
      (current-block stacks-block-height)
    )
    (asserts! (default-to false (map-get? pharmacies tx-sender)) err-pharmacy-not-registered)
    (asserts! (is-eq (get patient prescription) patient) err-invalid-patient)
    (asserts! (get filled prescription) err-original-not-filled)
    (asserts! (< (get refills-used refill-info) (get max-refills refill-info)) err-no-refills-remaining)
    (asserts! (< current-block (get expiry-block prescription)) err-expired)
    
    (map-set refill-records refill-id
      {
        prescription-id: prescription-id,
        pharmacy: tx-sender,
        patient: patient,
        refill-block: current-block,
        quantity-dispensed: quantity
      }
    )
    
    (map-set prescription-refills prescription-id
      (merge refill-info 
        { 
          refills-used: (+ (get refills-used refill-info) u1),
          refill-history: (unwrap-panic (as-max-len? (append (get refill-history refill-info) refill-id) u10))
        }
      )
    )
    
    (var-set next-refill-id (+ refill-id u1))
    (ok refill-id)
  )
)

(define-read-only (get-refill-info (prescription-id uint))
  (map-get? prescription-refills prescription-id)
)

(define-read-only (get-refill-record (refill-id uint))
  (map-get? refill-records refill-id)
)

(define-read-only (get-remaining-refills (prescription-id uint))
  (match (map-get? prescription-refills prescription-id)
    refill-info (- (get max-refills refill-info) (get refills-used refill-info))
    u0
  )
)

(define-map prescription-transfers
  uint
  {
    original-patient: principal,
    authorized-recipient: principal,
    transfer-block: uint,
    active: bool
  }
)

(define-public (transfer-prescription (prescription-id uint) (recipient principal))
  (let
    (
      (prescription (unwrap! (map-get? prescriptions prescription-id) err-prescription-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender (get patient prescription)) err-transfer-not-authorized)
    (asserts! (not (is-eq tx-sender recipient)) err-cannot-transfer-to-self)
    (asserts! (not (get filled prescription)) err-already-filled)
    (asserts! (< current-block (get expiry-block prescription)) err-expired)
    
    (map-set prescription-transfers prescription-id
      {
        original-patient: tx-sender,
        authorized-recipient: recipient,
        transfer-block: current-block,
        active: true
      }
    )
    (ok true)
  )
)

(define-public (cancel-transfer (prescription-id uint))
  (let
    (
      (transfer (unwrap! (map-get? prescription-transfers prescription-id) err-transfer-not-found))
    )
    (asserts! (is-eq tx-sender (get original-patient transfer)) err-transfer-not-authorized)
    (asserts! (get active transfer) err-transfer-not-found)
    
    (map-set prescription-transfers prescription-id
      (merge transfer { active: false })
    )
    (ok true)
  )
)

(define-read-only (get-transfer-info (prescription-id uint))
  (map-get? prescription-transfers prescription-id)
)

(define-read-only (is-authorized-recipient (prescription-id uint) (address principal))
  (match (map-get? prescription-transfers prescription-id)
    transfer
      (and
        (is-eq (get authorized-recipient transfer) address)
        (get active transfer)
      )
    false
  )
)

(define-read-only (can-fill-prescription (prescription-id uint) (patient principal))
  (match (map-get? prescriptions prescription-id)
    prescription
      (or
        (is-eq (get patient prescription) patient)
        (is-authorized-recipient prescription-id patient)
      )
    false
  )
)


(define-map medication-interactions
  uint
  {
    medication-a: (string-ascii 50),
    medication-b: (string-ascii 50),
    severity: (string-ascii 20),
    description: (string-ascii 200),
    reported-by: principal,
    report-block: uint
  }
)

(define-map adverse-events
  uint
  {
    prescription-id: uint,
    patient: principal,
    adverse-reaction: (string-ascii 200),
    severity: (string-ascii 20),
    reported-by: principal,
    reporter-role: (string-ascii 10),
    report-block: uint
  }
)

(define-public (report-interaction
  (medication-a (string-ascii 50))
  (medication-b (string-ascii 50))
  (severity (string-ascii 20))
  (description (string-ascii 200)))
  (let
    (
      (interaction-id (var-get next-interaction-id))
      (current-block stacks-block-height)
    )
    (asserts! (default-to false (map-get? doctors tx-sender)) err-not-medical-professional)
    (map-set medication-interactions interaction-id
      {
        medication-a: medication-a,
        medication-b: medication-b,
        severity: severity,
        description: description,
        reported-by: tx-sender,
        report-block: current-block
      }
    )
    (var-set next-interaction-id (+ interaction-id u1))
    (ok interaction-id)
  )
)

(define-public (report-adverse-event
  (prescription-id uint)
  (patient principal)
  (adverse-reaction (string-ascii 200))
  (severity (string-ascii 20)))
  (let
    (
      (event-id (var-get next-adverse-event-id))
      (current-block stacks-block-height)
      (is-doctor (default-to false (map-get? doctors tx-sender)))
      (is-pharmacy (default-to false (map-get? pharmacies tx-sender)))
    )
    (asserts! (or is-doctor is-pharmacy) err-not-medical-professional)
    (map-set adverse-events event-id
      {
        prescription-id: prescription-id,
        patient: patient,
        adverse-reaction: adverse-reaction,
        severity: severity,
        reported-by: tx-sender,
        reporter-role: (if is-doctor "doctor" "pharmacy"),
        report-block: current-block
      }
    )
    (var-set next-adverse-event-id (+ event-id u1))
    (ok event-id)
  )
)

(define-read-only (get-interaction (interaction-id uint))
  (map-get? medication-interactions interaction-id)
)

(define-read-only (get-adverse-event (event-id uint))
  (map-get? adverse-events event-id)
)