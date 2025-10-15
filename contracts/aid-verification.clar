;; ImpactFi - Aid Verification Smart Contract
;; This contract manages aid campaigns, delivery verification, and proof of impact

;; Constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-CAMPAIGN-NOT-FOUND (err u201))
(define-constant ERR-CAMPAIGN-INACTIVE (err u202))
(define-constant ERR-DELIVERY-NOT-FOUND (err u203))
(define-constant ERR-ALREADY-VERIFIED (err u204))
(define-constant ERR-INVALID-AMOUNT (err u205))
(define-constant ERR-CAMPAIGN-EXPIRED (err u206))
(define-constant ERR-NGO-NOT-APPROVED (err u207))
(define-constant ERR-BENEFICIARY-NOT-VERIFIED (err u208))
(define-constant ERR-INVALID-SIGNATURE (err u209))
(define-constant ERR-INSUFFICIENT-SIGNATURES (err u210))
(define-constant ERR-DELIVERY-ALREADY-EXISTS (err u211))
(define-constant ERR-INVALID-DATES (err u212))

;; Contract owner/admin
(define-data-var contract-admin principal tx-sender)

;; Campaign counter for unique IDs
(define-data-var campaign-counter uint u0)

;; Delivery counter for unique IDs
(define-data-var delivery-counter uint u0)

;; Verified verifiers list (independent validators)
(define-map verified-verifiers
  { verifier: principal }
  { is-verified: bool, verification-date: uint }
)

;; Aid Campaign Data Structure
(define-map campaigns
  { campaign-id: uint }
  {
    ngo-id: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    aid-type: (string-ascii 50),
    target-beneficiaries: uint,
    total-budget: uint,
    current-distributed: uint,
    start-date: uint,
    end-date: uint,
    is-active: bool,
    created-by: principal,
    creation-date: uint,
    total-deliveries: uint
  }
)

;; Delivery Records Data Structure
(define-map deliveries
  { delivery-id: uint }
  {
    campaign-id: uint,
    ngo-id: uint,
    beneficiary-id: uint,
    aid-amount: uint,
    aid-value: uint,
    delivery-date: uint,
    delivery-location: (string-ascii 200),
    proof-hash: (string-ascii 64),
    ngo-signature: bool,
    beneficiary-signature: bool,
    verifier-signature: bool,
    verifier-principal: (optional principal),
    is-verified: bool,
    verification-date: (optional uint),
    impact-tokens-issued: uint,
    notes: (string-ascii 300)
  }
)

;; Delivery Lookup by Campaign
(define-map campaign-deliveries
  { campaign-id: uint, delivery-index: uint }
  { delivery-id: uint }
)

;; Campaign Statistics
(define-map campaign-stats
  { campaign-id: uint }
  {
    total-verified-deliveries: uint,
    total-impact-tokens-generated: uint,
    success-rate: uint,
    last-delivery-date: (optional uint)
  }
)

;; Admin Functions

;; Set new contract admin
(define-public (set-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
    (var-set contract-admin new-admin)
    (ok true)
  )
)

;; Add verified verifier
(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
    (map-set verified-verifiers
      { verifier: verifier }
      { is-verified: true, verification-date: stacks-block-height }
    )
    (ok true)
  )
)

;; Remove verifier
(define-public (remove-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
    (map-delete verified-verifiers { verifier: verifier })
    (ok true)
  )
)

;; Campaign Management Functions

