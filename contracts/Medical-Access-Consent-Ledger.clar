(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PATIENT-NOT-FOUND (err u101))
(define-constant ERR-PROVIDER-NOT-FOUND (err u102))
(define-constant ERR-PERMISSION-EXISTS (err u103))
(define-constant ERR-PERMISSION-NOT-FOUND (err u104))
(define-constant ERR-PERMISSION-EXPIRED (err u105))
(define-constant ERR-INVALID-DURATION (err u106))
(define-constant ERR-EMERGENCY-NOT-ACTIVE (err u107))
(define-constant ERR-ALREADY-REGISTERED (err u108))

(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-PERMISSION-DURATION u525600)
(define-constant EMERGENCY-DURATION u144)

(define-constant ERR-CONSENT-NOT-FOUND (err u109))
(define-constant ERR-ALREADY-SIGNED (err u110))
(define-constant ERR-CONSENT-EXPIRED (err u111))
(define-constant ERR-INSUFFICIENT-SIGNATURES (err u112))
(define-constant ERR-INVALID-SIGNER (err u113))

(define-constant CONSENT-EXPIRY-BLOCKS u1440)

(define-data-var emergency-access-active bool false)
(define-data-var emergency-declared-at uint u0)

(define-constant ERR-INVALID-RATING (err u114))
(define-constant ERR-RATING-EXISTS (err u115))
(define-constant ERR-NO-ACCESS-HISTORY (err u116))

(define-constant ERR-DELEGATION-NOT-FOUND (err u117))
(define-constant ERR-DELEGATION-EXPIRED (err u118))
(define-constant ERR-DELEGATION-EXISTS (err u119))
(define-constant MAX-DELEGATION-DURATION u525600)

(define-constant ERR-PRESCRIPTION-NOT-FOUND (err u120))
(define-constant ERR-PRESCRIPTION-EXPIRED (err u121))
(define-constant ERR-PRESCRIPTION-REVOKED (err u122))
(define-constant ERR-ALREADY-DISPENSED (err u123))

(define-map patients 
  principal 
  {
    name: (string-ascii 50),
    registered-at: uint,
    emergency-contact: principal
  }
)

(define-map healthcare-providers 
  principal 
  {
    name: (string-ascii 50),
    license-id: (string-ascii 30),
    registered-at: uint,
    verified: bool
  }
)

(define-map access-permissions 
  {patient: principal, provider: principal}
  {
    granted-at: uint,
    expires-at: uint,
    access-type: (string-ascii 20),
    record-hash: (string-ascii 64),
    active: bool
  }
)

(define-map access-logs 
  uint
  {
    patient: principal,
    provider: principal,
    accessed-at: uint,
    access-type: (string-ascii 20),
    record-hash: (string-ascii 64)
  }
)

(define-data-var next-log-id uint u1)

(define-read-only (get-patient (patient principal))
  (map-get? patients patient)
)

(define-read-only (get-healthcare-provider (provider principal))
  (map-get? healthcare-providers provider)
)

(define-read-only (get-permission (patient principal) (provider principal))
  (map-get? access-permissions {patient: patient, provider: provider})
)

(define-read-only (get-access-log (log-id uint))
  (map-get? access-logs log-id)
)

(define-read-only (is-emergency-active)
  (let ((current-block stacks-block-height))
    (and 
      (var-get emergency-access-active)
      (< (var-get emergency-declared-at) (+ current-block EMERGENCY-DURATION))
    )
  )
)

(define-read-only (check-access-permission (patient principal) (provider principal))
  (let ((permission (map-get? access-permissions {patient: patient, provider: provider})))
    (match permission
      perm (and 
             (get active perm)
             (< stacks-block-height (get expires-at perm))
           )
      false
    )
  )
)

(define-public (register-patient (name (string-ascii 50)) (emergency-contact principal))
  (let ((patient tx-sender))
    (asserts! (is-none (map-get? patients patient)) ERR-ALREADY-REGISTERED)
    (map-set patients patient {
      name: name,
      registered-at: stacks-block-height,
      emergency-contact: emergency-contact
    })
    (ok true)
  )
)

