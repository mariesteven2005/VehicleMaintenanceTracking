;; VehicleMaintenanceTracking - maintenance-scheduler.clar
;; Comprehensive vehicle maintenance scheduling and fleet management system
;; Handles automated scheduling, service tracking, compliance monitoring, and fleet coordination

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-vehicle-exists (err u104))
(define-constant err-vehicle-not-found (err u105))
(define-constant err-service-exists (err u106))
(define-constant err-service-not-found (err u107))
(define-constant err-provider-exists (err u108))
(define-constant err-provider-not-found (err u109))
(define-constant err-maintenance-overdue (err u110))
(define-constant err-insufficient-balance (err u111))
(define-constant err-invalid-date (err u112))
(define-constant err-schedule-conflict (err u113))
(define-constant err-parts-unavailable (err u114))
(define-constant err-invalid-warranty (err u115))

;; Data Variables
(define-data-var next-vehicle-id uint u1)
(define-data-var next-service-id uint u1)
(define-data-var next-provider-id uint u1)
(define-data-var next-schedule-id uint u1)
(define-data-var platform-fee-rate uint u250) ;; 2.5% in basis points
(define-data-var emergency-threshold uint u7200) ;; 2 hours in blocks

;; Vehicle Registry
(define-map vehicles
  { vehicle-id: uint }
  {
    owner: principal,
    vin: (string-ascii 17),
    make: (string-ascii 50),
    model: (string-ascii 50),
    year: uint,
    mileage: uint,
    engine-type: (string-ascii 30),
    last-service-block: uint,
    next-service-due: uint,
    compliance-status: (string-ascii 20),
    warranty-expiry: uint,
    is-active: bool,
    created-at: uint
  }
)

;; Service Provider Registry
(define-map service-providers
  { provider-id: uint }
  {
    owner: principal,
    business-name: (string-ascii 100),
    license-number: (string-ascii 50),
    specializations: (string-ascii 200),
    location: (string-ascii 100),
    rating: uint,
    total-services: uint,
    certification-level: (string-ascii 30),
    is-verified: bool,
    is-active: bool,
    created-at: uint
  }
)

;; Service Records
(define-map service-records
  { service-id: uint }
  {
    vehicle-id: uint,
    provider-id: uint,
    service-type: (string-ascii 50),
    description: (string-ascii 500),
    parts-used: (string-ascii 300),
    labor-cost: uint,
    parts-cost: uint,
    total-cost: uint,
    service-date: uint,
    warranty-period: uint,
    odometer-reading: uint,
    is-emergency: bool,
    compliance-related: bool,
    quality-rating: uint,
    created-at: uint
  }
)

;; Maintenance Schedules
(define-map maintenance-schedules
  { schedule-id: uint }
  {
    vehicle-id: uint,
    service-type: (string-ascii 50),
    interval-miles: uint,
    interval-months: uint,
    last-performed: uint,
    next-due-date: uint,
    next-due-mileage: uint,
    priority-level: (string-ascii 20),
    estimated-cost: uint,
    preferred-provider: (optional uint),
    is-active: bool,
    created-at: uint
  }
)

;; Fleet Management
(define-map fleet-operators
  { operator: principal }
  {
    company-name: (string-ascii 100),
    fleet-size: uint,
    total-vehicles: uint,
    compliance-score: uint,
    monthly-budget: uint,
    preferred-providers: (list 10 uint),
    is-verified: bool,
    created-at: uint
  }
)

;; Parts Inventory
(define-map parts-catalog
  { part-id: (string-ascii 50) }
  {
    part-name: (string-ascii 100),
    manufacturer: (string-ascii 50),
    compatible-vehicles: (string-ascii 200),
    current-stock: uint,
    unit-price: uint,
    supplier-id: uint,
    warranty-months: uint,
    is-critical: bool,
    last-updated: uint
  }
)

;; Compliance Requirements
(define-map compliance-requirements
  { requirement-id: (string-ascii 30) }
  {
    vehicle-type: (string-ascii 50),
    jurisdiction: (string-ascii 50),
    requirement-name: (string-ascii 100),
    frequency-months: uint,
    penalty-amount: uint,
    grace-period-days: uint,
    is-mandatory: bool,
    effective-date: uint
  }
)

