;; Capacity Planning Optimizer Smart Contract
;; Optimizes manufacturing capacity planning and resource allocation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-insufficient-capacity (err u104))

;; Data Variables
(define-data-var resource-id-nonce uint u0)
(define-data-var schedule-id-nonce uint u0)
(define-data-var bottleneck-id-nonce uint u0)
(define-data-var total-capacity uint u0)

;; Data Maps

;; Production Resources
(define-map production-resources
  { resource-id: uint }
  {
    name: (string-ascii 64),
    type: (string-ascii 32),
    capacity: uint,
    current-utilization: uint,
    efficiency-rating: uint,
    maintenance-schedule: uint,
    status: (string-ascii 32),
    location: (string-ascii 64),
    operator-required: bool,
    cost-per-hour: uint,
    created-at: uint
  }
)

;; Production Schedules
(define-map production-schedules
  { schedule-id: uint }
  {
    product-id: (string-ascii 64),
    quantity: uint,
    start-time: uint,
    end-time: uint,
    priority: uint,
    resource-allocations: (list 10 { resource-id: uint, allocated-capacity: uint }),
    status: (string-ascii 32),
    estimated-completion: uint,
    actual-completion: uint,
    efficiency-score: uint
  }
)

;; Resource Utilization Tracking
(define-map resource-utilization
  { resource-id: uint, date: uint }
  {
    planned-hours: uint,
    actual-hours: uint,
    productive-hours: uint,
    downtime-hours: uint,
    utilization-rate: uint,
    efficiency-score: uint,
    output-quantity: uint,
    quality-score: uint
  }
)

;; Bottleneck Analysis
(define-map bottlenecks
  { bottleneck-id: uint }
  {
    resource-id: uint,
    identified-at: uint,
    severity: uint,
    impact-duration: uint,
    affected-schedules: (list 20 uint),
    resolution-strategy: (string-ascii 128),
    status: (string-ascii 32),
    resolved-at: uint,
    prevention-measures: (string-ascii 256)
  }
)

;; Capacity Forecasting
(define-map capacity-forecasts
  { forecast-id: uint }
  {
    period-start: uint,
    period-end: uint,
    demand-forecast: uint,
    available-capacity: uint,
    capacity-gap: uint,
    recommended-actions: (string-ascii 256),
    confidence-level: uint,
    created-at: uint
  }
)

;; Performance Metrics
(define-map performance-metrics
  { metric-id: uint }
  {
    period: uint,
    overall-efficiency: uint,
    capacity-utilization: uint,
    schedule-adherence: uint,
    throughput: uint,
    quality-rate: uint,
    cost-efficiency: uint,
    bottleneck-count: uint,
    improvement-areas: (string-ascii 256)
  }
)

;; Helper Functions

;; Generate next resource ID
(define-private (get-next-resource-id)
  (let ((current-id (var-get resource-id-nonce)))
    (var-set resource-id-nonce (+ current-id u1))
    current-id
  )
)

;; Generate next schedule ID
(define-private (get-next-schedule-id)
  (let ((current-id (var-get schedule-id-nonce)))
    (var-set schedule-id-nonce (+ current-id u1))
    current-id
  )
)

;; Generate next bottleneck ID
(define-private (get-next-bottleneck-id)
  (let ((current-id (var-get bottleneck-id-nonce)))
    (var-set bottleneck-id-nonce (+ current-id u1))
    current-id
  )
)

;; Calculate utilization rate
(define-private (calculate-utilization-rate (actual-hours uint) (available-hours uint))
  (if (> available-hours u0)
    (/ (* actual-hours u100) available-hours)
    u0
  )
)

;; Calculate efficiency score
(define-private (calculate-efficiency-score (productive-hours uint) (total-hours uint) (quality-score uint))
  (if (> total-hours u0)
    (let ((productivity-ratio (/ (* productive-hours u100) total-hours)))
      (/ (+ productivity-ratio quality-score) u2)
    )
    u0
  )
)

