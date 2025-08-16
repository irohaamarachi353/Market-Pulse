;; Decentralized E-Commerce Marketplace Smart Contract
;; A comprehensive marketplace platform enabling peer-to-peer commerce with automated 
;; order processing, inventory management, payment handling, dispute resolution, and 
;; integrated review system with built-in platform fee collection mechanism

;; Core System Constants
(define-constant marketplace-owner tx-sender)
(define-constant max-products-per-seller u100)
(define-constant max-orders-per-buyer u500)
(define-constant maximum-platform-fee-basis-points u1000) ;; 10% maximum
(define-constant refund-window-blocks u100)
(define-constant minimum-rating u1)
(define-constant maximum-rating u5)
(define-constant basis-points-denominator u10000)

;; Error Code Constants
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-INVALID-PRODUCT-PRICE (err u101))
(define-constant ERR-INVALID-ORDER-QUANTITY (err u102))
(define-constant ERR-PRODUCT-NOT-FOUND (err u103))
(define-constant ERR-ORDER-NOT-FOUND (err u104))
(define-constant ERR-INSUFFICIENT-BUYER-FUNDS (err u105))
(define-constant ERR-INSUFFICIENT-PRODUCT-STOCK (err u106))
(define-constant ERR-ORDER-ALREADY-FULFILLED (err u107))
(define-constant ERR-ORDER-ALREADY-CANCELLED (err u108))
(define-constant ERR-UNAUTHORIZED-ACCESS (err u109))
(define-constant ERR-INVALID-ORDER-STATUS (err u110))
(define-constant ERR-PRODUCT-ALREADY-EXISTS (err u111))
(define-constant ERR-INVALID-SHIPPING-ADDRESS (err u112))
(define-constant ERR-REFUND-PROCESSING-FAILED (err u113))
(define-constant ERR-INVALID-REVIEW-RATING (err u114))
(define-constant ERR-MARKETPLACE-PAUSED (err u115))
(define-constant ERR-INVALID-FEE-PERCENTAGE (err u116))
(define-constant ERR-MAXIMUM-LIST-SIZE-EXCEEDED (err u117))
(define-constant ERR-NO-FEES-TO-WITHDRAW (err u118))
(define-constant ERR-INVALID-INPUT-PARAMETERS (err u119))
(define-constant ERR-PRODUCT-INACTIVE (err u120))
(define-constant ERR-REFUND-WINDOW-EXPIRED (err u121))

;; Global State Variables
(define-data-var current-product-identifier uint u1)
(define-data-var current-order-identifier uint u1)
(define-data-var marketplace-fee-basis-points uint u250) ;; 2.5% default platform fee
(define-data-var accumulated-platform-fees uint u0)
(define-data-var marketplace-operation-paused bool false)

;; Primary Data Storage Maps
(define-map marketplace-products
    uint ;; product-identifier
    {
        product-name: (string-ascii 50),
        product-description: (string-ascii 200),
        unit-price: uint,
        available-stock: uint,
        seller-address: principal,
        is-active: bool,
        total-units-sold: uint,
        creation-timestamp: uint
    }
)

(define-map customer-orders
    uint ;; order-identifier
    {
        ordered-product-id: uint,
        buyer-address: principal,
        ordered-quantity: uint,
        total-order-value: uint,
        order-status: (string-ascii 20), ;; "pending", "fulfilled", "cancelled", "refunded"
        order-creation-time: uint,
        order-fulfillment-time: (optional uint),
        delivery-address: (string-ascii 100),
        platform-fee-amount: uint
    }
)

;; Relationship Tracking Maps
(define-map buyer-order-history principal (list 500 uint))
(define-map seller-product-catalog principal (list 100 uint))
(define-map product-customer-reviews 
    {reviewed-product-id: uint, reviewer-address: principal}
    {
        customer-rating: uint, 
        review-comment: (string-ascii 200), 
        review-timestamp: uint
    }
)

;; Read-Only Query Functions
(define-read-only (get-marketplace-product-details (product-identifier uint))
    (map-get? marketplace-products product-identifier)
)