(define-public (register-healthcare-provider (name (string-ascii 50)) (license-id (string-ascii 30)))
  (let ((provider tx-sender))
    (asserts! (is-none (map-get? healthcare-providers provider)) ERR-ALREADY-REGISTERED)
    (map-set healthcare-providers provider {
      name: name,
      license-id: license-id,
      registered-at: stacks-block-height,
      verified: false
    })
    (ok true)
  )
)

(define-public (verify-healthcare-provider (provider principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? healthcare-providers provider)) ERR-PROVIDER-NOT-FOUND)
    (map-set healthcare-providers provider 
      (merge 
        (unwrap-panic (map-get? healthcare-providers provider))
        {verified: true}
      )
    )
    (ok true)
  )
)

(define-public (grant-access-permission 
  (provider principal) 
  (duration uint) 
  (access-type (string-ascii 20))
  (record-hash (string-ascii 64))
)
  (let (
    (patient tx-sender)
    (current-block stacks-block-height)
    (expires-at (+ current-block duration))
  )
    (asserts! (is-some (map-get? patients patient)) ERR-PATIENT-NOT-FOUND)
    (asserts! (is-some (map-get? healthcare-providers provider)) ERR-PROVIDER-NOT-FOUND)
    (asserts! (<= duration MAX-PERMISSION-DURATION) ERR-INVALID-DURATION)
    (asserts! (> duration u0) ERR-INVALID-DURATION)
    
    (map-set access-permissions {patient: patient, provider: provider} {
      granted-at: current-block,
      expires-at: expires-at,
      access-type: access-type,
      record-hash: record-hash,
      active: true
    })
    (ok true)
  )
)

(define-public (revoke-access-permission (provider principal))
  (let ((patient tx-sender))
    (asserts! (is-some (map-get? patients patient)) ERR-PATIENT-NOT-FOUND)
    (asserts! (is-some (map-get? access-permissions {patient: patient, provider: provider})) ERR-PERMISSION-NOT-FOUND)
    
    (map-set access-permissions {patient: patient, provider: provider}
      (merge 
        (unwrap-panic (map-get? access-permissions {patient: patient, provider: provider}))
        {active: false}
      )
    )
    (ok true)
  )
)

(define-public (access-medical-record (patient principal) (record-hash (string-ascii 64)))
  (let (
    (provider tx-sender)
    (current-block stacks-block-height)
    (log-id (var-get next-log-id))
    (permission (map-get? access-permissions {patient: patient, provider: provider}))
  )
    (asserts! (is-some (map-get? healthcare-providers provider)) ERR-PROVIDER-NOT-FOUND)
    (asserts! (is-some (map-get? patients patient)) ERR-PATIENT-NOT-FOUND)
    
    (if (is-emergency-active)
      (begin
        (map-set access-logs log-id {
          patient: patient,
          provider: provider,
          accessed-at: current-block,
          access-type: "emergency",
          record-hash: record-hash
        })
        (var-set next-log-id (+ log-id u1))
        (ok true)
      )
      (begin
        (asserts! (is-some permission) ERR-PERMISSION-NOT-FOUND)
        (let ((perm (unwrap-panic permission)))
          (asserts! (get active perm) ERR-PERMISSION-NOT-FOUND)
          (asserts! (< current-block (get expires-at perm)) ERR-PERMISSION-EXPIRED)
          (asserts! (is-eq (get record-hash perm) record-hash) ERR-NOT-AUTHORIZED)
          
          (map-set access-logs log-id {
            patient: patient,
            provider: provider,
            accessed-at: current-block,
            access-type: (get access-type perm),
            record-hash: record-hash
          })
          (var-set next-log-id (+ log-id u1))
          (ok true)
        )
      )
    )
  )
)

(define-public (declare-emergency)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set emergency-access-active true)
    (var-set emergency-declared-at stacks-block-height)
    (ok true)
  )
)

(define-public (end-emergency)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set emergency-access-active false)
    (ok true)
  )
)