;; Emergency Alerts
(define-map emergency-alerts
  { alert-id: uint }
  {
    vehicle-id: uint,
    alert-type: (string-ascii 50),
    severity-level: (string-ascii 20),
    description: (string-ascii 300),
    estimated-repair-cost: uint,
    safety-critical: bool,
    recommended-action: (string-ascii 200),
    alert-timestamp: uint,
    is-resolved: bool
  }
)

;; Vehicle lookup by owner
(define-map owner-vehicles
  { owner: principal }
  { vehicle-ids: (list 50 uint) }
)

;; Provider service history
(define-map provider-services
  { provider-id: uint }
  { service-ids: (list 200 uint) }
)

;; Public Functions

;; Vehicle Management
(define-public (register-vehicle (vin (string-ascii 17)) (make (string-ascii 50)) (model (string-ascii 50)) (year uint) (mileage uint) (engine-type (string-ascii 30)))
  (let (
    (vehicle-id (var-get next-vehicle-id))
    (current-block block-height)
  )
    (asserts! (> (len vin) u0) err-invalid-input)
    (asserts! (> (len make) u0) err-invalid-input)
    (asserts! (> (len model) u0) err-invalid-input)
    (asserts! (> year u1900) err-invalid-input)
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      {
        owner: tx-sender,
        vin: vin,
        make: make,
        model: model,
        year: year,
        mileage: mileage,
        engine-type: engine-type,
        last-service-block: current-block,
        next-service-due: (+ current-block u4320), ;; ~30 days
        compliance-status: "compliant",
        warranty-expiry: (+ current-block u52560), ;; ~1 year
        is-active: true,
        created-at: current-block
      }
    )
    
    ;; Update owner's vehicle list
    (let ((current-vehicles (default-to { vehicle-ids: (list) } (map-get? owner-vehicles { owner: tx-sender }))))
      (map-set owner-vehicles
        { owner: tx-sender }
        { vehicle-ids: (unwrap! (as-max-len? (append (get vehicle-ids current-vehicles) vehicle-id) u50) err-invalid-input) }
      )
    )
    
    (var-set next-vehicle-id (+ vehicle-id u1))
    (ok vehicle-id)
  )
)

(define-public (register-service-provider (business-name (string-ascii 100)) (license-number (string-ascii 50)) (specializations (string-ascii 200)) (location (string-ascii 100)) (certification-level (string-ascii 30)))
  (let (
    (provider-id (var-get next-provider-id))
    (current-block block-height)
  )
    (asserts! (> (len business-name) u0) err-invalid-input)
    (asserts! (> (len license-number) u0) err-invalid-input)
    
    (map-set service-providers
      { provider-id: provider-id }
      {
        owner: tx-sender,
        business-name: business-name,
        license-number: license-number,
        specializations: specializations,
        location: location,
        rating: u500, ;; 5.0 out of 10 initial rating
        total-services: u0,
        certification-level: certification-level,
        is-verified: false,
        is-active: true,
        created-at: current-block
      }
    )
    
    (var-set next-provider-id (+ provider-id u1))
    (ok provider-id)
  )
)

