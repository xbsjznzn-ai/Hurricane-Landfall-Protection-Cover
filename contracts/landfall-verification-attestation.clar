;; title: landfall-verification-attestation
;; version: 1.0.0
;; summary: Hurricane landfall verification and attestation contract
;; description: Records and verifies confirmed landfall events with Saffir-Simpson categorization at trigger zones

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-LANDFALL-ID (err u201))
(define-constant ERR-LANDFALL-NOT-FOUND (err u202))
(define-constant ERR-ALREADY-ATTESTED (err u203))
(define-constant ERR-INVALID-CATEGORY (err u204))
(define-constant ERR-INVALID-COORDINATES (err u205))
(define-constant ERR-INSUFFICIENT-ATTESTATIONS (err u206))
(define-constant ERR-ATTESTATION-EXISTS (err u207))
(define-constant ERR-INVALID-STORM-ID (err u208))
(define-constant ERR-ZONE-NOT-FOUND (err u209))

;; Category thresholds (sustained wind speeds in mph)
(define-constant CATEGORY-1-MIN u74)
(define-constant CATEGORY-2-MIN u96)
(define-constant CATEGORY-3-MIN u111)
(define-constant CATEGORY-4-MIN u130)
(define-constant CATEGORY-5-MIN u157)

;; Attestation requirements
(define-constant MIN-ATTESTATIONS-REQUIRED u3)
(define-constant MAX-ATTESTORS u10)

;; Data Variables
(define-data-var verification-admin principal CONTRACT-OWNER)
(define-data-var total-landfalls uint u0)
(define-data-var total-trigger-zones uint u0)
(define-data-var attestation-threshold uint MIN-ATTESTATIONS-REQUIRED)

;; Landfall Event Data
;; Comprehensive record of verified landfall events
(define-map landfall-events
  { landfall-id: (string-ascii 30) }
  {
    storm-id: (string-ascii 20),
    storm-name: (string-ascii 50),
    landfall-latitude: int,
    landfall-longitude: int,
    category: uint,
    wind-speed: uint,
    timestamp: uint,
    block-height: uint,
    is-verified: bool,
    attestation-count: uint,
    recorded-by: principal
  }
)

;; Attestations from authorized verifiers
(define-map landfall-attestations
  { landfall-id: (string-ascii 30), attestor: principal }
  {
    attested: bool,
    attestation-timestamp: uint,
    attestation-block: uint,
    notes: (string-ascii 100)
  }
)

;; Trigger Zone Definitions
;; Geographic zones that activate insurance policies
(define-map trigger-zones
  { zone-id: (string-ascii 20) }
  {
    zone-name: (string-ascii 50),
    center-latitude: int,
    center-longitude: int,
    radius-km: uint,
    is-active: bool,
    created-at: uint
  }
)

;; Landfall impacts on trigger zones
(define-map zone-impacts
  { landfall-id: (string-ascii 30), zone-id: (string-ascii 20) }
  {
    impacted: bool,
    distance-km: uint,
    verified-at: uint
  }
)

;; Authorized attestors registry
(define-map authorized-attestors
  { attestor: principal }
  {
    authorized: bool,
    organization: (string-ascii 50),
    authorized-at: uint,
    authorized-by: principal
  }
)

;; Landfall verification status history
(define-map verification-history
  { landfall-id: (string-ascii 30), history-index: uint }
  {
    status-change: (string-ascii 30),
    changed-at: uint,
    changed-by: principal
  }
)

;; Public Functions

