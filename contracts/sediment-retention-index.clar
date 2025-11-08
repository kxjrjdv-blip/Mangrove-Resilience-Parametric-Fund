;; title: sediment-retention-index
;; version: 1.0.0
;; summary: Quantify erosion risk via turbidity, SSC (Suspended Sediment Concentration), and shoreline retreat metrics
;; description: This contract tracks sediment stability indicators and erosion patterns to trigger restoration payouts

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-surveyor (err u201))
(define-constant err-invalid-data (err u202))
(define-constant err-reading-not-found (err u203))
(define-constant err-site-not-found (err u204))
(define-constant err-already-authorized (err u205))
(define-constant err-not-authorized (err u206))
(define-constant err-invalid-index-value (err u207))

;; Threshold constants for erosion risk levels
(define-constant ssc-critical-threshold u5000)      ;; mg/L - critical suspended sediment
(define-constant ssc-warning-threshold u2000)       ;; mg/L - warning level
(define-constant turbidity-critical u100)           ;; NTU - critical turbidity
(define-constant turbidity-warning u50)             ;; NTU - warning turbidity
(define-constant retreat-critical u500)             ;; cm - 5 meters of shoreline retreat
(define-constant retention-index-critical u30)      ;; Index below 30 indicates critical erosion

;; Data Variables
(define-data-var total-readings uint u0)
(define-data-var last-reading-id uint u0)
(define-data-var surveyor-count uint u0)
(define-data-var total-sites uint u0)

;; Data Maps

;; Authorized surveyors who can submit sediment data
(define-map authorized-surveyors
  principal
  {
    authorized: bool,
    total-submissions: uint,
    specialization: (string-ascii 50),
    last-submission-block: uint
  }
)

;; Monitoring sites (coastal mangrove areas)
(define-map monitoring-sites
  uint ;; site-id
  {
    name: (string-ascii 100),
    latitude: int,
    longitude: int,
    baseline-ssc: uint,
    baseline-turbidity: uint,
    active: bool,
    registered-at: uint
  }
)

;; Sediment and erosion readings
(define-map sediment-readings
  uint ;; reading-id
  {
    site-id: uint,
    ssc-level: uint,              ;; Suspended Sediment Concentration in mg/L
    turbidity: uint,              ;; Water turbidity in NTU
    shoreline-retreat: uint,      ;; Retreat distance in cm
    retention-index: uint,        ;; Calculated retention index (0-100)
    measured-at: uint,
    surveyor: principal,
    critical-erosion: bool
  }
)

;; Site-based reading history (stores last 10 reading IDs per site)
(define-map site-reading-history
  { site-id: uint, index: uint }
  uint ;; reading-id
)

;; Site erosion risk status
(define-map site-erosion-status
  uint ;; site-id
  {
    risk-level: (string-ascii 20),  ;; "low", "moderate", "high", "critical"
    last-critical-reading: uint,
    critical-events: uint,
    avg-retention-index: uint,
    last-assessed: uint
  }
)

;; Erosion trend tracking per site
(define-map erosion-trends
  uint ;; site-id
  {
    trend: (string-ascii 20),  ;; "improving", "stable", "worsening"
    change-rate: int,          ;; Rate of change (positive = improving, negative = worsening)
    last-updated: uint
  }
)

;; Public Functions

;; Authorize a surveyor
(define-public (authorize-surveyor (surveyor principal) (specialization (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? authorized-surveyors surveyor)) err-already-authorized)
    (map-set authorized-surveyors surveyor {
      authorized: true,
      total-submissions: u0,
      specialization: specialization,
      last-submission-block: u0
    })
    (var-set surveyor-count (+ (var-get surveyor-count) u1))
    (ok true)
  )
)

;; Revoke surveyor authorization
(define-public (revoke-surveyor (surveyor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (map-get? authorized-surveyors surveyor)) err-not-authorized)
    (map-delete authorized-surveyors surveyor)
    (var-set surveyor-count (- (var-get surveyor-count) u1))
    (ok true)
  )
)

;; Register a new monitoring site
(define-public (register-site 
  (site-id uint)
  (name (string-ascii 100))
  (lat int)
  (lon int)
  (baseline-ssc uint)
  (baseline-turbidity uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? monitoring-sites site-id)) err-invalid-data)
    (map-set monitoring-sites site-id {
      name: name,
      latitude: lat,
      longitude: lon,
      baseline-ssc: baseline-ssc,
      baseline-turbidity: baseline-turbidity,
      active: true,
      registered-at: stacks-block-height
    })
    (map-set site-erosion-status site-id {
      risk-level: "low",
      last-critical-reading: u0,
      critical-events: u0,
      avg-retention-index: u100,
      last-assessed: stacks-block-height
    })
    (map-set erosion-trends site-id {
      trend: "stable",
      change-rate: 0,
      last-updated: stacks-block-height
    })
    (var-set total-sites (+ (var-get total-sites) u1))
    (ok site-id)
  )
)

