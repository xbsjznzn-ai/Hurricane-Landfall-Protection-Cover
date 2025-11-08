;; title: nhc-storm-data-oracle
;; version: 1.0.0
;; summary: National Hurricane Center storm data oracle contract
;; description: Stores and manages hurricane tracking data including wind speeds, coordinates, and storm classifications from NHC

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-STORM-ID (err u101))
(define-constant ERR-INVALID-WIND-SPEED (err u102))
(define-constant ERR-INVALID-COORDINATES (err u103))
(define-constant ERR-STORM-NOT-FOUND (err u104))
(define-constant ERR-ALREADY-EXISTS (err u105))
(define-constant ERR-INVALID-TIMESTAMP (err u106))
(define-constant ERR-INVALID-CATEGORY (err u107))

;; Maximum values for validation
(define-constant MAX-WIND-SPEED u200) ;; mph
(define-constant MAX-LATITUDE u90000) ;; 90.000 degrees * 1000
(define-constant MAX-LONGITUDE u180000) ;; 180.000 degrees * 1000
(define-constant MIN-LATITUDE u0)
(define-constant MIN-LONGITUDE u0)

;; Data Variables
(define-data-var oracle-operator principal CONTRACT-OWNER)
(define-data-var total-storms uint u0)
(define-data-var last-update-height uint u0)
(define-data-var emergency-shutdown bool false)

;; Storm Data Structure
;; Stores comprehensive hurricane information from NHC
(define-map storm-data
  { storm-id: (string-ascii 20) }
  {
    storm-name: (string-ascii 50),
    wind-speed: uint,
    latitude: int,
    longitude: int,
    timestamp: uint,
    block-height: uint,
    category: uint,
    is-active: bool,
    last-updated-by: principal
  }
)

;; Storm Update History
;; Maintains audit trail of all storm data updates
(define-map storm-updates
  { storm-id: (string-ascii 20), update-index: uint }
  {
    wind-speed: uint,
    latitude: int,
    longitude: int,
    timestamp: uint,
    block-height: uint,
    updated-by: principal
  }
)

;; Track number of updates per storm
(define-map storm-update-count
  { storm-id: (string-ascii 20) }
  { count: uint }
)

;; Active storms list
(define-map active-storms
  { index: uint }
  { storm-id: (string-ascii 20) }
)

;; Authorization Management
;; Tracks authorized data providers
(define-map authorized-providers
  { provider: principal }
  { authorized: bool, authorized-at: uint }
)

;; Public Functions

;; Register new storm in the oracle
(define-public (register-storm 
    (storm-id (string-ascii 20))
    (storm-name (string-ascii 50))
    (wind-speed uint)
    (latitude int)
    (longitude int)
    (category uint))
  (begin
    (asserts! (not (var-get emergency-shutdown)) ERR-NOT-AUTHORIZED)
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? storm-data { storm-id: storm-id })) ERR-ALREADY-EXISTS)
    (asserts! (<= wind-speed MAX-WIND-SPEED) ERR-INVALID-WIND-SPEED)
    (asserts! (and (>= latitude (* -1 (to-int MAX-LATITUDE))) (<= latitude (to-int MAX-LATITUDE))) ERR-INVALID-COORDINATES)
    (asserts! (and (>= longitude (* -1 (to-int MAX-LONGITUDE))) (<= longitude (to-int MAX-LONGITUDE))) ERR-INVALID-COORDINATES)
    (asserts! (<= category u5) ERR-INVALID-CATEGORY)
    
    (map-set storm-data
      { storm-id: storm-id }
      {
        storm-name: storm-name,
        wind-speed: wind-speed,
        latitude: latitude,
        longitude: longitude,
        timestamp: stacks-block-height,
        block-height: stacks-block-height,
        category: category,
        is-active: true,
        last-updated-by: tx-sender
      }
    )
    
    ;; Initialize update count
    (map-set storm-update-count
      { storm-id: storm-id }
      { count: u0 }
    )
    
    ;; Add to active storms
    (let ((current-count (var-get total-storms)))
      (map-set active-storms
        { index: current-count }
        { storm-id: storm-id }
      )
      (var-set total-storms (+ current-count u1))
    )
    
    (var-set last-update-height stacks-block-height)
    (ok true)
  )
)