;; Record new landfall event
(define-public (record-landfall
    (landfall-id (string-ascii 30))
    (storm-id (string-ascii 20))
    (storm-name (string-ascii 50))
    (latitude int)
    (longitude int)
    (wind-speed uint)
    (category uint))
  (begin
    (asserts! (is-authorized-attestor tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? landfall-events { landfall-id: landfall-id })) ERR-ALREADY-ATTESTED)
    (asserts! (and (>= category u1) (<= category u5)) ERR-INVALID-CATEGORY)
    (asserts! (is-valid-category wind-speed category) ERR-INVALID-CATEGORY)
    
    (map-set landfall-events
      { landfall-id: landfall-id }
      {
        storm-id: storm-id,
        storm-name: storm-name,
        landfall-latitude: latitude,
        landfall-longitude: longitude,
        category: category,
        wind-speed: wind-speed,
        timestamp: stacks-block-height,
        block-height: stacks-block-height,
        is-verified: false,
        attestation-count: u0,
        recorded-by: tx-sender
      }
    )
    
    ;; Record initial verification history
    (map-set verification-history
      { landfall-id: landfall-id, history-index: u0 }
      {
        status-change: "recorded",
        changed-at: stacks-block-height,
        changed-by: tx-sender
      }
    )
    
    (var-set total-landfalls (+ (var-get total-landfalls) u1))
    (ok true)
  )
)

;; Attest to landfall event
(define-public (attest-landfall 
    (landfall-id (string-ascii 30))
    (notes (string-ascii 100)))
  (let
    (
      (landfall (unwrap! (map-get? landfall-events { landfall-id: landfall-id }) ERR-LANDFALL-NOT-FOUND))
      (existing-attestation (map-get? landfall-attestations { landfall-id: landfall-id, attestor: tx-sender }))
    )
    (asserts! (is-authorized-attestor tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-none existing-attestation) ERR-ATTESTATION-EXISTS)
    
    ;; Record attestation
    (map-set landfall-attestations
      { landfall-id: landfall-id, attestor: tx-sender }
      {
        attested: true,
        attestation-timestamp: stacks-block-height,
        attestation-block: stacks-block-height,
        notes: notes
      }
    )
    
    ;; Update attestation count
    (let ((new-count (+ (get attestation-count landfall) u1)))
      (map-set landfall-events
        { landfall-id: landfall-id }
        (merge landfall { 
          attestation-count: new-count,
          is-verified: (>= new-count (var-get attestation-threshold))
        })
      )
      
      ;; Record verification status change if threshold met
      (if (>= new-count (var-get attestation-threshold))
        (map-set verification-history
          { landfall-id: landfall-id, history-index: new-count }
          {
            status-change: "verified",
            changed-at: stacks-block-height,
            changed-by: tx-sender
          }
        )
        true
      )
    )
    
    (ok true)
  )
)

;; Register trigger zone
(define-public (register-trigger-zone
    (zone-id (string-ascii 20))
    (zone-name (string-ascii 50))
    (center-latitude int)
    (center-longitude int)
    (radius-km uint))
  (begin
    (asserts! (is-eq tx-sender (var-get verification-admin)) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? trigger-zones { zone-id: zone-id })) ERR-ALREADY-ATTESTED)
    
    (map-set trigger-zones
      { zone-id: zone-id }
      {
        zone-name: zone-name,
        center-latitude: center-latitude,
        center-longitude: center-longitude,
        radius-km: radius-km,
        is-active: true,
        created-at: stacks-block-height
      }
    )
    
    (var-set total-trigger-zones (+ (var-get total-trigger-zones) u1))
    (ok true)
  )
)

