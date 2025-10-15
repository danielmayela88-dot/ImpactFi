;; ImpactFi - Impact Registry Smart Contract
;; This contract manages NGO registration, beneficiary management, and Impact Token issuance

;; Constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NGO-NOT-FOUND (err u101))
(define-constant ERR-NGO-ALREADY-EXISTS (err u102))
(define-constant ERR-NGO-NOT-APPROVED (err u103))
(define-constant ERR-BENEFICIARY-NOT-FOUND (err u104))
(define-constant ERR-INVALID-AMOUNT (err u105))
(define-constant ERR-INSUFFICIENT-BALANCE (err u106))
(define-constant ERR-ALREADY-APPROVED (err u107))
(define-constant ERR-INVALID-REPUTATION (err u108))

;; Contract owner/admin
(define-data-var contract-admin principal tx-sender)

;; NGO counter for unique IDs
(define-data-var ngo-counter uint u0)

;; Beneficiary counter for unique IDs
(define-data-var beneficiary-counter uint u0)

;; NGO Registration Data Structure
(define-map ngos
  { ngo-id: uint }
  {
    name: (string-ascii 100),
    description: (string-ascii 500),
    contact-info: (string-ascii 200),
    registration-date: uint,
    total-impact-tokens: uint,
    reputation-score: uint,
    is-approved: bool,
    registered-by: principal,
    approval-date: (optional uint)
  }
)

;; NGO Principal Mapping (for quick lookup by principal)
(define-map ngo-principals
  { ngo-principal: principal }
  { ngo-id: uint }
)

;; Beneficiary Registration Data Structure
(define-map beneficiaries
  { beneficiary-id: uint }
  {
    name: (string-ascii 100),
    location: (string-ascii 200),
    contact-info: (string-ascii 200),
    registration-date: uint,
    total-aid-received: uint,
    registered-by-ngo: uint,
    is-verified: bool
  }
)

;; Impact Token Balances
(define-map impact-token-balances
  { holder: principal }
  { balance: uint }
)

;; Impact Token Supply
(define-data-var total-impact-token-supply uint u0)

;; Impact Token Metadata
(define-data-var token-name (string-ascii 32) "ImpactFi Impact Token")
(define-data-var token-symbol (string-ascii 10) "IMPACT")
(define-data-var token-decimals uint u6)

;; Admin Functions

;; Set new contract admin
(define-public (set-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
    (var-set contract-admin new-admin)
    (ok true)
  )
)

