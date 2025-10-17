;; Material Requirements Coordinator Smart Contract
;; Coordinates material requirements planning and procurement

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-insufficient-inventory (err u104))

;; Data Variables
(define-data-var material-id-nonce uint u0)
(define-data-var supplier-id-nonce uint u0)
(define-data-var order-id-nonce uint u0)
(define-data-var total-inventory-value uint u0)

;; Data Maps

;; Materials Catalog
(define-map materials
  { material-id: uint }
  {
    name: (string-ascii 64),
    category: (string-ascii 32),
    unit: (string-ascii 16),
    unit-cost: uint,
    lead-time: uint,
    minimum-order-quantity: uint,
    reorder-point: uint,
    maximum-stock-level: uint,
    current-stock: uint,
    safety-stock: uint,
    abc-classification: (string-ascii 1),
    supplier-ids: (list 5 uint)
  }
)

;; Suppliers Database
(define-map suppliers
  { supplier-id: uint }
  {
    name: (string-ascii 64),
    contact-info: (string-ascii 128),
    location: (string-ascii 64),
    quality-rating: uint,
    delivery-performance: uint,
    payment-terms: (string-ascii 32),
    materials-supplied: (list 20 uint),
    status: (string-ascii 32),
    created-at: uint,
    last-evaluation: uint
  }
)

;; Purchase Orders
(define-map purchase-orders
  { order-id: uint }
  {
    supplier-id: uint,
    material-requirements: (list 10 { material-id: uint, quantity: uint, unit-price: uint }),
    order-date: uint,
    expected-delivery: uint,
    actual-delivery: uint,
    total-value: uint,
    status: (string-ascii 32),
    quality-received: uint,
    delivery-rating: uint
  }
)

;; Inventory Tracking
(define-map inventory-movements
  { movement-id: uint }
  {
    material-id: uint,
    movement-type: (string-ascii 32),
    quantity: uint,
    unit-cost: uint,
    reference-id: uint,
    timestamp: uint,
    balance-after: uint,
    notes: (string-ascii 128)
  }
)

;; Material Requirements Planning
(define-map mrp-plans
  { plan-id: uint }
  {
    planning-period: uint,
    production-schedule: (list 20 { product-id: (string-ascii 64), quantity: uint }),
    material-requirements: (list 50 { material-id: uint, required-quantity: uint, available-stock: uint, shortage: uint }),
    recommended-orders: (list 20 { material-id: uint, order-quantity: uint, supplier-id: uint, priority: uint }),
    plan-status: (string-ascii 32),
    created-at: uint
  }
)

;; Supplier Performance Metrics
(define-map supplier-performance
  { supplier-id: uint, period: uint }
  {
    orders-placed: uint,
    on-time-deliveries: uint,
    quality-issues: uint,
    total-value: uint,
    average-lead-time: uint,
    performance-score: uint,
    cost-competitiveness: uint,
    reliability-rating: uint
  }
)

;; Helper Functions

;; Generate next material ID
(define-private (get-next-material-id)
  (let ((current-id (var-get material-id-nonce)))
    (var-set material-id-nonce (+ current-id u1))
    current-id
  )
)

;; Generate next supplier ID
(define-private (get-next-supplier-id)
  (let ((current-id (var-get supplier-id-nonce)))
    (var-set supplier-id-nonce (+ current-id u1))
    current-id
  )
)

;; Generate next order ID
(define-private (get-next-order-id)
  (let ((current-id (var-get order-id-nonce)))
    (var-set order-id-nonce (+ current-id u1))
    current-id
  )
)

;; Calculate Economic Order Quantity (simplified version)
(define-private (calculate-eoq (annual-demand uint) (ordering-cost uint) (holding-cost uint))
  (let (
    (demand-cost-product (* (* annual-demand u2) ordering-cost))
    ;; Simplified approximation - using basic math without recursion
    (eoq-estimate (/ demand-cost-product holding-cost))
  )
    ;; Return a reasonable EOQ estimate
    (if (> eoq-estimate u0) eoq-estimate u100)
  )
)

;; Calculate reorder point
(define-private (calculate-reorder-point (average-demand uint) (lead-time uint) (safety-stock uint))
  (+ (* average-demand lead-time) safety-stock)
)