(define-public (emergency-access-by-contact (patient principal) (record-hash (string-ascii 64)))
  (let (
    (contact tx-sender)
    (current-block stacks-block-height)
    (patient-data (map-get? patients patient))
    (log-id (var-get next-log-id))
  )
    (asserts! (is-some patient-data) ERR-PATIENT-NOT-FOUND)
    (asserts! (is-emergency-active) ERR-EMERGENCY-NOT-ACTIVE)
    (asserts! (is-eq contact (get emergency-contact (unwrap-panic patient-data))) ERR-NOT-AUTHORIZED)
    
    (map-set access-logs log-id {
      patient: patient,
      provider: contact,
      accessed-at: current-block,
      access-type: "emergency-contact",
      record-hash: record-hash
    })
    (var-set next-log-id (+ log-id u1))
    (ok true)
  )
)

(define-public (update-emergency-contact (new-contact principal))
  (let ((patient tx-sender))
    (asserts! (is-some (map-get? patients patient)) ERR-PATIENT-NOT-FOUND)
    (map-set patients patient 
      (merge 
        (unwrap-panic (map-get? patients patient))
        {emergency-contact: new-contact}
      )
    )
    (ok true)
  )
)

(define-read-only (get-patient-permissions (patient principal))
  (ok patient)
)

(define-read-only (get-provider-access-count (provider principal))
  (ok provider)
)

(define-read-only (get-current-stacks-block-height)
  (ok stacks-block-height)
)


(define-map consent-proposals
  uint
  {
    patient: principal,
    procedure: (string-ascii 100),
    provider: principal,
    required-signatures: uint,
    created-at: uint,
    expires-at: uint,
    finalized: bool
  }
)

(define-map consent-signatures
  {proposal-id: uint, signer: principal}
  {
    signed-at: uint,
    signature-hash: (string-ascii 64)
  }
)

(define-data-var next-consent-id uint u1)