(define-public (schedule-maintenance (vehicle-id uint) (service-type (string-ascii 50)) (interval-miles uint) (interval-months uint) (priority-level (string-ascii 20)) (estimated-cost uint))
  (let (
    (schedule-id (var-get next-schedule-id))
    (current-block block-height)
    (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
    (blocks-per-month u4320) ;; ~30 days
  )
    (asserts! (is-eq (get owner vehicle) tx-sender) err-unauthorized)
    (asserts! (> (len service-type) u0) err-invalid-input)
    
    (let (
      (next-due-date (+ current-block (* interval-months blocks-per-month)))
      (next-due-mileage (+ (get mileage vehicle) interval-miles))
    )
      (map-set maintenance-schedules
        { schedule-id: schedule-id }
        {
          vehicle-id: vehicle-id,
          service-type: service-type,
          interval-miles: interval-miles,
          interval-months: interval-months,
          last-performed: current-block,
          next-due-date: next-due-date,
          next-due-mileage: next-due-mileage,
          priority-level: priority-level,
          estimated-cost: estimated-cost,
          preferred-provider: none,
          is-active: true,
          created-at: current-block
        }
      )
      
      (var-set next-schedule-id (+ schedule-id u1))
      (ok schedule-id)
    )
  )
)

(define-public (record-service (vehicle-id uint) (provider-id uint) (service-type (string-ascii 50)) (description (string-ascii 500)) (parts-used (string-ascii 300)) (labor-cost uint) (parts-cost uint) (odometer-reading uint) (is-emergency bool))
  (let (
    (service-id (var-get next-service-id))
    (current-block block-height)
    (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
    (provider (unwrap! (map-get? service-providers { provider-id: provider-id }) err-provider-not-found))
    (total-cost (+ labor-cost parts-cost))
  )
    (asserts! (get is-active provider) err-provider-not-found)
    (asserts! (> (len service-type) u0) err-invalid-input)
    
    ;; Record the service
    (map-set service-records
      { service-id: service-id }
      {
        vehicle-id: vehicle-id,
        provider-id: provider-id,
        service-type: service-type,
        description: description,
        parts-used: parts-used,
        labor-cost: labor-cost,
        parts-cost: parts-cost,
        total-cost: total-cost,
        service-date: current-block,
        warranty-period: u26280, ;; ~6 months default
        odometer-reading: odometer-reading,
        is-emergency: is-emergency,
        compliance-related: false,
        quality-rating: u0,
        created-at: current-block
      }
    )
    
    ;; Update vehicle's last service and mileage
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle {
        last-service-block: current-block,
        mileage: odometer-reading,
        next-service-due: (+ current-block u8640) ;; ~60 days
      })
    )
    
    ;; Update provider's service count
    (map-set service-providers
      { provider-id: provider-id }
      (merge provider {
        total-services: (+ (get total-services provider) u1)
      })
    )
    
    ;; Update provider service history
    (let ((current-services (default-to { service-ids: (list) } (map-get? provider-services { provider-id: provider-id }))))
      (map-set provider-services
        { provider-id: provider-id }
        { service-ids: (unwrap! (as-max-len? (append (get service-ids current-services) service-id) u200) err-invalid-input) }
      )
    )
    
    (var-set next-service-id (+ service-id u1))
    (ok service-id)
  )
)