;; Approve NGO registration
(define-public (approve-ngo (ngo-id uint))
  (let (
    (ngo-info (unwrap! (map-get? ngos { ngo-id: ngo-id }) ERR-NGO-NOT-FOUND))
  )
    (begin
      (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
      (asserts! (not (get is-approved ngo-info)) ERR-ALREADY-APPROVED)
      (map-set ngos
        { ngo-id: ngo-id }
        (merge ngo-info {
          is-approved: true,
          approval-date: (some stacks-block-height)
        })
      )
      (ok true)
    )
  )
)

;; Update NGO reputation score
(define-public (update-ngo-reputation (ngo-id uint) (new-score uint))
  (let (
    (ngo-info (unwrap! (map-get? ngos { ngo-id: ngo-id }) ERR-NGO-NOT-FOUND))
  )
    (begin
      (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
      (asserts! (<= new-score u100) ERR-INVALID-REPUTATION)
      (map-set ngos
        { ngo-id: ngo-id }
        (merge ngo-info { reputation-score: new-score })
      )
      (ok true)
    )
  )
)

;; NGO Functions

;; Register new NGO
(define-public (register-ngo (name (string-ascii 100)) (description (string-ascii 500)) (contact-info (string-ascii 200)))
  (let (
    (new-ngo-id (+ (var-get ngo-counter) u1))
  )
    (begin
      ;; Check if NGO principal already registered
      (asserts! (is-none (map-get? ngo-principals { ngo-principal: tx-sender })) ERR-NGO-ALREADY-EXISTS)
      
      ;; Update counter
      (var-set ngo-counter new-ngo-id)
      
      ;; Store NGO information
      (map-set ngos
        { ngo-id: new-ngo-id }
        {
          name: name,
          description: description,
          contact-info: contact-info,
          registration-date: stacks-block-height,
          total-impact-tokens: u0,
          reputation-score: u50, ;; Starting reputation score
          is-approved: false,
          registered-by: tx-sender,
          approval-date: none
        }
      )
      
      ;; Map principal to NGO ID
      (map-set ngo-principals
        { ngo-principal: tx-sender }
        { ngo-id: new-ngo-id }
      )
      
      (ok new-ngo-id)
    )
  )
)

;; Update NGO information (only by registered NGO)
(define-public (update-ngo-info (description (string-ascii 500)) (contact-info (string-ascii 200)))
  (let (
    (ngo-mapping (unwrap! (map-get? ngo-principals { ngo-principal: tx-sender }) ERR-NGO-NOT-FOUND))
    (ngo-id (get ngo-id ngo-mapping))
    (ngo-info (unwrap! (map-get? ngos { ngo-id: ngo-id }) ERR-NGO-NOT-FOUND))
  )
    (begin
      (map-set ngos
        { ngo-id: ngo-id }
        (merge ngo-info {
          description: description,
          contact-info: contact-info
        })
      )
      (ok true)
    )
  )
)

;; Beneficiary Functions

;; Add beneficiary (only approved NGOs)
(define-public (add-beneficiary (name (string-ascii 100)) (location (string-ascii 200)) (contact-info (string-ascii 200)))
  (let (
    (ngo-mapping (unwrap! (map-get? ngo-principals { ngo-principal: tx-sender }) ERR-NGO-NOT-FOUND))
    (ngo-id (get ngo-id ngo-mapping))
    (ngo-info (unwrap! (map-get? ngos { ngo-id: ngo-id }) ERR-NGO-NOT-FOUND))
    (new-beneficiary-id (+ (var-get beneficiary-counter) u1))
  )
    (begin
      ;; Only approved NGOs can add beneficiaries
      (asserts! (get is-approved ngo-info) ERR-NGO-NOT-APPROVED)
      
      ;; Update beneficiary counter
      (var-set beneficiary-counter new-beneficiary-id)
      
      ;; Store beneficiary information
      (map-set beneficiaries
        { beneficiary-id: new-beneficiary-id }
        {
          name: name,
          location: location,
          contact-info: contact-info,
          registration-date: stacks-block-height,
          total-aid-received: u0,
          registered-by-ngo: ngo-id,
          is-verified: false
        }
      )
      
      (ok new-beneficiary-id)
    )
  )
)

;; Verify beneficiary (admin only)
(define-public (verify-beneficiary (beneficiary-id uint))
  (let (
    (beneficiary-info (unwrap! (map-get? beneficiaries { beneficiary-id: beneficiary-id }) ERR-BENEFICIARY-NOT-FOUND))
  )
    (begin
      (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
      (map-set beneficiaries
        { beneficiary-id: beneficiary-id }
        (merge beneficiary-info { is-verified: true })
      )
      (ok true)
    )
  )
)

;; Impact Token Functions

;; Mint Impact Tokens (only contract admin for verified aid delivery)
(define-public (mint-impact-tokens (recipient principal) (amount uint) (ngo-id uint))
  (let (
    (current-balance (default-to u0 (get balance (map-get? impact-token-balances { holder: recipient }))))
    (ngo-info (unwrap! (map-get? ngos { ngo-id: ngo-id }) ERR-NGO-NOT-FOUND))
  )
    (begin
      (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
      (asserts! (> amount u0) ERR-INVALID-AMOUNT)
      (asserts! (get is-approved ngo-info) ERR-NGO-NOT-APPROVED)
      
      ;; Update recipient balance
      (map-set impact-token-balances
        { holder: recipient }
        { balance: (+ current-balance amount) }
      )
      
      ;; Update total supply
      (var-set total-impact-token-supply (+ (var-get total-impact-token-supply) amount))
      
      ;; Update NGO's total impact tokens
      (map-set ngos
        { ngo-id: ngo-id }
        (merge ngo-info {
          total-impact-tokens: (+ (get total-impact-tokens ngo-info) amount)
        })
      )
      
      (ok amount)
    )
  )
)

;; Transfer Impact Tokens
(define-public (transfer-impact-tokens (recipient principal) (amount uint))
  (let (
    (sender-balance (default-to u0 (get balance (map-get? impact-token-balances { holder: tx-sender }))))
    (recipient-balance (default-to u0 (get balance (map-get? impact-token-balances { holder: recipient }))))
  )
    (begin
      (asserts! (>= sender-balance amount) ERR-INSUFFICIENT-BALANCE)
      (asserts! (> amount u0) ERR-INVALID-AMOUNT)
      
      ;; Update sender balance
      (map-set impact-token-balances
        { holder: tx-sender }
        { balance: (- sender-balance amount) }
      )
      
      ;; Update recipient balance
      (map-set impact-token-balances
        { holder: recipient }
        { balance: (+ recipient-balance amount) }
      )
      
      (ok amount)
    )
  )
)

;; Read-only Functions

;; Get NGO information
(define-read-only (get-ngo-info (ngo-id uint))
  (map-get? ngos { ngo-id: ngo-id })
)

;; Get NGO ID by principal
(define-read-only (get-ngo-id-by-principal (ngo-principal principal))
  (map-get? ngo-principals { ngo-principal: ngo-principal })
)

;; Get beneficiary information
(define-read-only (get-beneficiary-info (beneficiary-id uint))
  (map-get? beneficiaries { beneficiary-id: beneficiary-id })
)

;; Get Impact Token balance
(define-read-only (get-impact-token-balance (holder principal))
  (default-to u0 (get balance (map-get? impact-token-balances { holder: holder })))
)

;; Get total Impact Token supply
(define-read-only (get-total-impact-token-supply)
  (var-get total-impact-token-supply)
)

;; Get token metadata
(define-read-only (get-token-name)
  (var-get token-name)
)

(define-read-only (get-token-symbol)
  (var-get token-symbol)
)

(define-read-only (get-token-decimals)
  (var-get token-decimals)
)

;; Get contract admin
(define-read-only (get-contract-admin)
  (var-get contract-admin)
)

;; Get total registered NGOs
(define-read-only (get-total-ngos)
  (var-get ngo-counter)
)

;; Get total registered beneficiaries
(define-read-only (get-total-beneficiaries)
  (var-get beneficiary-counter)
)

;; Get NGO's total impact delivered
(define-read-only (get-total-impact (ngo-id uint))
  (match (map-get? ngos { ngo-id: ngo-id })
    ngo-info (ok (get total-impact-tokens ngo-info))
    ERR-NGO-NOT-FOUND
  )
)

;; Check if NGO is approved
(define-read-only (is-ngo-approved (ngo-id uint))
  (match (map-get? ngos { ngo-id: ngo-id })
    ngo-info (ok (get is-approved ngo-info))
    ERR-NGO-NOT-FOUND
  )
)

;; Check if beneficiary is verified
(define-read-only (is-beneficiary-verified (beneficiary-id uint))
  (match (map-get? beneficiaries { beneficiary-id: beneficiary-id })
    beneficiary-info (ok (get is-verified beneficiary-info))
    ERR-BENEFICIARY-NOT-FOUND
  )
)

;; title: impact-registry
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