;; Record zone impact from landfall
(define-public (record-zone-impact
    (landfall-id (string-ascii 30))
    (zone-id (string-ascii 20))
    (distance-km uint))
  (let
    (
      (landfall (unwrap! (map-get? landfall-events { landfall-id: landfall-id }) ERR-LANDFALL-NOT-FOUND))
      (zone (unwrap! (map-get? trigger-zones { zone-id: zone-id }) ERR-ZONE-NOT-FOUND))
    )
    (asserts! (is-authorized-attestor tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (get is-verified landfall) ERR-INSUFFICIENT-ATTESTATIONS)
    
    (map-set zone-impacts
      { landfall-id: landfall-id, zone-id: zone-id }
      {
        impacted: (<= distance-km (get radius-km zone)),
        distance-km: distance-km,
        verified-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Authorize new attestor
(define-public (authorize-attestor
    (attestor principal)
    (organization (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender (var-get verification-admin)) ERR-NOT-AUTHORIZED)
    (map-set authorized-attestors
      { attestor: attestor }
      {
        authorized: true,
        organization: organization,
        authorized-at: stacks-block-height,
        authorized-by: tx-sender
      }
    )
    (ok true)
  )
)

;; Revoke attestor authorization
(define-public (revoke-attestor (attestor principal))
  (begin
    (asserts! (is-eq tx-sender (var-get verification-admin)) ERR-NOT-AUTHORIZED)
    (map-set authorized-attestors
      { attestor: attestor }
      {
        authorized: false,
        organization: "",
        authorized-at: stacks-block-height,
        authorized-by: tx-sender
      }
    )
    (ok true)
  )
)

;; Update attestation threshold
(define-public (update-attestation-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= new-threshold u1) (<= new-threshold MAX-ATTESTORS)) ERR-INVALID-CATEGORY)
    (var-set attestation-threshold new-threshold)
    (ok true)
  )
)

;; Deactivate trigger zone
(define-public (deactivate-zone (zone-id (string-ascii 20)))
  (let
    ((zone (unwrap! (map-get? trigger-zones { zone-id: zone-id }) ERR-ZONE-NOT-FOUND)))
    (asserts! (is-eq tx-sender (var-get verification-admin)) ERR-NOT-AUTHORIZED)
    (map-set trigger-zones
      { zone-id: zone-id }
      (merge zone { is-active: false })
    )
    (ok true)
  )
)

;; Read-Only Functions

;; Get landfall event details
(define-read-only (get-landfall-event (landfall-id (string-ascii 30)))
  (map-get? landfall-events { landfall-id: landfall-id })
)

;; Get attestation details
(define-read-only (get-attestation (landfall-id (string-ascii 30)) (attestor principal))
  (map-get? landfall-attestations { landfall-id: landfall-id, attestor: attestor })
)

;; Get trigger zone details
(define-read-only (get-trigger-zone (zone-id (string-ascii 20)))
  (map-get? trigger-zones { zone-id: zone-id })
)

;; Get zone impact details
(define-read-only (get-zone-impact (landfall-id (string-ascii 30)) (zone-id (string-ascii 20)))
  (map-get? zone-impacts { landfall-id: landfall-id, zone-id: zone-id })
)

;; Check if landfall is verified
(define-read-only (is-landfall-verified (landfall-id (string-ascii 30)))
  (match (map-get? landfall-events { landfall-id: landfall-id })
    landfall (ok (get is-verified landfall))
    ERR-LANDFALL-NOT-FOUND
  )
)

;; Get total landfalls recorded
(define-read-only (get-total-landfalls)
  (ok (var-get total-landfalls))
)

;; Get attestation threshold
(define-read-only (get-attestation-threshold)
  (ok (var-get attestation-threshold))
)

;; Check attestor authorization
(define-read-only (is-attestor-authorized (attestor principal))
  (default-to { authorized: false, organization: "", authorized-at: u0, authorized-by: CONTRACT-OWNER }
    (map-get? authorized-attestors { attestor: attestor }))
)

;; Get verification history entry
(define-read-only (get-verification-history (landfall-id (string-ascii 30)) (history-index uint))
  (map-get? verification-history { landfall-id: landfall-id, history-index: history-index })
)

;; Private Functions

;; Validate category matches wind speed
(define-private (is-valid-category (wind-speed uint) (category uint))
  (if (is-eq category u5)
    (>= wind-speed CATEGORY-5-MIN)
    (if (is-eq category u4)
      (and (>= wind-speed CATEGORY-4-MIN) (< wind-speed CATEGORY-5-MIN))
      (if (is-eq category u3)
        (and (>= wind-speed CATEGORY-3-MIN) (< wind-speed CATEGORY-4-MIN))
        (if (is-eq category u2)
          (and (>= wind-speed CATEGORY-2-MIN) (< wind-speed CATEGORY-3-MIN))
          (and (>= wind-speed CATEGORY-1-MIN) (< wind-speed CATEGORY-2-MIN))
        )
      )
    )
  )
)

;; Check if caller is authorized attestor
(define-private (is-authorized-attestor (caller principal))
  (or
    (is-eq caller (var-get verification-admin))
    (get authorized (default-to { authorized: false, organization: "", authorized-at: u0, authorized-by: CONTRACT-OWNER }
      (map-get? authorized-attestors { attestor: caller })))
  )
)