;; Create new aid campaign
(define-public (create-aid-campaign 
  (ngo-id uint)
  (title (string-ascii 100))
  (description (string-ascii 500))
  (aid-type (string-ascii 50))
  (target-beneficiaries uint)
  (total-budget uint)
  (start-date uint)
  (end-date uint)
)
  (let (
    (new-campaign-id (+ (var-get campaign-counter) u1))
    ;; Note: In a real implementation, we would check NGO approval via contract call
    ;; For this standalone version, we assume the caller is authorized
  )
    (begin
      (asserts! (< start-date end-date) ERR-INVALID-DATES)
      (asserts! (> target-beneficiaries u0) ERR-INVALID-AMOUNT)
      (asserts! (> total-budget u0) ERR-INVALID-AMOUNT)
      
      ;; Update counter
      (var-set campaign-counter new-campaign-id)
      
      ;; Create campaign
      (map-set campaigns
        { campaign-id: new-campaign-id }
        {
          ngo-id: ngo-id,
          title: title,
          description: description,
          aid-type: aid-type,
          target-beneficiaries: target-beneficiaries,
          total-budget: total-budget,
          current-distributed: u0,
          start-date: start-date,
          end-date: end-date,
          is-active: true,
          created-by: tx-sender,
          creation-date: stacks-block-height,
          total-deliveries: u0
        }
      )
      
      ;; Initialize campaign stats
      (map-set campaign-stats
        { campaign-id: new-campaign-id }
        {
          total-verified-deliveries: u0,
          total-impact-tokens-generated: u0,
          success-rate: u0,
          last-delivery-date: none
        }
      )
      
      (ok new-campaign-id)
    )
  )
)

;; Update campaign status
(define-public (update-campaign-status (campaign-id uint) (is-active bool))
  (let (
    (campaign-info (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR-CAMPAIGN-NOT-FOUND))
  )
    (begin
      ;; Only campaign creator or admin can update
      (asserts! (or (is-eq tx-sender (get created-by campaign-info)) 
                    (is-eq tx-sender (var-get contract-admin))) ERR-NOT-AUTHORIZED)
      
      (map-set campaigns
        { campaign-id: campaign-id }
        (merge campaign-info { is-active: is-active })
      )
      
      (ok true)
    )
  )
)

;; Delivery Management Functions

;; Submit delivery proof
(define-public (submit-delivery-proof
  (campaign-id uint)
  (ngo-id uint)
  (beneficiary-id uint)
  (aid-amount uint)
  (aid-value uint)
  (delivery-location (string-ascii 200))
  (proof-hash (string-ascii 64))
  (notes (string-ascii 300))
)
  (let (
    (campaign-info (unwrap! (map-get? campaigns { campaign-id: campaign-id }) ERR-CAMPAIGN-NOT-FOUND))
    (new-delivery-id (+ (var-get delivery-counter) u1))
    (current-deliveries (get total-deliveries campaign-info))
  )
    (begin
      (asserts! (get is-active campaign-info) ERR-CAMPAIGN-INACTIVE)
      (asserts! (<= stacks-block-height (get end-date campaign-info)) ERR-CAMPAIGN-EXPIRED)
      (asserts! (> aid-amount u0) ERR-INVALID-AMOUNT)
      (asserts! (> aid-value u0) ERR-INVALID-AMOUNT)
      
      ;; Update counters
      (var-set delivery-counter new-delivery-id)
      
      ;; Create delivery record
      (map-set deliveries
        { delivery-id: new-delivery-id }
        {
          campaign-id: campaign-id,
          ngo-id: ngo-id,
          beneficiary-id: beneficiary-id,
          aid-amount: aid-amount,
          aid-value: aid-value,
          delivery-date: stacks-block-height,
          delivery-location: delivery-location,
          proof-hash: proof-hash,
          ngo-signature: true,
          beneficiary-signature: false,
          verifier-signature: false,
          verifier-principal: none,
          is-verified: false,
          verification-date: none,
          impact-tokens-issued: u0,
          notes: notes
        }
      )
      
      ;; Add to campaign deliveries lookup
      (map-set campaign-deliveries
        { campaign-id: campaign-id, delivery-index: current-deliveries }
        { delivery-id: new-delivery-id }
      )
      
      ;; Update campaign total deliveries
      (map-set campaigns
        { campaign-id: campaign-id }
        (merge campaign-info {
          total-deliveries: (+ current-deliveries u1),
          current-distributed: (+ (get current-distributed campaign-info) aid-value)
        })
      )
      
      (ok new-delivery-id)
    )
  )
)

