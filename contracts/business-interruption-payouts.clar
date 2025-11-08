;; title: business-interruption-payouts
;; version: 1.0.0
;; summary: Business interruption insurance payout management contract
;; description: Manages parametric insurance policies and automated payouts based on verified hurricane landfall events

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-POLICY-NOT-FOUND (err u301))
(define-constant ERR-INSUFFICIENT-FUNDS (err u302))
(define-constant ERR-POLICY-EXISTS (err u303))
(define-constant ERR-INVALID-AMOUNT (err u304))
(define-constant ERR-POLICY-EXPIRED (err u305))
(define-constant ERR-POLICY-INACTIVE (err u306))
(define-constant ERR-PAYOUT-ALREADY-CLAIMED (err u307))
(define-constant ERR-NO-TRIGGER (err u308))
(define-constant ERR-INVALID-CATEGORY (err u309))
(define-constant ERR-TRANSFER-FAILED (err u310))

;; Payout multipliers by hurricane category
(define-constant CATEGORY-1-MULTIPLIER u100)  ;; 1.0x (represented as percentage)
(define-constant CATEGORY-2-MULTIPLIER u150)  ;; 1.5x
(define-constant CATEGORY-3-MULTIPLIER u250)  ;; 2.5x
(define-constant CATEGORY-4-MULTIPLIER u400)  ;; 4.0x
(define-constant CATEGORY-5-MULTIPLIER u600)  ;; 6.0x

;; Policy tiers
(define-constant TIER-BASIC u1)
(define-constant TIER-STANDARD u2)
(define-constant TIER-PREMIUM u3)

;; Minimum and maximum coverage amounts (in microSTX)
(define-constant MIN-COVERAGE u1000000)      ;; 1 STX
(define-constant MAX-COVERAGE u1000000000)   ;; 1000 STX
(define-constant MIN-PREMIUM u100000)        ;; 0.1 STX

;; Data Variables
(define-data-var payout-admin principal CONTRACT-OWNER)
(define-data-var total-policies uint u0)
(define-data-var total-payouts uint u0)
(define-data-var total-payout-amount uint u0)
(define-data-var contract-balance uint u0)
(define-data-var emergency-pause bool false)

;; Insurance Policy Data
(define-map policies
  { policy-id: (string-ascii 30) }
  {
    policyholder: principal,
    coverage-amount: uint,
    premium-paid: uint,
    coverage-tier: uint,
    insured-latitude: int,
    insured-longitude: int,
    trigger-radius-km: uint,
    start-date: uint,
    end-date: uint,
    is-active: bool,
    payout-claimed: bool
  }
)

;; Payout Records
(define-map payout-records
  { policy-id: (string-ascii 30), landfall-id: (string-ascii 30) }
  {
    payout-amount: uint,
    hurricane-category: uint,
    distance-km: uint,
    payout-timestamp: uint,
    payout-block: uint
  }
)

;; Policy trigger events
(define-map policy-triggers
  { policy-id: (string-ascii 30), trigger-index: uint }
  {
    landfall-id: (string-ascii 30),
    triggered-at: uint,
    category: uint,
    distance-km: uint
  }
)

;; Track trigger count per policy
(define-map policy-trigger-count
  { policy-id: (string-ascii 30) }
  { count: uint }
)

;; Premium pool tracking
(define-map premium-contributions
  { contributor: principal }
  { total-contributed: uint, contribution-count: uint }
)

;; Payout queue for processing
(define-map payout-queue
  { queue-index: uint }
  {
    policy-id: (string-ascii 30),
    landfall-id: (string-ascii 30),
    amount: uint,
    queued-at: uint,
    processed: bool
  }
)

(define-data-var queue-index uint u0)

;; Public Functions