;; Check resource availability
(define-private (check-resource-availability (resource-id uint) (required-capacity uint) (start-time uint) (end-time uint))
  (match (map-get? production-resources { resource-id: resource-id })
    resource
    (let (
      (resource-capacity (get capacity resource))
      (current-util (get current-utilization resource))
    )
      (<= (+ current-util required-capacity) resource-capacity)
    )
    false
  )
)

;; Update resource utilization
(define-private (update-resource-utilization (resource-id uint) (capacity-change uint) (add bool))
  (match (map-get? production-resources { resource-id: resource-id })
    resource
    (let (
      (current-util (get current-utilization resource))
      (new-util (if add 
                   (+ current-util capacity-change) 
                   (if (>= current-util capacity-change) 
                       (- current-util capacity-change) 
                       u0)))
    )
      (map-set production-resources
        { resource-id: resource-id }
        (merge resource { current-utilization: new-util })
      )
      true
    )
    false
  )
)

;; Public Functions

;; Register a new production resource
(define-public (register-production-resource
  (name (string-ascii 64))
  (resource-type (string-ascii 32))
  (capacity uint)
  (efficiency-rating uint)
  (location (string-ascii 64))
  (operator-required bool)
  (cost-per-hour uint)
)
  (let ((resource-id (get-next-resource-id)))
    (map-set production-resources
      { resource-id: resource-id }
      {
        name: name,
        type: resource-type,
        capacity: capacity,
        current-utilization: u0,
        efficiency-rating: efficiency-rating,
        maintenance-schedule: u0,
        status: "active",
        location: location,
        operator-required: operator-required,
        cost-per-hour: cost-per-hour,
        created-at: block-height
      }
    )
    (var-set total-capacity (+ (var-get total-capacity) capacity))
    (ok resource-id)
  )
)

;; Create production schedule
(define-public (create-production-schedule
  (product-id (string-ascii 64))
  (quantity uint)
  (start-time uint)
  (end-time uint)
  (priority uint)
  (resource-allocations (list 10 { resource-id: uint, allocated-capacity: uint }))
)
  (let ((schedule-id (get-next-schedule-id)))
    ;; Validate resource availability
    (if (validate-resource-allocations resource-allocations start-time end-time)
      (begin
        ;; Update resource utilizations
        (map allocate-resource-capacity resource-allocations)
        ;; Create schedule
        (map-set production-schedules
          { schedule-id: schedule-id }
          {
            product-id: product-id,
            quantity: quantity,
            start-time: start-time,
            end-time: end-time,
            priority: priority,
            resource-allocations: resource-allocations,
            status: "scheduled",
            estimated-completion: end-time,
            actual-completion: u0,
            efficiency-score: u0
          }
        )
        (ok schedule-id)
      )
      err-insufficient-capacity
    )
  )
)

;; Validate resource allocations
(define-private (validate-resource-allocations 
  (allocations (list 10 { resource-id: uint, allocated-capacity: uint }))
  (start-time uint)
  (end-time uint)
)
  (fold check-allocation-validity allocations true)
)

;; Check individual allocation validity
(define-private (check-allocation-validity 
  (allocation { resource-id: uint, allocated-capacity: uint })
  (valid bool)
)
  (if valid
    (check-resource-availability 
      (get resource-id allocation)
      (get allocated-capacity allocation)
      u0  ;; simplified - would use actual start-time
      u0  ;; simplified - would use actual end-time
    )
    false
  )
)

;; Allocate resource capacity
(define-private (allocate-resource-capacity (allocation { resource-id: uint, allocated-capacity: uint }))
  (update-resource-utilization 
    (get resource-id allocation)
    (get allocated-capacity allocation)
    true
  )
)

;; Update resource utilization data
(define-public (update-resource-utilization-data
  (resource-id uint)
  (date uint)
  (actual-hours uint)
  (productive-hours uint)
  (downtime-hours uint)
  (output-quantity uint)
  (quality-score uint)
)
  (match (map-get? production-resources { resource-id: resource-id })
    resource
    (let (
      (planned-hours (get capacity resource))
      (utilization-rate (calculate-utilization-rate actual-hours planned-hours))
      (efficiency-score (calculate-efficiency-score productive-hours actual-hours quality-score))
    )
      (map-set resource-utilization
        { resource-id: resource-id, date: date }
        {
          planned-hours: planned-hours,
          actual-hours: actual-hours,
          productive-hours: productive-hours,
          downtime-hours: downtime-hours,
          utilization-rate: utilization-rate,
          efficiency-score: efficiency-score,
          output-quantity: output-quantity,
          quality-score: quality-score
        }
      )
      (ok true)
    )
    err-not-found
  )
)