(define-public (create-consent-proposal 
  (procedure (string-ascii 100))
  (provider principal)
  (required-signatures uint)
)
  (let (
    (patient tx-sender)
    (proposal-id (var-get next-consent-id))
    (current-block stacks-block-height)
    (expires-at (+ current-block CONSENT-EXPIRY-BLOCKS))
  )
    (asserts! (is-some (map-get? patients patient)) ERR-PATIENT-NOT-FOUND)
    (asserts! (is-some (map-get? healthcare-providers provider)) ERR-PROVIDER-NOT-FOUND)
    (asserts! (> required-signatures u0) ERR-INVALID-DURATION)
    
    (map-set consent-proposals proposal-id {
      patient: patient,
      procedure: procedure,
      provider: provider,
      required-signatures: required-signatures,
      created-at: current-block,
      expires-at: expires-at,
      finalized: false
    })
    (var-set next-consent-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-public (sign-consent-proposal (proposal-id uint) (signature-hash (string-ascii 64)))
  (let (
    (signer tx-sender)
    (proposal (map-get? consent-proposals proposal-id))
    (current-block stacks-block-height)
  )
    (asserts! (is-some proposal) ERR-CONSENT-NOT-FOUND)
    (let ((prop (unwrap-panic proposal)))
      (asserts! (< current-block (get expires-at prop)) ERR-CONSENT-EXPIRED)
      (asserts! (not (get finalized prop)) ERR-CONSENT-EXPIRED)
      (asserts! (is-none (map-get? consent-signatures {proposal-id: proposal-id, signer: signer})) ERR-ALREADY-SIGNED)
      
      (map-set consent-signatures {proposal-id: proposal-id, signer: signer} {
        signed-at: current-block,
        signature-hash: signature-hash
      })
      (ok true)
    )
  )
)

(define-public (finalize-consent (proposal-id uint))
  (let (
    (proposal (map-get? consent-proposals proposal-id))
    (current-block stacks-block-height)
  )
    (asserts! (is-some proposal) ERR-CONSENT-NOT-FOUND)
    (let ((prop (unwrap-panic proposal)))
      (asserts! (< current-block (get expires-at prop)) ERR-CONSENT-EXPIRED)
      (asserts! (not (get finalized prop)) ERR-CONSENT-EXPIRED)
      (asserts! (is-eq tx-sender (get provider prop)) ERR-NOT-AUTHORIZED)
      
      (map-set consent-proposals proposal-id 
        (merge prop {finalized: true})
      )
      (ok true)
    )
  )
)

(define-read-only (get-consent-proposal (proposal-id uint))
  (map-get? consent-proposals proposal-id)
)

(define-read-only (get-consent-signature (proposal-id uint) (signer principal))
  (map-get? consent-signatures {proposal-id: proposal-id, signer: signer})
)

(define-read-only (is-consent-valid (proposal-id uint))
  (let ((proposal (map-get? consent-proposals proposal-id)))
    (match proposal
      prop (and 
             (get finalized prop)
             (< stacks-block-height (get expires-at prop))
           )
      false
    )
  )
)


(define-map provider-ratings
  {provider: principal, patient: principal}
  {
    rating: uint,
    feedback: (string-ascii 200),
    rated-at: uint,
    access-log-id: uint
  }
)

(define-map provider-reputation
  principal
  {
    total-ratings: uint,
    total-score: uint,
    average-rating: uint,
    total-access-count: uint,
    last-updated: uint
  }
)

(define-public (submit-provider-rating 
  (provider principal) 
  (rating uint) 
  (feedback (string-ascii 200))
  (access-log-id uint)
)
  (let (
    (patient tx-sender)
    (access-log (map-get? access-logs access-log-id))
    (existing-rating (map-get? provider-ratings {provider: provider, patient: patient}))
  )
    (asserts! (is-some (map-get? patients patient)) ERR-PATIENT-NOT-FOUND)
    (asserts! (is-some (map-get? healthcare-providers provider)) ERR-PROVIDER-NOT-FOUND)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-RATING)
    (asserts! (is-some access-log) ERR-NO-ACCESS-HISTORY)
    (asserts! (is-none existing-rating) ERR-RATING-EXISTS)
    
    (let ((log (unwrap-panic access-log)))
      (asserts! (is-eq (get patient log) patient) ERR-NOT-AUTHORIZED)
      (asserts! (is-eq (get provider log) provider) ERR-NOT-AUTHORIZED)
      
      (map-set provider-ratings {provider: provider, patient: patient} {
        rating: rating,
        feedback: feedback,
        rated-at: stacks-block-height,
        access-log-id: access-log-id
      })
      
      (update-provider-reputation provider rating)
    )
  )
)

(define-private (update-provider-reputation (provider principal) (new-rating uint))
  (let ((current-rep (default-to 
    {total-ratings: u0, total-score: u0, average-rating: u0, total-access-count: u0, last-updated: u0}
    (map-get? provider-reputation provider))))
    
    (let (
      (new-total-ratings (+ (get total-ratings current-rep) u1))
      (new-total-score (+ (get total-score current-rep) new-rating))
      (new-average (/ new-total-score new-total-ratings))
    )
      (map-set provider-reputation provider {
        total-ratings: new-total-ratings,
        total-score: new-total-score,
        average-rating: new-average,
        total-access-count: (get total-access-count current-rep),
        last-updated: stacks-block-height
      })
      (ok true)
    )
  )
)

(define-read-only (get-provider-rating (provider principal) (patient principal))
  (map-get? provider-ratings {provider: provider, patient: patient})
)

(define-read-only (get-provider-reputation (provider principal))
  (map-get? provider-reputation provider)
)

(define-read-only (get-provider-average-rating (provider principal))
  (match (map-get? provider-reputation provider)
    rep (ok (get average-rating rep))
    (ok u0)
  )
)

(define-map permission-history
  uint
  {
    patient: principal,
    provider: principal,
    action: (string-ascii 10),
    timestamp: uint,
    duration: uint,
    access-type: (string-ascii 20),
    record-hash: (string-ascii 64)
  }
)

(define-data-var next-audit-id uint u1)

(define-private (log-permission-event 
  (patient principal)
  (provider principal) 
  (action (string-ascii 10))
  (duration uint)
  (access-type (string-ascii 20))
  (record-hash (string-ascii 64))
)
  (let ((audit-id (var-get next-audit-id)))
    (map-set permission-history audit-id {
      patient: patient,
      provider: provider,
      action: action,
      timestamp: stacks-block-height,
      duration: duration,
      access-type: access-type,
      record-hash: record-hash
    })
    (var-set next-audit-id (+ audit-id u1))
    audit-id
  )
)

(define-public (grant-permission-with-audit
  (provider principal)
  (duration uint)
  (access-type (string-ascii 20))
  (record-hash (string-ascii 64))
)
  (let ((patient tx-sender)
        (grant-result (grant-access-permission provider duration access-type record-hash)))
    (if (is-ok grant-result)
      (begin
        (log-permission-event patient provider "GRANTED" duration access-type record-hash)
        (ok true)
      )
      grant-result
    )
  )
)

(define-public (revoke-permission-with-audit (provider principal))
  (let ((patient tx-sender)
        (permission (map-get? access-permissions {patient: patient, provider: provider}))
        (revoke-result (revoke-access-permission provider)))
    (if (is-ok revoke-result)
      (begin
        (match permission
          perm (log-permission-event patient provider "REVOKED" u0 (get access-type perm) (get record-hash perm))
          u0
        )
        (ok true)
      )
      revoke-result
    )
  )
)

(define-read-only (get-permission-history (audit-id uint))
  (map-get? permission-history audit-id)
)

(define-read-only (get-patient-permission-history (patient principal))
  (ok patient)
)

(define-read-only (get-provider-permission-history (provider principal))
  (ok provider)
)

(define-read-only (get-audit-count)
  (ok (- (var-get next-audit-id) u1))
)

(define-map delegations
  {patient: principal, representative: principal}
  {
    granted-at: uint,
    expires-at: uint,
    active: bool
  }
)

(define-data-var next-delegation-id uint u1)

(define-public (delegate-permission-authority 
  (representative principal) 
  (duration uint)
)
  (let (
    (patient tx-sender)
    (current-block stacks-block-height)
    (expires-at (+ current-block duration))
  )
    (asserts! (is-some (map-get? patients patient)) ERR-PATIENT-NOT-FOUND)
    (asserts! (<= duration MAX-DELEGATION-DURATION) ERR-INVALID-DURATION)
    (asserts! (> duration u0) ERR-INVALID-DURATION)
    
    (map-set delegations {patient: patient, representative: representative} {
      granted-at: current-block,
      expires-at: expires-at,
      active: true
    })
    (ok true)
  )
)

(define-public (revoke-delegation (representative principal))
  (let ((patient tx-sender))
    (asserts! (is-some (map-get? delegations {patient: patient, representative: representative})) ERR-DELEGATION-NOT-FOUND)
    (map-set delegations {patient: patient, representative: representative}
      (merge 
        (unwrap-panic (map-get? delegations {patient: patient, representative: representative}))
        {active: false}
      )
    )
    (ok true)
  )
)

(define-private (check-delegation (patient principal) (representative principal))
  (let ((delegation (map-get? delegations {patient: patient, representative: representative})))
    (match delegation
      del (and 
            (get active del)
            (< stacks-block-height (get expires-at del))
          )
      false
    )
  )
)

(define-public (grant-permission-as-representative
  (patient principal)
  (provider principal)
  (duration uint)
  (access-type (string-ascii 20))
  (record-hash (string-ascii 64))
)
  (let ((representative tx-sender))
    (asserts! (check-delegation patient representative) ERR-DELEGATION-NOT-FOUND)
    (grant-access-permission-internal patient provider duration access-type record-hash)
  )
)

(define-private (grant-access-permission-internal
  (patient principal)
  (provider principal)
  (duration uint)
  (access-type (string-ascii 20))
  (record-hash (string-ascii 64))
)
  (let (
    (current-block stacks-block-height)
    (expires-at (+ current-block duration))
  )
    (asserts! (is-some (map-get? patients patient)) ERR-PATIENT-NOT-FOUND)
    (asserts! (is-some (map-get? healthcare-providers provider)) ERR-PROVIDER-NOT-FOUND)
    (asserts! (<= duration MAX-PERMISSION-DURATION) ERR-INVALID-DURATION)
    (asserts! (> duration u0) ERR-INVALID-DURATION)
    
    (map-set access-permissions {patient: patient, provider: provider} {
      granted-at: current-block,
      expires-at: expires-at,
      access-type: access-type,
      record-hash: record-hash,
      active: true
    })
    (ok true)
  )
)

(define-public (revoke-permission-as-representative (patient principal) (provider principal))
  (let ((representative tx-sender))
    (asserts! (check-delegation patient representative) ERR-DELEGATION-NOT-FOUND)
    (asserts! (is-some (map-get? access-permissions {patient: patient, provider: provider})) ERR-PERMISSION-NOT-FOUND)
    
    (map-set access-permissions {patient: patient, provider: provider}
      (merge 
        (unwrap-panic (map-get? access-permissions {patient: patient, provider: provider}))
        {active: false}
      )
    )
    (ok true)
  )
)

(define-read-only (get-delegation (patient principal) (representative principal))
  (map-get? delegations {patient: patient, representative: representative})
)

(define-read-only (check-delegation-status (patient principal) (representative principal))
  (check-delegation patient representative)
)

(define-map prescriptions
  uint
  {
    patient: principal,
    provider: principal,
    medication: (string-ascii 100),
    dosage: (string-ascii 50),
    quantity: uint,
    issued-at: uint,
    expires-at: uint,
    prescription-hash: (string-ascii 64),
    dispensed: bool,
    revoked: bool
  }
)

(define-map pharmacy-verifications
  {prescription-id: uint, pharmacy: principal}
  {
    dispensed-at: uint,
    pharmacist: principal,
    verification-hash: (string-ascii 64)
  }
)

(define-data-var next-prescription-id uint u1)

(define-public (authorize-prescription
  (patient principal)
  (medication (string-ascii 100))
  (dosage (string-ascii 50))
  (quantity uint)
  (duration uint)
  (prescription-hash (string-ascii 64))
)
  (let (
    (provider tx-sender)
    (prescription-id (var-get next-prescription-id))
    (current-block stacks-block-height)
    (expires-at (+ current-block duration))
  )
    (asserts! (is-some (map-get? healthcare-providers provider)) ERR-PROVIDER-NOT-FOUND)
    (asserts! (is-some (map-get? patients patient)) ERR-PATIENT-NOT-FOUND)
    (asserts! (> quantity u0) ERR-INVALID-DURATION)
    (asserts! (> duration u0) ERR-INVALID-DURATION)
    
    (map-set prescriptions prescription-id {
      patient: patient,
      provider: provider,
      medication: medication,
      dosage: dosage,
      quantity: quantity,
      issued-at: current-block,
      expires-at: expires-at,
      prescription-hash: prescription-hash,
      dispensed: false,
      revoked: false
    })
    (var-set next-prescription-id (+ prescription-id u1))
    (ok prescription-id)
  )
)

(define-public (verify-and-dispense
  (prescription-id uint)
  (verification-hash (string-ascii 64))
)
  (let (
    (pharmacy tx-sender)
    (prescription (map-get? prescriptions prescription-id))
    (current-block stacks-block-height)
  )
    (asserts! (is-some prescription) ERR-PRESCRIPTION-NOT-FOUND)
    (let ((rx (unwrap-panic prescription)))
      (asserts! (not (get dispensed rx)) ERR-ALREADY-DISPENSED)
      (asserts! (not (get revoked rx)) ERR-PRESCRIPTION-REVOKED)
      (asserts! (< current-block (get expires-at rx)) ERR-PRESCRIPTION-EXPIRED)
      
      (map-set pharmacy-verifications {prescription-id: prescription-id, pharmacy: pharmacy} {
        dispensed-at: current-block,
        pharmacist: pharmacy,
        verification-hash: verification-hash
      })
      
      (map-set prescriptions prescription-id (merge rx {dispensed: true}))
      (ok true)
    )
  )
)

(define-public (revoke-prescription (prescription-id uint))
  (let ((prescription (map-get? prescriptions prescription-id)))
    (asserts! (is-some prescription) ERR-PRESCRIPTION-NOT-FOUND)
    (let ((rx (unwrap-panic prescription)))
      (asserts! (is-eq tx-sender (get provider rx)) ERR-NOT-AUTHORIZED)
      (asserts! (not (get dispensed rx)) ERR-ALREADY-DISPENSED)
      
      (map-set prescriptions prescription-id (merge rx {revoked: true}))
      (ok true)
    )
  )
)

(define-read-only (get-prescription (prescription-id uint))
  (map-get? prescriptions prescription-id)
)

(define-read-only (check-prescription-status (prescription-id uint))
  (let ((prescription (map-get? prescriptions prescription-id)))
    (match prescription
      rx (and
           (not (get dispensed rx))
           (not (get revoked rx))
           (< stacks-block-height (get expires-at rx))
         )
      false
    )
  )
)