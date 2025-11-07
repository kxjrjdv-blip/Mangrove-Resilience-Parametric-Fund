;; title: storm-surge-oracle
;; version: 1.0.0
;; summary: Oracle contract for tracking storm surge height, wave energy, and wind fields near mangrove stands
;; description: This contract monitors and records meteorological and oceanographic data to trigger parametric insurance payouts

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-oracle (err u101))
(define-constant err-invalid-data (err u102))
(define-constant err-measurement-not-found (err u103))
(define-constant err-location-not-found (err u104))
(define-constant err-already-authorized (err u105))
(define-constant err-not-authorized (err u106))

;; Threshold constants (in centimeters for surge, km/h for wind, joules/m^2 for wave energy)
(define-constant surge-critical-threshold u200)  ;; 2 meters
(define-constant surge-warning-threshold u100)    ;; 1 meter
(define-constant wind-critical-threshold u120)    ;; 120 km/h
(define-constant wave-energy-critical u500000)    ;; High wave energy threshold

;; Data Variables
(define-data-var total-measurements uint u0)
(define-data-var last-measurement-id uint u0)
(define-data-var oracle-count uint u0)

;; Data Maps

;; Authorized oracle operators who can submit data
(define-map authorized-oracles
  principal
  {
    authorized: bool,
    total-submissions: uint,
    last-submission-block: uint
  }
)

;; Monitoring locations (mangrove stands)
(define-map monitoring-locations
  uint ;; location-id
  {
    name: (string-ascii 100),
    latitude: int,
    longitude: int,
    active: bool,
    registered-at: uint
  }
)

;; Storm surge measurements
(define-map surge-measurements
  uint ;; measurement-id
  {
    location-id: uint,
    surge-height: uint,      ;; in centimeters
    wave-energy: uint,       ;; in joules per square meter
    wind-speed: uint,        ;; in km/h
    latitude: int,
    longitude: int,
    measured-at: uint,
    oracle: principal,
    critical-event: bool
  }
)

;; Location-based measurement history (stores last 10 measurement IDs per location)
(define-map location-measurement-history
  { location-id: uint, index: uint }
  uint ;; measurement-id
)

;; Critical event flags per location
(define-map location-critical-status
  uint ;; location-id
  {
    is-critical: bool,
    last-critical-measurement: uint,
    critical-count: uint,
    last-checked: uint
  }
)

;; Public Functions

;; Initialize and authorize oracle operator
(define-public (authorize-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? authorized-oracles oracle)) err-already-authorized)
    (map-set authorized-oracles oracle {
      authorized: true,
      total-submissions: u0,
      last-submission-block: u0
    })
    (var-set oracle-count (+ (var-get oracle-count) u1))
    (ok true)
  )
)

;; Revoke oracle authorization
(define-public (revoke-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (map-get? authorized-oracles oracle)) err-not-authorized)
    (map-delete authorized-oracles oracle)
    (var-set oracle-count (- (var-get oracle-count) u1))
    (ok true)
  )
)

;; Register a new monitoring location
(define-public (register-location (location-id uint) (name (string-ascii 100)) (lat int) (lon int))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? monitoring-locations location-id)) err-invalid-data)
    (map-set monitoring-locations location-id {
      name: name,
      latitude: lat,
      longitude: lon,
      active: true,
      registered-at: stacks-block-height
    })
    (map-set location-critical-status location-id {
      is-critical: false,
      last-critical-measurement: u0,
      critical-count: u0,
      last-checked: stacks-block-height
    })
    (ok location-id)
  )
)

;; Submit storm surge measurement data
(define-public (report-surge-data 
  (location-id uint)
  (surge-height uint)
  (wave-energy uint)
  (wind-speed uint)
  (lat int)
  (lon int)
)
  (let
    (
      (measurement-id (+ (var-get last-measurement-id) u1))
      (oracle-data (unwrap! (map-get? authorized-oracles tx-sender) err-invalid-oracle))
      (is-critical (or 
        (>= surge-height surge-critical-threshold)
        (>= wind-speed wind-critical-threshold)
        (>= wave-energy wave-energy-critical)
      ))
    )
    ;; Verify oracle is authorized
    (asserts! (get authorized oracle-data) err-invalid-oracle)
    
    ;; Verify location exists
    (asserts! (is-some (map-get? monitoring-locations location-id)) err-location-not-found)
    
    ;; Store measurement
    (map-set surge-measurements measurement-id {
      location-id: location-id,
      surge-height: surge-height,
      wave-energy: wave-energy,
      wind-speed: wind-speed,
      latitude: lat,
      longitude: lon,
      measured-at: stacks-block-height,
      oracle: tx-sender,
      critical-event: is-critical
    })
    
    ;; Update location history
    (map-set location-measurement-history 
      { location-id: location-id, index: (mod measurement-id u10) }
      measurement-id
    )
    
    ;; Update critical status if needed
    (if is-critical
      (update-critical-status location-id measurement-id)
      true
    )
    
    ;; Update oracle stats
    (map-set authorized-oracles tx-sender {
      authorized: true,
      total-submissions: (+ (get total-submissions oracle-data) u1),
      last-submission-block: stacks-block-height
    })
    
    ;; Update counters
    (var-set last-measurement-id measurement-id)
    (var-set total-measurements (+ (var-get total-measurements) u1))
    
    (ok measurement-id)
  )
)

;; Read-only Functions

;; Get measurement details
(define-read-only (get-measurement (measurement-id uint))
  (map-get? surge-measurements measurement-id)
)

;; Get location details
(define-read-only (get-location (location-id uint))
  (map-get? monitoring-locations location-id)
)

;; Check if location is in critical status
(define-read-only (get-critical-status (location-id uint))
  (map-get? location-critical-status location-id)
)

;; Check if oracle is authorized
(define-read-only (is-oracle-authorized (oracle principal))
  (match (map-get? authorized-oracles oracle)
    oracle-data (ok (get authorized oracle-data))
    (ok false)
  )
)

;; Get oracle statistics
(define-read-only (get-oracle-stats (oracle principal))
  (map-get? authorized-oracles oracle)
)

;; Get total measurements count
(define-read-only (get-total-measurements)
  (ok (var-get total-measurements))
)

;; Get total oracle count
(define-read-only (get-oracle-count)
  (ok (var-get oracle-count))
)

;; Check if measurement exceeds thresholds
(define-read-only (is-critical-measurement (measurement-id uint))
  (match (map-get? surge-measurements measurement-id)
    measurement (ok (get critical-event measurement))
    err-measurement-not-found
  )
)

;; Get location measurement from history
(define-read-only (get-location-measurement (location-id uint) (index uint))
  (map-get? location-measurement-history { location-id: location-id, index: index })
)

;; Private Functions

;; Update critical status for a location
(define-private (update-critical-status (location-id uint) (measurement-id uint))
  (match (map-get? location-critical-status location-id)
    status
      (begin
        (map-set location-critical-status location-id {
          is-critical: true,
          last-critical-measurement: measurement-id,
          critical-count: (+ (get critical-count status) u1),
          last-checked: stacks-block-height
        })
        true
      )
    false
  )
)