;; Beneficiary confirms delivery receipt
(define-public (confirm-delivery-receipt (delivery-id uint))
  (let (
    (delivery-info (unwrap! (map-get? deliveries { delivery-id: delivery-id }) ERR-DELIVERY-NOT-FOUND))
  )
    (begin
      ;; Note: In practice, we would verify the beneficiary identity
      ;; For this implementation, we assume authorized beneficiary confirmation
      (asserts! (not (get beneficiary-signature delivery-info)) ERR-ALREADY-VERIFIED)
      
      (map-set deliveries
        { delivery-id: delivery-id }
        (merge delivery-info { beneficiary-signature: true })
      )
      
      (ok true)
    )
  )
)

;; Independent verifier confirms delivery
(define-public (verify-delivery (delivery-id uint))
  (let (
    (delivery-info (unwrap! (map-get? deliveries { delivery-id: delivery-id }) ERR-DELIVERY-NOT-FOUND))
    (verifier-info (map-get? verified-verifiers { verifier: tx-sender }))
  )
    (begin
      ;; Check if caller is a verified verifier
      (asserts! (is-some verifier-info) ERR-NOT-AUTHORIZED)
      (asserts! (get is-verified (unwrap! verifier-info ERR-NOT-AUTHORIZED)) ERR-NOT-AUTHORIZED)
      (asserts! (not (get verifier-signature delivery-info)) ERR-ALREADY-VERIFIED)
      
      ;; Update delivery with verifier signature
      (map-set deliveries
        { delivery-id: delivery-id }
        (merge delivery-info {
          verifier-signature: true,
          verifier-principal: (some tx-sender)
        })
      )
      
      ;; Check if all signatures are present to complete verification
      (if (and (get ngo-signature delivery-info)
               (get beneficiary-signature delivery-info)
               true) ;; verifier-signature is now true
        (begin
          (try! (complete-verification delivery-id))
          (ok true)
        )
        (ok false)
      )
    )
  )
)

;; Complete verification and issue tokens (internal function)
(define-private (complete-verification (delivery-id uint))
  (let (
    (delivery-info (unwrap! (map-get? deliveries { delivery-id: delivery-id }) ERR-DELIVERY-NOT-FOUND))
    (campaign-info (unwrap! (map-get? campaigns { campaign-id: (get campaign-id delivery-info) }) ERR-CAMPAIGN-NOT-FOUND))
    (campaign-stats-info (unwrap! (map-get? campaign-stats { campaign-id: (get campaign-id delivery-info) }) ERR-CAMPAIGN-NOT-FOUND))
    ;; Calculate impact tokens based on aid value (1:1 ratio for simplicity)
    (impact-tokens (get aid-value delivery-info))
  )
    (begin
      ;; Mark delivery as verified
      (map-set deliveries
        { delivery-id: delivery-id }
        (merge delivery-info {
          is-verified: true,
          verification-date: (some stacks-block-height),
          impact-tokens-issued: impact-tokens
        })
      )
      
      ;; Update campaign statistics
      (map-set campaign-stats
        { campaign-id: (get campaign-id delivery-info) }
        (merge campaign-stats-info {
          total-verified-deliveries: (+ (get total-verified-deliveries campaign-stats-info) u1),
          total-impact-tokens-generated: (+ (get total-impact-tokens-generated campaign-stats-info) impact-tokens),
          last-delivery-date: (some stacks-block-height),
          success-rate: (/ (* (+ (get total-verified-deliveries campaign-stats-info) u1) u100) 
                          (get total-deliveries campaign-info))
        })
      )
      
      ;; Note: In practice, we would call the impact-registry contract to mint tokens
      ;; For this standalone implementation, we record the tokens that should be issued
      
      (ok true)
    )
  )
)