;; Register new insurance policy
(define-public (register-policy
    (policy-id (string-ascii 30))
    (coverage-amount uint)
    (coverage-tier uint)
    (insured-latitude int)
    (insured-longitude int)
    (trigger-radius-km uint)
    (duration-blocks uint))
  (let
    (
      (premium (calculate-premium coverage-amount coverage-tier duration-blocks))
    )
    (asserts! (not (var-get emergency-pause)) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? policies { policy-id: policy-id })) ERR-POLICY-EXISTS)
    (asserts! (and (>= coverage-amount MIN-COVERAGE) (<= coverage-amount MAX-COVERAGE)) ERR-INVALID-AMOUNT)
    (asserts! (and (>= coverage-tier TIER-BASIC) (<= coverage-tier TIER-PREMIUM)) ERR-INVALID-CATEGORY)
    (asserts! (>= premium MIN-PREMIUM) ERR-INVALID-AMOUNT)
    
    ;; Transfer premium to contract
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
    
    ;; Register policy
    (map-set policies
      { policy-id: policy-id }
      {
        policyholder: tx-sender,
        coverage-amount: coverage-amount,
        premium-paid: premium,
        coverage-tier: coverage-tier,
        insured-latitude: insured-latitude,
        insured-longitude: insured-longitude,
        trigger-radius-km: trigger-radius-km,
        start-date: stacks-block-height,
        end-date: (+ stacks-block-height duration-blocks),
        is-active: true,
        payout-claimed: false
      }
    )
    
    ;; Initialize trigger count
    (map-set policy-trigger-count
      { policy-id: policy-id }
      { count: u0 }
    )
    
    ;; Track premium contribution
    (let
      ((contrib (default-to { total-contributed: u0, contribution-count: u0 }
                            (map-get? premium-contributions { contributor: tx-sender }))))
      (map-set premium-contributions
        { contributor: tx-sender }
        {
          total-contributed: (+ (get total-contributed contrib) premium),
          contribution-count: (+ (get contribution-count contrib) u1)
        }
      )
    )
    
    (var-set contract-balance (+ (var-get contract-balance) premium))
    (var-set total-policies (+ (var-get total-policies) u1))
    (ok true)
  )
)

;; Trigger payout for policy based on landfall
(define-public (trigger-payout
    (policy-id (string-ascii 30))
    (landfall-id (string-ascii 30))
    (hurricane-category uint)
    (distance-km uint))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) ERR-POLICY-NOT-FOUND))
      (multiplier (get-category-multiplier hurricane-category))
      (base-payout (get coverage-amount policy))
      (payout-amount (/ (* base-payout multiplier) u100))
      (trigger-count (default-to { count: u0 } (map-get? policy-trigger-count { policy-id: policy-id })))
    )
    (asserts! (not (var-get emergency-pause)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq tx-sender (var-get payout-admin)) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active policy) ERR-POLICY-INACTIVE)
    (asserts! (not (get payout-claimed policy)) ERR-PAYOUT-ALREADY-CLAIMED)
    (asserts! (<= stacks-block-height (get end-date policy)) ERR-POLICY-EXPIRED)
    (asserts! (<= distance-km (get trigger-radius-km policy)) ERR-NO-TRIGGER)
    (asserts! (and (>= hurricane-category u1) (<= hurricane-category u5)) ERR-INVALID-CATEGORY)
    (asserts! (>= (var-get contract-balance) payout-amount) ERR-INSUFFICIENT-FUNDS)
    
    ;; Record trigger event
    (map-set policy-triggers
      { policy-id: policy-id, trigger-index: (get count trigger-count) }
      {
        landfall-id: landfall-id,
        triggered-at: stacks-block-height,
        category: hurricane-category,
        distance-km: distance-km
      }
    )
    
    ;; Increment trigger count
    (map-set policy-trigger-count
      { policy-id: policy-id }
      { count: (+ (get count trigger-count) u1) }
    )
    
    ;; Execute payout
    (try! (as-contract (stx-transfer? payout-amount tx-sender (get policyholder policy))))
    
    ;; Record payout
    (map-set payout-records
      { policy-id: policy-id, landfall-id: landfall-id }
      {
        payout-amount: payout-amount,
        hurricane-category: hurricane-category,
        distance-km: distance-km,
        payout-timestamp: stacks-block-height,
        payout-block: stacks-block-height
      }
    )
    
    ;; Update policy status
    (map-set policies
      { policy-id: policy-id }
      (merge policy { payout-claimed: true, is-active: false })
    )
    
    ;; Update contract state
    (var-set contract-balance (- (var-get contract-balance) payout-amount))
    (var-set total-payouts (+ (var-get total-payouts) u1))
    (var-set total-payout-amount (+ (var-get total-payout-amount) payout-amount))
    
    (ok payout-amount)
  )
)