;; Update existing storm data
(define-public (update-storm-data
    (storm-id (string-ascii 20))
    (wind-speed uint)
    (latitude int)
    (longitude int)
    (category uint))
  (let
    (
      (storm (unwrap! (map-get? storm-data { storm-id: storm-id }) ERR-STORM-NOT-FOUND))
      (update-count (default-to { count: u0 } (map-get? storm-update-count { storm-id: storm-id })))
    )
    (asserts! (not (var-get emergency-shutdown)) ERR-NOT-AUTHORIZED)
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (<= wind-speed MAX-WIND-SPEED) ERR-INVALID-WIND-SPEED)
    (asserts! (and (>= latitude (* -1 (to-int MAX-LATITUDE))) (<= latitude (to-int MAX-LATITUDE))) ERR-INVALID-COORDINATES)
    (asserts! (and (>= longitude (* -1 (to-int MAX-LONGITUDE))) (<= longitude (to-int MAX-LONGITUDE))) ERR-INVALID-COORDINATES)
    (asserts! (<= category u5) ERR-INVALID-CATEGORY)
    
    ;; Update main storm data
    (map-set storm-data
      { storm-id: storm-id }
      (merge storm {
        wind-speed: wind-speed,
        latitude: latitude,
        longitude: longitude,
        timestamp: stacks-block-height,
        block-height: stacks-block-height,
        category: category,
        last-updated-by: tx-sender
      })
    )
    
    ;; Record update in history
    (map-set storm-updates
      { storm-id: storm-id, update-index: (get count update-count) }
      {
        wind-speed: wind-speed,
        latitude: latitude,
        longitude: longitude,
        timestamp: stacks-block-height,
        block-height: stacks-block-height,
        updated-by: tx-sender
      }
    )
    
    ;; Increment update count
    (map-set storm-update-count
      { storm-id: storm-id }
      { count: (+ (get count update-count) u1) }
    )
    
    (var-set last-update-height stacks-block-height)
    (ok true)
  )
)

;; Deactivate storm (no longer tracking)
(define-public (deactivate-storm (storm-id (string-ascii 20)))
  (let
    ((storm (unwrap! (map-get? storm-data { storm-id: storm-id }) ERR-STORM-NOT-FOUND)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (map-set storm-data
      { storm-id: storm-id }
      (merge storm { is-active: false })
    )
    (ok true)
  )
)

;; Authorize new data provider
(define-public (authorize-provider (provider principal))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-operator)) ERR-NOT-AUTHORIZED)
    (map-set authorized-providers
      { provider: provider }
      { authorized: true, authorized-at: stacks-block-height }
    )
    (ok true)
  )
)

;; Revoke provider authorization
(define-public (revoke-provider (provider principal))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-operator)) ERR-NOT-AUTHORIZED)
    (map-set authorized-providers
      { provider: provider }
      { authorized: false, authorized-at: stacks-block-height }
    )
    (ok true)
  )
)

;; Emergency shutdown toggle
(define-public (toggle-emergency-shutdown)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set emergency-shutdown (not (var-get emergency-shutdown)))
    (ok (var-get emergency-shutdown))
  )
)

;; Transfer operator role
(define-public (transfer-operator (new-operator principal))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-operator)) ERR-NOT-AUTHORIZED)
    (var-set oracle-operator new-operator)
    (ok true)
  )
)

;; Read-Only Functions

;; Get storm data by ID
(define-read-only (get-storm-data (storm-id (string-ascii 20)))
  (map-get? storm-data { storm-id: storm-id })
)

;; Get storm update history
(define-read-only (get-storm-update (storm-id (string-ascii 20)) (update-index uint))
  (map-get? storm-updates { storm-id: storm-id, update-index: update-index })
)

;; Get total number of updates for a storm
(define-read-only (get-update-count (storm-id (string-ascii 20)))
  (default-to { count: u0 } (map-get? storm-update-count { storm-id: storm-id }))
)

;; Get active storm by index
(define-read-only (get-active-storm (index uint))
  (map-get? active-storms { index: index })
)

;; Get total storms count
(define-read-only (get-total-storms)
  (ok (var-get total-storms))
)

;; Get last update block height
(define-read-only (get-last-update-height)
  (ok (var-get last-update-height))
)

;; Check if provider is authorized
(define-read-only (is-provider-authorized (provider principal))
  (default-to { authorized: false, authorized-at: u0 } 
    (map-get? authorized-providers { provider: provider }))
)

;; Get current operator
(define-read-only (get-oracle-operator)
  (ok (var-get oracle-operator))
)

;; Check emergency shutdown status
(define-read-only (is-emergency-shutdown)
  (ok (var-get emergency-shutdown))
)

;; Private Functions

;; Check if caller is authorized
(define-private (is-authorized (caller principal))
  (or 
    (is-eq caller (var-get oracle-operator))
    (get authorized (default-to { authorized: false, authorized-at: u0 } 
      (map-get? authorized-providers { provider: caller })))
  )
)