(define-read-only (get-customer-order-details (order-identifier uint))
    (map-get? customer-orders order-identifier)
)

(define-read-only (get-buyer-purchase-history (buyer-address principal))
    (default-to (list) (map-get? buyer-order-history buyer-address))
)

(define-read-only (get-seller-product-listings (seller-address principal))
    (default-to (list) (map-get? seller-product-catalog seller-address))
)

(define-read-only (get-current-platform-fee-rate)
    (var-get marketplace-fee-basis-points)
)

(define-read-only (get-total-accumulated-fees)
    (var-get accumulated-platform-fees)
)

(define-read-only (is-marketplace-currently-paused)
    (var-get marketplace-operation-paused)
)

(define-read-only (get-product-review-by-customer (product-identifier uint) (reviewer-address principal))
    (map-get? product-customer-reviews {reviewed-product-id: product-identifier, reviewer-address: reviewer-address})
)

(define-read-only (get-next-product-id)
    (var-get current-product-identifier)
)

(define-read-only (get-next-order-id)
    (var-get current-order-identifier)
)

;; Authorization Helper Functions
(define-private (verify-marketplace-owner)
    (is-eq tx-sender marketplace-owner)
)

(define-private (verify-product-seller (product-identifier uint))
    (match (get-marketplace-product-details product-identifier)
        product-data (is-eq tx-sender (get seller-address product-data))
        false
    )
)

(define-private (verify-order-buyer (order-identifier uint))
    (match (get-customer-order-details order-identifier)
        order-data (is-eq tx-sender (get buyer-address order-data))
        false
    )
)

;; Fee Calculation Helper Functions
(define-private (calculate-marketplace-fee (order-total-amount uint))
    (/ (* order-total-amount (var-get marketplace-fee-basis-points)) basis-points-denominator)
)

(define-private (calculate-seller-payout (order-total-amount uint))
    (- order-total-amount (calculate-marketplace-fee order-total-amount))
)

;; List Management Helper Functions
(define-private (add-order-to-buyer-history (buyer-address principal) (order-identifier uint))
    (let ((current-order-list (get-buyer-purchase-history buyer-address)))
        (map-set buyer-order-history buyer-address 
            (unwrap! (as-max-len? (append current-order-list order-identifier) u500) 
                     ERR-MAXIMUM-LIST-SIZE-EXCEEDED)
        )
        (ok true)
    )
)

(define-private (add-product-to-seller-catalog (seller-address principal) (product-identifier uint))
    (let ((current-product-list (get-seller-product-listings seller-address)))
        (map-set seller-product-catalog seller-address 
            (unwrap! (as-max-len? (append current-product-list product-identifier) u100) 
                     ERR-MAXIMUM-LIST-SIZE-EXCEEDED)
        )
        (ok true)
    )
)

;; Input Validation Helper Functions
(define-private (validate-product-name-not-empty (product-name (string-ascii 50)))
    (> (len product-name) u0)
)

(define-private (validate-product-description-not-empty (description (string-ascii 200)))
    (> (len description) u0)
)

(define-private (validate-shipping-address-not-empty (shipping-address (string-ascii 100)))
    (> (len shipping-address) u0)
)

(define-private (validate-review-comment-not-empty (comment (string-ascii 200)))
    (> (len comment) u0)
)

(define-private (validate-product-exists (product-identifier uint))
    (and (>= product-identifier u1) (< product-identifier (var-get current-product-identifier)))
)

(define-private (validate-rating-range (rating uint))
    (and (>= rating minimum-rating) (<= rating maximum-rating))
)

;; Marketplace Status Validation
(define-private (ensure-marketplace-active)
    (begin
        (asserts! (not (var-get marketplace-operation-paused)) ERR-MARKETPLACE-PAUSED)
        (ok true)
    )
)