;; Update inventory balance
(define-private (update-inventory-balance (material-id uint) (quantity uint) (increase bool))
  (match (map-get? materials { material-id: material-id })
    material
    (let (
      (current-stock (get current-stock material))
      (new-stock (if increase 
                    (+ current-stock quantity) 
                    (if (>= current-stock quantity) 
                        (- current-stock quantity) 
                        u0)))
    )
      (map-set materials
        { material-id: material-id }
        (merge material { current-stock: new-stock })
      )
      true
    )
    false
  )
)

;; Calculate order total value
(define-private (calculate-order-total (requirements (list 10 { material-id: uint, quantity: uint, unit-price: uint })))
  (fold sum-requirement-value requirements u0)
)

;; Sum individual requirement value
(define-private (sum-requirement-value 
  (requirement { material-id: uint, quantity: uint, unit-price: uint })
  (total uint)
)
  (+ total (* (get quantity requirement) (get unit-price requirement)))
)

;; Public Functions

;; Register new material
(define-public (register-material
  (name (string-ascii 64))
  (category (string-ascii 32))
  (unit (string-ascii 16))
  (unit-cost uint)
  (lead-time uint)
  (minimum-order-quantity uint)
  (safety-stock uint)
  (supplier-ids (list 5 uint))
)
  (let ((material-id (get-next-material-id)))
    (map-set materials
      { material-id: material-id }
      {
        name: name,
        category: category,
        unit: unit,
        unit-cost: unit-cost,
        lead-time: lead-time,
        minimum-order-quantity: minimum-order-quantity,
        reorder-point: (+ (* u100 lead-time) safety-stock),  ;; Simplified calculation
        maximum-stock-level: (* minimum-order-quantity u5),
        current-stock: u0,
        safety-stock: safety-stock,
        abc-classification: "B",  ;; Default classification
        supplier-ids: supplier-ids
      }
    )
    (ok material-id)
  )
)

;; Register new supplier
(define-public (register-supplier
  (name (string-ascii 64))
  (contact-info (string-ascii 128))
  (location (string-ascii 64))
  (quality-rating uint)
  (payment-terms (string-ascii 32))
  (materials-supplied (list 20 uint))
)
  (let ((supplier-id (get-next-supplier-id)))
    (map-set suppliers
      { supplier-id: supplier-id }
      {
        name: name,
        contact-info: contact-info,
        location: location,
        quality-rating: quality-rating,
        delivery-performance: u80,  ;; Default performance
        payment-terms: payment-terms,
        materials-supplied: materials-supplied,
        status: "active",
        created-at: block-height,
        last-evaluation: block-height
      }
    )
    (ok supplier-id)
  )
)

;; Create purchase order
(define-public (create-purchase-order
  (supplier-id uint)
  (material-requirements (list 10 { material-id: uint, quantity: uint, unit-price: uint }))
  (expected-delivery uint)
)
  (let (
    (order-id (get-next-order-id))
    (total-value (calculate-order-total material-requirements))
  )
    (map-set purchase-orders
      { order-id: order-id }
      {
        supplier-id: supplier-id,
        material-requirements: material-requirements,
        order-date: block-height,
        expected-delivery: expected-delivery,
        actual-delivery: u0,
        total-value: total-value,
        status: "pending",
        quality-received: u0,
        delivery-rating: u0
      }
    )
    (var-set total-inventory-value (+ (var-get total-inventory-value) total-value))
    (ok order-id)
  )
)

;; Receive materials (complete purchase order)
(define-public (receive-materials
  (order-id uint)
  (received-materials (list 10 { material-id: uint, quantity-received: uint, quality-rating: uint }))
  (delivery-rating uint)
)
  (match (map-get? purchase-orders { order-id: order-id })
    order
    (begin
      ;; Update inventory for each received material
      (map update-material-inventory received-materials)
      ;; Update order status
      (map-set purchase-orders
        { order-id: order-id }
        (merge order {
          actual-delivery: block-height,
          status: "completed",
          quality-received: (fold avg-quality-rating received-materials u0),
          delivery-rating: delivery-rating
        })
      )
      ;; Update supplier performance
      (update-supplier-performance (get supplier-id order) delivery-rating (get quality-received order))
      (ok true)
    )
    err-not-found
  )
)

;; Update material inventory
(define-private (update-material-inventory (received { material-id: uint, quantity-received: uint, quality-rating: uint }))
  (let (
    (material-id (get material-id received))
    (quantity (get quantity-received received))
  )
    (update-inventory-balance material-id quantity true)
  )
)

