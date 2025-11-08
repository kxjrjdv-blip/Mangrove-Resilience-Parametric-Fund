;; title: restoration-payouts
;; version: 1.0.0
;; summary: Automatic disbursements to verified nurseries and planting crews post-event
;; description: This contract manages the parametric fund pool and executes automated payouts based on environmental triggers

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-registered (err u301))
(define-constant err-already-registered (err u302))
(define-constant err-insufficient-funds (err u303))
(define-constant err-invalid-amount (err u304))
(define-constant err-payout-not-found (err u305))
(define-constant err-already-claimed (err u306))
(define-constant err-not-eligible (err u307))
(define-constant err-crew-suspended (err u308))

;; Payout tier constants (in micro-STX)
(define-constant payout-tier-critical u10000000)   ;; 10 STX for critical events
(define-constant payout-tier-high u5000000)        ;; 5 STX for high severity
(define-constant payout-tier-moderate u2000000)    ;; 2 STX for moderate severity
(define-constant min-contribution u1000000)        ;; Minimum 1 STX contribution

;; Data Variables
(define-data-var fund-balance uint u0)
(define-data-var total-contributions uint u0)
(define-data-var total-payouts-issued uint u0)
(define-data-var total-payouts-claimed uint u0)
(define-data-var registered-crews-count uint u0)
(define-data-var payout-count uint u0)

;; Data Maps

;; Registered restoration crews and nurseries
(define-map restoration-crews
  principal
  {
    name: (string-ascii 100),
    location: (string-ascii 100),
    registered-at: uint,
    total-received: uint,
    active: bool,
    verification-status: (string-ascii 20)
  }
)

;; Fund contributors
(define-map contributors
  principal
  {
    total-contributed: uint,
    contribution-count: uint,
    first-contribution: uint
  }
)

;; Payout records
(define-map payouts
  uint ;; payout-id
  {
    recipient: principal,
    amount: uint,
    severity: (string-ascii 20),  ;; "critical", "high", "moderate"
    event-type: (string-ascii 50), ;; "storm-surge", "erosion", "combined"
    location-id: uint,
    issued-at: uint,
    claimed: bool,
    claimed-at: uint
  }
)

;; Crew payout eligibility tracking
(define-map crew-payout-history
  { crew: principal, location-id: uint }
  {
    last-payout-id: uint,
    last-payout-block: uint,
    total-payouts: uint
  }
)

;; Fund statistics per location
(define-map location-fund-stats
  uint ;; location-id
  {
    total-payouts: uint,
    total-amount: uint,
    last-payout: uint
  }
)

;; Public Functions

;; Register as a restoration crew or nursery
(define-public (register-crew (name (string-ascii 100)) (location (string-ascii 100)))
  (begin
    (asserts! (is-none (map-get? restoration-crews tx-sender)) err-already-registered)
    (map-set restoration-crews tx-sender {
      name: name,
      location: location,
      registered-at: stacks-block-height,
      total-received: u0,
      active: true,
      verification-status: "pending"
    })
    (var-set registered-crews-count (+ (var-get registered-crews-count) u1))
    (ok true)
  )
)

;; Verify a crew (admin only)
(define-public (verify-crew (crew principal))
  (let
    (
      (crew-data (unwrap! (map-get? restoration-crews crew) err-not-registered))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set restoration-crews crew (merge crew-data { verification-status: "verified" }))
    (ok true)
  )
)

;; Suspend a crew (admin only)
(define-public (suspend-crew (crew principal))
  (let
    (
      (crew-data (unwrap! (map-get? restoration-crews crew) err-not-registered))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set restoration-crews crew (merge crew-data { active: false }))
    (ok true)
  )
)

;; Contribute to the fund
(define-public (contribute-to-fund (amount uint))
  (begin
    (asserts! (>= amount min-contribution) err-invalid-amount)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update contributor record
    (match (map-get? contributors tx-sender)
      contributor-data
        (map-set contributors tx-sender {
          total-contributed: (+ (get total-contributed contributor-data) amount),
          contribution-count: (+ (get contribution-count contributor-data) u1),
          first-contribution: (get first-contribution contributor-data)
        })
      (map-set contributors tx-sender {
        total-contributed: amount,
        contribution-count: u1,
        first-contribution: stacks-block-height
      })
    )
    
    ;; Update fund balance
    (var-set fund-balance (+ (var-get fund-balance) amount))
    (var-set total-contributions (+ (var-get total-contributions) amount))
    
    (ok amount)
  )
)