;; Emergency Functions

;; Dispute delivery (admin only)
(define-public (dispute-delivery (delivery-id uint) (reason (string-ascii 300)))
  (let (
    (delivery-info (unwrap! (map-get? deliveries { delivery-id: delivery-id }) ERR-DELIVERY-NOT-FOUND))
  )
    (begin
      (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
      
      ;; Reset delivery verification status
      (map-set deliveries
        { delivery-id: delivery-id }
        (merge delivery-info {
          is-verified: false,
          verification-date: none,
          notes: reason
        })
      )
      
      (ok true)
    )
  )
)

;; Read-only Functions

;; Get campaign information
(define-read-only (get-campaign-info (campaign-id uint))
  (map-get? campaigns { campaign-id: campaign-id })
)

;; Get delivery information
(define-read-only (get-delivery-info (delivery-id uint))
  (map-get? deliveries { delivery-id: delivery-id })
)

;; Get campaign statistics
(define-read-only (get-campaign-stats (campaign-id uint))
  (map-get? campaign-stats { campaign-id: campaign-id })
)

;; Get delivery by campaign and index
(define-read-only (get-campaign-delivery (campaign-id uint) (delivery-index uint))
  (map-get? campaign-deliveries { campaign-id: campaign-id, delivery-index: delivery-index })
)

;; Check if delivery is fully verified
(define-read-only (is-delivery-verified (delivery-id uint))
  (match (map-get? deliveries { delivery-id: delivery-id })
    delivery-info (ok (get is-verified delivery-info))
    ERR-DELIVERY-NOT-FOUND
  )
)

;; Get delivery status (signature status)
(define-read-only (get-delivery-status (delivery-id uint))
  (match (map-get? deliveries { delivery-id: delivery-id })
    delivery-info (ok {
      ngo-signature: (get ngo-signature delivery-info),
      beneficiary-signature: (get beneficiary-signature delivery-info),
      verifier-signature: (get verifier-signature delivery-info),
      is-verified: (get is-verified delivery-info)
    })
    ERR-DELIVERY-NOT-FOUND
  )
)

;; Calculate campaign impact
(define-read-only (get-campaign-impact (campaign-id uint))
  (match (map-get? campaign-stats { campaign-id: campaign-id })
    stats-info (ok (get total-impact-tokens-generated stats-info))
    ERR-CAMPAIGN-NOT-FOUND
  )
)

;; Check if verifier is authorized
(define-read-only (is-verifier-authorized (verifier principal))
  (match (map-get? verified-verifiers { verifier: verifier })
    verifier-info (ok (get is-verified verifier-info))
    (ok false)
  )
)

;; Get contract admin
(define-read-only (get-contract-admin)
  (var-get contract-admin)
)

;; Get total campaigns
(define-read-only (get-total-campaigns)
  (var-get campaign-counter)
)

;; Get total deliveries
(define-read-only (get-total-deliveries)
  (var-get delivery-counter)
)

;; Get campaign completion rate
(define-read-only (get-campaign-completion-rate (campaign-id uint))
  (match (map-get? campaigns { campaign-id: campaign-id })
    campaign-info
      (match (map-get? campaign-stats { campaign-id: campaign-id })
        stats-info
          (if (> (get target-beneficiaries campaign-info) u0)
            (ok (/ (* (get total-verified-deliveries stats-info) u100) (get target-beneficiaries campaign-info)))
            (ok u0)
          )
        ERR-CAMPAIGN-NOT-FOUND
      )
    ERR-CAMPAIGN-NOT-FOUND
  )
)

;; Get delivery impact tokens
(define-read-only (get-delivery-impact-tokens (delivery-id uint))
  (match (map-get? deliveries { delivery-id: delivery-id })
    delivery-info (ok (get impact-tokens-issued delivery-info))
    ERR-DELIVERY-NOT-FOUND
  )
)

;; title: aid-verification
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