;; Product Management Functions
(define-public (create-marketplace-product 
    (product-name (string-ascii 50)) 
    (product-description (string-ascii 200)) 
    (unit-price uint) 
    (initial-stock uint))
    (let
        (
            (new-product-identifier (var-get current-product-identifier))
        )
        ;; Validation checks
        (try! (ensure-marketplace-active))
        (asserts! (> unit-price u0) ERR-INVALID-PRODUCT-PRICE)
        (asserts! (> initial-stock u0) ERR-INVALID-ORDER-QUANTITY)
        (asserts! (validate-product-name-not-empty product-name) ERR-INVALID-INPUT-PARAMETERS)
        (asserts! (validate-product-description-not-empty product-description) ERR-INVALID-INPUT-PARAMETERS)
        
        ;; Create product entry
        (map-set marketplace-products new-product-identifier {
            product-name: product-name,
            product-description: product-description,
            unit-price: unit-price,
            available-stock: initial-stock,
            seller-address: tx-sender,
            is-active: true,
            total-units-sold: u0,
            creation-timestamp: block-height
        })
        
        ;; Update seller's product catalog
        (try! (add-product-to-seller-catalog tx-sender new-product-identifier))
        
        ;; Increment product counter
        (var-set current-product-identifier (+ new-product-identifier u1))
        
        (ok new-product-identifier)
    )
)