;; Issue a payout (called by contract owner based on oracle data)
(define-public (issue-payout 
  (recipient principal)
  (severity (string-ascii 20))
  (event-type (string-ascii 50))
  (location-id uint)
)
  (let
    (
      (payout-id (+ (var-get payout-count) u1))
      (crew-data (unwrap! (map-get? restoration-crews recipient) err-not-registered))
      (payout-amount (determine-payout-amount severity))
    )
    ;; Only owner can issue payouts
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    ;; Verify crew is active and verified
    (asserts! (get active crew-data) err-crew-suspended)
    (asserts! (is-eq (get verification-status crew-data) "verified") err-not-eligible)
    
    ;; Check sufficient funds
    (asserts! (>= (var-get fund-balance) payout-amount) err-insufficient-funds)
    
    ;; Record payout
    (map-set payouts payout-id {
      recipient: recipient,
      amount: payout-amount,
      severity: severity,
      event-type: event-type,
      location-id: location-id,
      issued-at: stacks-block-height,
      claimed: false,
      claimed-at: u0
    })
    
    ;; Update crew payout history
    (match (map-get? crew-payout-history { crew: recipient, location-id: location-id })
      history
        (map-set crew-payout-history { crew: recipient, location-id: location-id } {
          last-payout-id: payout-id,
          last-payout-block: stacks-block-height,
          total-payouts: (+ (get total-payouts history) u1)
        })
      (map-set crew-payout-history { crew: recipient, location-id: location-id } {
        last-payout-id: payout-id,
        last-payout-block: stacks-block-height,
        total-payouts: u1
      })
    )
    
    ;; Update location stats
    (update-location-stats location-id payout-amount)
    
    ;; Update counters
    (var-set payout-count payout-id)
    (var-set total-payouts-issued (+ (var-get total-payouts-issued) u1))
    
    (ok payout-id)
  )
)

;; Claim a payout
(define-public (claim-payout (payout-id uint))
  (let
    (
      (payout-data (unwrap! (map-get? payouts payout-id) err-payout-not-found))
      (payout-amount (get amount payout-data))
    )
    ;; Verify caller is recipient
    (asserts! (is-eq tx-sender (get recipient payout-data)) err-not-eligible)
    
    ;; Verify not already claimed
    (asserts! (not (get claimed payout-data)) err-already-claimed)
    
    ;; Check sufficient funds
    (asserts! (>= (var-get fund-balance) payout-amount) err-insufficient-funds)
    
    ;; Transfer funds
    (try! (as-contract (stx-transfer? payout-amount tx-sender (get recipient payout-data))))
    
    ;; Update payout record
    (map-set payouts payout-id (merge payout-data {
      claimed: true,
      claimed-at: stacks-block-height
    }))
    
    ;; Update crew total received
    (match (map-get? restoration-crews tx-sender)
      crew-data
        (map-set restoration-crews tx-sender (merge crew-data {
          total-received: (+ (get total-received crew-data) payout-amount)
        }))
      false
    )
    
    ;; Update fund balance and counters
    (var-set fund-balance (- (var-get fund-balance) payout-amount))
    (var-set total-payouts-claimed (+ (var-get total-payouts-claimed) u1))
    
    (ok payout-amount)
  )
)

;; Read-only Functions

;; Get fund balance
(define-read-only (get-fund-balance)
  (ok (var-get fund-balance))
)

;; Get crew details
(define-read-only (get-crew-info (crew principal))
  (map-get? restoration-crews crew)
)

;; Get payout details
(define-read-only (get-payout-info (payout-id uint))
  (map-get? payouts payout-id)
)

;; Get contributor details
(define-read-only (get-contributor-info (contributor principal))
  (map-get? contributors contributor)
)

;; Get crew payout history for location
(define-read-only (get-crew-location-history (crew principal) (location-id uint))
  (map-get? crew-payout-history { crew: crew, location-id: location-id })
)

;; Get location fund statistics
(define-read-only (get-location-stats (location-id uint))
  (map-get? location-fund-stats location-id)
)

;; Get total statistics
(define-read-only (get-fund-stats)
  (ok {
    balance: (var-get fund-balance),
    total-contributions: (var-get total-contributions),
    total-payouts-issued: (var-get total-payouts-issued),
    total-payouts-claimed: (var-get total-payouts-claimed),
    registered-crews: (var-get registered-crews-count)
  })
)

;; Private Functions

;; Determine payout amount based on severity
(define-private (determine-payout-amount (severity (string-ascii 20)))
  (if (is-eq severity "critical")
    payout-tier-critical
    (if (is-eq severity "high")
      payout-tier-high
      payout-tier-moderate
    )
  )
)

;; Update location statistics
(define-private (update-location-stats (location-id uint) (amount uint))
  (match (map-get? location-fund-stats location-id)
    stats
      (begin
        (map-set location-fund-stats location-id {
          total-payouts: (+ (get total-payouts stats) u1),
          total-amount: (+ (get total-amount stats) amount),
          last-payout: stacks-block-height
        })
        true
      )
    (begin
      (map-set location-fund-stats location-id {
        total-payouts: u1,
        total-amount: amount,
        last-payout: stacks-block-height
      })
      true
    )
  )
)