;; Submit sediment and erosion data
(define-public (report-sediment-data
  (site-id uint)
  (ssc-level uint)
  (turbidity uint)
  (shoreline-retreat uint)
)
  (let
    (
      (reading-id (+ (var-get last-reading-id) u1))
      (surveyor-data (unwrap! (map-get? authorized-surveyors tx-sender) err-invalid-surveyor))
      (retention-index (calculate-retention-index ssc-level turbidity shoreline-retreat))
      (is-critical (or
        (>= ssc-level ssc-critical-threshold)
        (>= turbidity turbidity-critical)
        (>= shoreline-retreat retreat-critical)
        (<= retention-index retention-index-critical)
      ))
    )
    ;; Verify surveyor is authorized
    (asserts! (get authorized surveyor-data) err-invalid-surveyor)
    
    ;; Verify site exists
    (asserts! (is-some (map-get? monitoring-sites site-id)) err-site-not-found)
    
    ;; Validate retention index
    (asserts! (<= retention-index u100) err-invalid-index-value)
    
    ;; Store reading
    (map-set sediment-readings reading-id {
      site-id: site-id,
      ssc-level: ssc-level,
      turbidity: turbidity,
      shoreline-retreat: shoreline-retreat,
      retention-index: retention-index,
      measured-at: stacks-block-height,
      surveyor: tx-sender,
      critical-erosion: is-critical
    })
    
    ;; Update site history
    (map-set site-reading-history
      { site-id: site-id, index: (mod reading-id u10) }
      reading-id
    )
    
    ;; Update erosion status if critical
    (if is-critical
      (update-erosion-status site-id reading-id retention-index)
      (update-erosion-status site-id reading-id retention-index)
    )
    
    ;; Update surveyor stats
    (map-set authorized-surveyors tx-sender {
      authorized: true,
      total-submissions: (+ (get total-submissions surveyor-data) u1),
      specialization: (get specialization surveyor-data),
      last-submission-block: stacks-block-height
    })
    
    ;; Update counters
    (var-set last-reading-id reading-id)
    (var-set total-readings (+ (var-get total-readings) u1))
    
    (ok reading-id)
  )
)

;; Read-only Functions

;; Get reading details
(define-read-only (get-reading (reading-id uint))
  (map-get? sediment-readings reading-id)
)

;; Get site details
(define-read-only (get-site (site-id uint))
  (map-get? monitoring-sites site-id)
)

;; Get site erosion status
(define-read-only (get-erosion-status (site-id uint))
  (map-get? site-erosion-status site-id)
)

;; Get erosion trend for site
(define-read-only (get-erosion-trend (site-id uint))
  (map-get? erosion-trends site-id)
)

;; Check if surveyor is authorized
(define-read-only (is-surveyor-authorized (surveyor principal))
  (match (map-get? authorized-surveyors surveyor)
    surveyor-data (ok (get authorized surveyor-data))
    (ok false)
  )
)

;; Get surveyor statistics
(define-read-only (get-surveyor-stats (surveyor principal))
  (map-get? authorized-surveyors surveyor)
)

;; Get total readings count
(define-read-only (get-total-readings)
  (ok (var-get total-readings))
)

;; Get total sites count
(define-read-only (get-total-sites)
  (ok (var-get total-sites))
)

;; Check if reading indicates critical erosion
(define-read-only (is-critical-reading (reading-id uint))
  (match (map-get? sediment-readings reading-id)
    reading (ok (get critical-erosion reading))
    err-reading-not-found
  )
)

;; Get site reading from history
(define-read-only (get-site-reading (site-id uint) (index uint))
  (map-get? site-reading-history { site-id: site-id, index: index })
)

;; Private Functions

;; Calculate retention index based on measurements (0-100 scale)
(define-private (calculate-retention-index (ssc uint) (turb uint) (retreat uint))
  (let
    (
      (ssc-score (if (>= ssc ssc-critical-threshold) u0 
                     (if (>= ssc ssc-warning-threshold) u40 u100)))
      (turb-score (if (>= turb turbidity-critical) u0
                      (if (>= turb turbidity-warning) u40 u100)))
      (retreat-score (if (>= retreat retreat-critical) u0
                         (if (>= retreat u200) u40 u100)))
      (total-score (+ (+ ssc-score turb-score) retreat-score))
    )
    (/ total-score u3)  ;; Average of three scores
  )
)

;; Update erosion status for a site
(define-private (update-erosion-status (site-id uint) (reading-id uint) (retention-index uint))
  (match (map-get? site-erosion-status site-id)
    status
      (let
        (
          (new-risk-level (determine-risk-level retention-index))
          (is-critical (is-eq new-risk-level "critical"))
        )
        (map-set site-erosion-status site-id {
          risk-level: new-risk-level,
          last-critical-reading: (if is-critical reading-id (get last-critical-reading status)),
          critical-events: (if is-critical (+ (get critical-events status) u1) (get critical-events status)),
          avg-retention-index: (/ (+ retention-index (get avg-retention-index status)) u2),
          last-assessed: stacks-block-height
        })
        true
      )
    false
  )
)

;; Determine risk level based on retention index
(define-private (determine-risk-level (retention-index uint))
  (if (<= retention-index u30)
    "critical"
    (if (<= retention-index u50)
      "high"
      (if (<= retention-index u70)
        "moderate"
        "low"
      )
    )
  )
)