;; Identify and register bottleneck
(define-public (register-bottleneck
  (resource-id uint)
  (severity uint)
  (impact-duration uint)
  (affected-schedules (list 20 uint))
  (resolution-strategy (string-ascii 128))
)
  (let ((bottleneck-id (get-next-bottleneck-id)))
    (map-set bottlenecks
      { bottleneck-id: bottleneck-id }
      {
        resource-id: resource-id,
        identified-at: block-height,
        severity: severity,
        impact-duration: impact-duration,
        affected-schedules: affected-schedules,
        resolution-strategy: resolution-strategy,
        status: "identified",
        resolved-at: u0,
        prevention-measures: ""
      }
    )
    (ok bottleneck-id)
  )
)

;; Update schedule status
(define-public (update-schedule-status
  (schedule-id uint)
  (status (string-ascii 32))
  (actual-completion uint)
  (efficiency-score uint)
)
  (match (map-get? production-schedules { schedule-id: schedule-id })
    schedule
    (begin
      (map-set production-schedules
        { schedule-id: schedule-id }
        (merge schedule {
          status: status,
          actual-completion: actual-completion,
          efficiency-score: efficiency-score
        })
      )
      ;; Release allocated resources if completed
      (if (is-eq status "completed")
        (map release-resource-capacity (get resource-allocations schedule))
        (list)
      )
      (ok true)
    )
    err-not-found
  )
)

;; Release resource capacity
(define-private (release-resource-capacity (allocation { resource-id: uint, allocated-capacity: uint }))
  (update-resource-utilization 
    (get resource-id allocation)
    (get allocated-capacity allocation)
    false
  )
)

;; Generate capacity forecast
(define-public (generate-capacity-forecast
  (period-start uint)
  (period-end uint)
  (demand-forecast uint)
)
  (let (
    (forecast-id (var-get resource-id-nonce))  ;; Reuse counter
    (available-capacity (var-get total-capacity))
    (capacity-gap (if (> demand-forecast available-capacity)
                     (- demand-forecast available-capacity)
                     u0))
  )
    (map-set capacity-forecasts
      { forecast-id: forecast-id }
      {
        period-start: period-start,
        period-end: period-end,
        demand-forecast: demand-forecast,
        available-capacity: available-capacity,
        capacity-gap: capacity-gap,
        recommended-actions: (if (> capacity-gap u0) "Increase capacity or optimize scheduling" "Current capacity sufficient"),
        confidence-level: u85,
        created-at: block-height
      }
    )
    (var-set resource-id-nonce (+ (var-get resource-id-nonce) u1))
    (ok forecast-id)
  )
)

;; Read-only Functions

;; Get production resource
(define-read-only (get-production-resource (resource-id uint))
  (map-get? production-resources { resource-id: resource-id })
)

;; Get production schedule
(define-read-only (get-production-schedule (schedule-id uint))
  (map-get? production-schedules { schedule-id: schedule-id })
)

;; Get resource utilization
(define-read-only (get-resource-utilization (resource-id uint) (date uint))
  (map-get? resource-utilization { resource-id: resource-id, date: date })
)

;; Get bottleneck info
(define-read-only (get-bottleneck (bottleneck-id uint))
  (map-get? bottlenecks { bottleneck-id: bottleneck-id })
)

;; Get capacity forecast
(define-read-only (get-capacity-forecast (forecast-id uint))
  (map-get? capacity-forecasts { forecast-id: forecast-id })
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-resources: (var-get resource-id-nonce),
    total-schedules: (var-get schedule-id-nonce),
    total-capacity: (var-get total-capacity),
    active-bottlenecks: (var-get bottleneck-id-nonce)
  }
)


;; title: capacity-planning-optimizer
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