;; Cancel policy (only before any claims)
(define-public (cancel-policy (policy-id (string-ascii 30)))
  (let
    ((policy (unwrap! (map-get? policies { policy-id: policy-id }) ERR-POLICY-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get policyholder policy)) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active policy) ERR-POLICY-INACTIVE)
    (asserts! (not (get payout-claimed policy)) ERR-PAYOUT-ALREADY-CLAIMED)
    
    ;; Deactivate policy
    (map-set policies
      { policy-id: policy-id }
      (merge policy { is-active: false })
    )
    (ok true)
  )
)

;; Fund contract pool (for capitalization)
(define-public (fund-pool (amount uint))
  (begin
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (ok true)
  )
)

;; Toggle emergency pause
(define-public (toggle-emergency-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set emergency-pause (not (var-get emergency-pause)))
    (ok (var-get emergency-pause))
  )
)

;; Transfer admin role
(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get payout-admin)) ERR-NOT-AUTHORIZED)
    (var-set payout-admin new-admin)
    (ok true)
  )
)

;; Read-Only Functions

;; Get policy details
(define-read-only (get-policy (policy-id (string-ascii 30)))
  (map-get? policies { policy-id: policy-id })
)

;; Get payout record
(define-read-only (get-payout-record (policy-id (string-ascii 30)) (landfall-id (string-ascii 30)))
  (map-get? payout-records { policy-id: policy-id, landfall-id: landfall-id })
)

;; Get policy trigger event
(define-read-only (get-policy-trigger (policy-id (string-ascii 30)) (trigger-index uint))
  (map-get? policy-triggers { policy-id: policy-id, trigger-index: trigger-index })
)

;; Get trigger count for policy
(define-read-only (get-trigger-count (policy-id (string-ascii 30)))
  (default-to { count: u0 } (map-get? policy-trigger-count { policy-id: policy-id }))
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  (ok {
    total-policies: (var-get total-policies),
    total-payouts: (var-get total-payouts),
    total-payout-amount: (var-get total-payout-amount),
    contract-balance: (var-get contract-balance)
  })
)

;; Get premium contributions by user
(define-read-only (get-premium-contributions (contributor principal))
  (default-to { total-contributed: u0, contribution-count: u0 }
    (map-get? premium-contributions { contributor: contributor }))
)

;; Check if policy is active
(define-read-only (is-policy-active (policy-id (string-ascii 30)))
  (match (map-get? policies { policy-id: policy-id })
    policy (ok (and (get is-active policy) (<= stacks-block-height (get end-date policy))))
    ERR-POLICY-NOT-FOUND
  )
)

;; Get current admin
(define-read-only (get-payout-admin)
  (ok (var-get payout-admin))
)

;; Check emergency pause status
(define-read-only (is-emergency-paused)
  (ok (var-get emergency-pause))
)

;; Private Functions

;; Calculate premium based on coverage and tier
(define-private (calculate-premium (coverage-amount uint) (tier uint) (duration-blocks uint))
  (let
    (
      (base-rate (if (is-eq tier TIER-PREMIUM)
                    u5  ;; 5%
                    (if (is-eq tier TIER-STANDARD)
                      u3  ;; 3%
                      u2  ;; 2% for basic
                    )))
      (time-factor (/ duration-blocks u144))  ;; Approximate days (assuming ~10 min blocks)
    )
    (/ (* (* coverage-amount base-rate) time-factor) u36500)  ;; Annualized and adjusted
  )
)

;; Get category multiplier
(define-private (get-category-multiplier (category uint))
  (if (is-eq category u5)
    CATEGORY-5-MULTIPLIER
    (if (is-eq category u4)
      CATEGORY-4-MULTIPLIER
      (if (is-eq category u3)
        CATEGORY-3-MULTIPLIER
        (if (is-eq category u2)
          CATEGORY-2-MULTIPLIER
          CATEGORY-1-MULTIPLIER
        )
      )
    )
  )
)