(define-public (create-emergency-alert (vehicle-id uint) (alert-type (string-ascii 50)) (severity-level (string-ascii 20)) (description (string-ascii 300)) (estimated-repair-cost uint) (safety-critical bool) (recommended-action (string-ascii 200)))
  (let (
    (alert-id (var-get next-service-id)) ;; Reusing service-id counter
    (current-block block-height)
    (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
  )
    (asserts! (is-eq (get owner vehicle) tx-sender) err-unauthorized)
    (asserts! (> (len alert-type) u0) err-invalid-input)
    
    (map-set emergency-alerts
      { alert-id: alert-id }
      {
        vehicle-id: vehicle-id,
        alert-type: alert-type,
        severity-level: severity-level,
        description: description,
        estimated-repair-cost: estimated-repair-cost,
        safety-critical: safety-critical,
        recommended-action: recommended-action,
        alert-timestamp: current-block,
        is-resolved: false
      }
    )
    
    (var-set next-service-id (+ alert-id u1))
    (ok alert-id)
  )
)

(define-public (register-fleet-operator (company-name (string-ascii 100)) (monthly-budget uint))
  (let ((current-block block-height))
    (asserts! (> (len company-name) u0) err-invalid-input)
    
    (map-set fleet-operators
      { operator: tx-sender }
      {
        company-name: company-name,
        fleet-size: u0,
        total-vehicles: u0,
        compliance-score: u100,
        monthly-budget: monthly-budget,
        preferred-providers: (list),
        is-verified: false,
        created-at: current-block
      }
    )
    (ok true)
  )
)

(define-public (update-parts-inventory (part-id (string-ascii 50)) (part-name (string-ascii 100)) (manufacturer (string-ascii 50)) (compatible-vehicles (string-ascii 200)) (current-stock uint) (unit-price uint) (supplier-id uint) (warranty-months uint) (is-critical bool))
  (let ((current-block block-height))
    (asserts! (> (len part-id) u0) err-invalid-input)
    (asserts! (> (len part-name) u0) err-invalid-input)
    
    (map-set parts-catalog
      { part-id: part-id }
      {
        part-name: part-name,
        manufacturer: manufacturer,
        compatible-vehicles: compatible-vehicles,
        current-stock: current-stock,
        unit-price: unit-price,
        supplier-id: supplier-id,
        warranty-months: warranty-months,
        is-critical: is-critical,
        last-updated: current-block
      }
    )
    (ok true)
  )
)

(define-public (verify-provider (provider-id uint))
  (let ((provider (unwrap! (map-get? service-providers { provider-id: provider-id }) err-provider-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set service-providers
      { provider-id: provider-id }
      (merge provider { is-verified: true })
    )
    (ok true)
  )
)

(define-public (rate-service (service-id uint) (quality-rating uint))
  (let (
    (service (unwrap! (map-get? service-records { service-id: service-id }) err-service-not-found))
    (vehicle (unwrap! (map-get? vehicles { vehicle-id: (get vehicle-id service) }) err-vehicle-not-found))
  )
    (asserts! (is-eq (get owner vehicle) tx-sender) err-unauthorized)
    (asserts! (<= quality-rating u10) err-invalid-input)
    
    (map-set service-records
      { service-id: service-id }
      (merge service { quality-rating: quality-rating })
    )
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-vehicle (vehicle-id uint))
  (map-get? vehicles { vehicle-id: vehicle-id })
)

(define-read-only (get-service-provider (provider-id uint))
  (map-get? service-providers { provider-id: provider-id })
)

(define-read-only (get-service-record (service-id uint))
  (map-get? service-records { service-id: service-id })
)

(define-read-only (get-maintenance-schedule (schedule-id uint))
  (map-get? maintenance-schedules { schedule-id: schedule-id })
)

(define-read-only (get-owner-vehicles (owner principal))
  (map-get? owner-vehicles { owner: owner })
)

(define-read-only (get-provider-services (provider-id uint))
  (map-get? provider-services { provider-id: provider-id })
)

(define-read-only (get-fleet-operator (operator principal))
  (map-get? fleet-operators { operator: operator })
)

(define-read-only (get-parts-info (part-id (string-ascii 50)))
  (map-get? parts-catalog { part-id: part-id })
)

(define-read-only (get-emergency-alert (alert-id uint))
  (map-get? emergency-alerts { alert-id: alert-id })
)

(define-read-only (get-compliance-requirement (requirement-id (string-ascii 30)))
  (map-get? compliance-requirements { requirement-id: requirement-id })
)

(define-read-only (get-platform-stats)
  (ok {
    total-vehicles: (- (var-get next-vehicle-id) u1),
    total-providers: (- (var-get next-provider-id) u1),
    total-services: (- (var-get next-service-id) u1),
    total-schedules: (- (var-get next-schedule-id) u1),
    platform-fee-rate: (var-get platform-fee-rate)
  })
)

(define-read-only (check-maintenance-due (vehicle-id uint))
  (let (
    (vehicle (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
    (current-block block-height)
  )
    (ok {
      vehicle-id: vehicle-id,
      is-due: (>= current-block (get next-service-due vehicle)),
      blocks-overdue: (if (>= current-block (get next-service-due vehicle))
                        (- current-block (get next-service-due vehicle))
                        u0),
      next-due: (get next-service-due vehicle),
      compliance-status: (get compliance-status vehicle)
    })
  )
)

;; Helper functions
(define-private (is-vehicle-owner (vehicle-id uint) (caller principal))
  (match (map-get? vehicles { vehicle-id: vehicle-id })
    vehicle (is-eq (get owner vehicle) caller)
    false
  )
)

(define-private (calculate-service-cost (labor-cost uint) (parts-cost uint))
  (let (
    (subtotal (+ labor-cost parts-cost))
    (platform-fee (/ (* subtotal (var-get platform-fee-rate)) u10000))
  )
    (+ subtotal platform-fee)
  )
)

(define-private (update-compliance-score (operator principal) (score-change int))
  (match (map-get? fleet-operators { operator: operator })
    fleet-op (let ((current-score (get compliance-score fleet-op)))
               (map-set fleet-operators
                 { operator: operator }
                 (merge fleet-op {
                   compliance-score: (if (> score-change 0)
                                       (min (+ current-score (to-uint score-change)) u100)
                                       (if (< score-change 0)
                                         (if (> current-score (to-uint (- score-change)))
                                           (- current-score (to-uint (- score-change)))
                                           u0)
                                         current-score))
                 })
               ))
    false
  )
)