;; Calculate average quality rating
(define-private (avg-quality-rating (received { material-id: uint, quantity-received: uint, quality-rating: uint }) (total uint))
  (+ total (/ (get quality-rating received) u10))  ;; Simplified averaging
)

;; Update supplier performance
(define-private (update-supplier-performance (supplier-id uint) (delivery-rating uint) (quality-rating uint))
  (match (map-get? suppliers { supplier-id: supplier-id })
    supplier
    (let (
      (current-performance (get delivery-performance supplier))
      (current-quality (get quality-rating supplier))
      (new-performance (/ (+ current-performance delivery-rating) u2))
      (new-quality (/ (+ current-quality quality-rating) u2))
    )
      (map-set suppliers
        { supplier-id: supplier-id }
        (merge supplier {
          delivery-performance: new-performance,
          quality-rating: new-quality,
          last-evaluation: block-height
        })
      )
      true
    )
    false
  )
)

;; Generate MRP plan
(define-public (generate-mrp-plan
  (planning-period uint)
  (production-schedule (list 20 { product-id: (string-ascii 64), quantity: uint }))
)
  (let (
    (plan-id (var-get material-id-nonce))  ;; Reuse counter
    ;; Simplified MRP calculation - in real implementation would calculate actual requirements
    (material-requirements (list 
      { material-id: u1, required-quantity: u1000, available-stock: u500, shortage: u500 }
      { material-id: u2, required-quantity: u750, available-stock: u800, shortage: u0 }
    ))
    (recommended-orders (list
      { material-id: u1, order-quantity: u600, supplier-id: u1, priority: u1 }
    ))
  )
    (map-set mrp-plans
      { plan-id: plan-id }
      {
        planning-period: planning-period,
        production-schedule: production-schedule,
        material-requirements: material-requirements,
        recommended-orders: recommended-orders,
        plan-status: "active",
        created-at: block-height
      }
    )
    (var-set material-id-nonce (+ (var-get material-id-nonce) u1))
    (ok plan-id)
  )
)

;; Issue materials for production
(define-public (issue-materials
  (material-issues (list 10 { material-id: uint, quantity: uint, production-order: (string-ascii 64) }))
)
  (begin
    (map process-material-issue material-issues)
    (ok true)
  )
)

;; Process individual material issue
(define-private (process-material-issue (issue { material-id: uint, quantity: uint, production-order: (string-ascii 64) }))
  (let (
    (material-id (get material-id issue))
    (quantity (get quantity issue))
  )
    (if (check-material-availability material-id quantity)
      (update-inventory-balance material-id quantity false)
      false  ;; Would typically trigger reorder or alert
    )
  )
)

;; Check material availability
(define-private (check-material-availability (material-id uint) (required-quantity uint))
  (match (map-get? materials { material-id: material-id })
    material
    (>= (get current-stock material) required-quantity)
    false
  )
)

;; Update material costs
(define-public (update-material-cost (material-id uint) (new-unit-cost uint))
  (match (map-get? materials { material-id: material-id })
    material
    (begin
      (map-set materials
        { material-id: material-id }
        (merge material { unit-cost: new-unit-cost })
      )
      (ok true)
    )
    err-not-found
  )
)

;; Read-only Functions

;; Get material details
(define-read-only (get-material (material-id uint))
  (map-get? materials { material-id: material-id })
)

;; Get supplier details
(define-read-only (get-supplier (supplier-id uint))
  (map-get? suppliers { supplier-id: supplier-id })
)

;; Get purchase order
(define-read-only (get-purchase-order (order-id uint))
  (map-get? purchase-orders { order-id: order-id })
)

;; Get MRP plan
(define-read-only (get-mrp-plan (plan-id uint))
  (map-get? mrp-plans { plan-id: plan-id })
)

;; Get supplier performance
(define-read-only (get-supplier-performance (supplier-id uint) (period uint))
  (map-get? supplier-performance { supplier-id: supplier-id, period: period })
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-materials: (var-get material-id-nonce),
    total-suppliers: (var-get supplier-id-nonce),
    total-orders: (var-get order-id-nonce),
    total-inventory-value: (var-get total-inventory-value)
  }
)


;; title: material-requirements-coordinator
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