(define-public (update-product-inventory (product-identifier uint) (new-stock-amount uint))
    (let
        (
            (existing-product (unwrap! (get-marketplace-product-details product-identifier) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (verify-product-seller product-identifier) ERR-UNAUTHORIZED-ACCESS)
        (try! (ensure-marketplace-active))
        
        (map-set marketplace-products product-identifier 
            (merge existing-product {available-stock: new-stock-amount})
        )
        (ok true)
    )
)

(define-public (update-product-pricing (product-identifier uint) (new-unit-price uint))
    (let
        (
            (existing-product (unwrap! (get-marketplace-product-details product-identifier) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (verify-product-seller product-identifier) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> new-unit-price u0) ERR-INVALID-PRODUCT-PRICE)
        (try! (ensure-marketplace-active))
        
        (map-set marketplace-products product-identifier 
            (merge existing-product {unit-price: new-unit-price})
        )
        (ok true)
    )
)

(define-public (deactivate-marketplace-product (product-identifier uint))
    (let
        (
            (existing-product (unwrap! (get-marketplace-product-details product-identifier) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (verify-product-seller product-identifier) ERR-UNAUTHORIZED-ACCESS)
        
        (map-set marketplace-products product-identifier 
            (merge existing-product {is-active: false})
        )
        (ok true)
    )
)

(define-public (reactivate-marketplace-product (product-identifier uint))
    (let
        (
            (existing-product (unwrap! (get-marketplace-product-details product-identifier) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (verify-product-seller product-identifier) ERR-UNAUTHORIZED-ACCESS)
        
        (map-set marketplace-products product-identifier 
            (merge existing-product {is-active: true})
        )
        (ok true)
    )
)

;; Order Processing Functions
(define-public (place-customer-order 
    (product-identifier uint) 
    (desired-quantity uint) 
    (delivery-address (string-ascii 100)))
    (let
        (
            (target-product (unwrap! (get-marketplace-product-details product-identifier) ERR-PRODUCT-NOT-FOUND))
            (order-total-value (* (get unit-price target-product) desired-quantity))
            (calculated-platform-fee (calculate-marketplace-fee order-total-value))
            (seller-payout-amount (calculate-seller-payout order-total-value))
            (new-order-identifier (var-get current-order-identifier))
        )
        ;; Comprehensive validation
        (try! (ensure-marketplace-active))
        (asserts! (get is-active target-product) ERR-PRODUCT-INACTIVE)
        (asserts! (> desired-quantity u0) ERR-INVALID-ORDER-QUANTITY)
        (asserts! (<= desired-quantity (get available-stock target-product)) ERR-INSUFFICIENT-PRODUCT-STOCK)
        (asserts! (>= (stx-get-balance tx-sender) order-total-value) ERR-INSUFFICIENT-BUYER-FUNDS)
        (asserts! (validate-product-exists product-identifier) ERR-INVALID-INPUT-PARAMETERS)
        (asserts! (validate-shipping-address-not-empty delivery-address) ERR-INVALID-INPUT-PARAMETERS)
        
        ;; Process payment transfer to contract
        (try! (stx-transfer? order-total-value tx-sender (as-contract tx-sender)))
        
        ;; Create order record
        (map-set customer-orders new-order-identifier {
            ordered-product-id: product-identifier,
            buyer-address: tx-sender,
            ordered-quantity: desired-quantity,
            total-order-value: order-total-value,
            order-status: "pending",
            order-creation-time: block-height,
            order-fulfillment-time: none,
            delivery-address: delivery-address,
            platform-fee-amount: calculated-platform-fee
        })
        
        ;; Update product inventory and sales metrics
        (map-set marketplace-products product-identifier 
            (merge target-product {
                available-stock: (- (get available-stock target-product) desired-quantity),
                total-units-sold: (+ (get total-units-sold target-product) desired-quantity)
            })
        )
        
        ;; Update tracking lists
        (try! (add-order-to-buyer-history tx-sender new-order-identifier))
        
        ;; Update system counters
        (var-set current-order-identifier (+ new-order-identifier u1))
        (var-set accumulated-platform-fees (+ (var-get accumulated-platform-fees) calculated-platform-fee))
        
        (ok new-order-identifier)
    )
)

(define-public (fulfill-customer-order (order-identifier uint))
    (let
        (
            (target-order (unwrap! (get-customer-order-details order-identifier) ERR-ORDER-NOT-FOUND))
            (related-product (unwrap! (get-marketplace-product-details (get ordered-product-id target-order)) ERR-PRODUCT-NOT-FOUND))
            (seller-payout-amount (calculate-seller-payout (get total-order-value target-order)))
        )
        (asserts! (is-eq tx-sender (get seller-address related-product)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get order-status target-order) "pending") ERR-INVALID-ORDER-STATUS)
        
        ;; Transfer seller payment (excluding platform fee)
        (try! (as-contract (stx-transfer? seller-payout-amount tx-sender (get seller-address related-product))))
        
        ;; Update order status and fulfillment time
        (map-set customer-orders order-identifier 
            (merge target-order {
                order-status: "fulfilled",
                order-fulfillment-time: (some block-height)
            })
        )
        
        (ok true)
    )
)

(define-public (cancel-customer-order (order-identifier uint))
    (let
        (
            (target-order (unwrap! (get-customer-order-details order-identifier) ERR-ORDER-NOT-FOUND))
            (related-product (unwrap! (get-marketplace-product-details (get ordered-product-id target-order)) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (verify-order-buyer order-identifier) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get order-status target-order) "pending") ERR-INVALID-ORDER-STATUS)
        
        ;; Process full refund to buyer
        (try! (as-contract (stx-transfer? (get total-order-value target-order) tx-sender (get buyer-address target-order))))
        
        ;; Restore product inventory
        (map-set marketplace-products (get ordered-product-id target-order)
            (merge related-product {
                available-stock: (+ (get available-stock related-product) (get ordered-quantity target-order)),
                total-units-sold: (- (get total-units-sold related-product) (get ordered-quantity target-order))
            })
        )
        
        ;; Update order status
        (map-set customer-orders order-identifier 
            (merge target-order {order-status: "cancelled"})
        )
        
        ;; Adjust platform fees
        (var-set accumulated-platform-fees (- (var-get accumulated-platform-fees) (get platform-fee-amount target-order)))
        
        (ok true)
    )
)

(define-public (request-order-refund (order-identifier uint))
    (let
        (
            (target-order (unwrap! (get-customer-order-details order-identifier) ERR-ORDER-NOT-FOUND))
            (related-product (unwrap! (get-marketplace-product-details (get ordered-product-id target-order)) ERR-PRODUCT-NOT-FOUND))
            (fulfillment-time (unwrap! (get order-fulfillment-time target-order) ERR-INVALID-ORDER-STATUS))
        )
        (asserts! (verify-order-buyer order-identifier) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get order-status target-order) "fulfilled") ERR-INVALID-ORDER-STATUS)
        
        ;; Verify refund window is still valid
        (asserts! (< (- block-height fulfillment-time) refund-window-blocks) ERR-REFUND-WINDOW-EXPIRED)
        
        ;; Process refund to buyer
        (try! (as-contract (stx-transfer? (get total-order-value target-order) tx-sender (get buyer-address target-order))))
        
        ;; Update order status
        (map-set customer-orders order-identifier 
            (merge target-order {order-status: "refunded"})
        )
        
        (ok true)
    )
)

;; Customer Review System Functions
(define-public (submit-product-review 
    (product-identifier uint) 
    (customer-rating uint) 
    (review-comment (string-ascii 200)))
    (let
        (
            (target-product (unwrap! (get-marketplace-product-details product-identifier) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (validate-rating-range customer-rating) ERR-INVALID-REVIEW-RATING)
        (asserts! (validate-product-exists product-identifier) ERR-INVALID-INPUT-PARAMETERS)
        (asserts! (validate-review-comment-not-empty review-comment) ERR-INVALID-INPUT-PARAMETERS)
        
        ;; Store customer review
        (map-set product-customer-reviews 
            {reviewed-product-id: product-identifier, reviewer-address: tx-sender}
            {
                customer-rating: customer-rating, 
                review-comment: review-comment, 
                review-timestamp: block-height
            }
        )
        
        (ok true)
    )
)

;; Marketplace Administration Functions
(define-public (update-marketplace-fee-rate (new-fee-basis-points uint))
    (begin
        (asserts! (verify-marketplace-owner) ERR-OWNER-ONLY)
        (asserts! (<= new-fee-basis-points maximum-platform-fee-basis-points) ERR-INVALID-FEE-PERCENTAGE)
        (var-set marketplace-fee-basis-points new-fee-basis-points)
        (ok true)
    )
)

(define-public (pause-marketplace-operations)
    (begin
        (asserts! (verify-marketplace-owner) ERR-OWNER-ONLY)
        (var-set marketplace-operation-paused true)
        (ok true)
    )
)

(define-public (resume-marketplace-operations)
    (begin
        (asserts! (verify-marketplace-owner) ERR-OWNER-ONLY)
        (var-set marketplace-operation-paused false)
        (ok true)
    )
)

(define-public (withdraw-accumulated-platform-fees)
    (let
        (
            (total-fees (var-get accumulated-platform-fees))
        )
        (asserts! (verify-marketplace-owner) ERR-OWNER-ONLY)
        (asserts! (> total-fees u0) ERR-NO-FEES-TO-WITHDRAW)
        
        (try! (as-contract (stx-transfer? total-fees tx-sender marketplace-owner)))
        (var-set accumulated-platform-fees u0)
        (ok total-fees)
    )
)

;; Emergency Functions
(define-public (emergency-cancel-order (order-identifier uint))
    (let
        (
            (target-order (unwrap! (get-customer-order-details order-identifier) ERR-ORDER-NOT-FOUND))
            (related-product (unwrap! (get-marketplace-product-details (get ordered-product-id target-order)) ERR-PRODUCT-NOT-FOUND))
        )
        (asserts! (verify-marketplace-owner) ERR-OWNER-ONLY)
        (asserts! (is-eq (get order-status target-order) "pending") ERR-INVALID-ORDER-STATUS)
        
        ;; Process refund and restore inventory
        (try! (as-contract (stx-transfer? (get total-order-value target-order) tx-sender (get buyer-address target-order))))
        
        (map-set marketplace-products (get ordered-product-id target-order)
            (merge related-product {
                available-stock: (+ (get available-stock related-product) (get ordered-quantity target-order)),
                total-units-sold: (- (get total-units-sold related-product) (get ordered-quantity target-order))
            })
        )
        
        (map-set customer-orders order-identifier 
            (merge target-order {order-status: "cancelled"})
        )
        
        (var-set accumulated-platform-fees (- (var-get accumulated-platform-fees) (get platform-fee-amount target-order)))
        
        (ok true)
    )
)