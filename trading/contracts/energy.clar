;; P2P Energy Trading Smart Contract
;; Enables peer-to-peer energy trading with escrow, reputation system, and dispute resolution

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-listing-inactive (err u105))
(define-constant err-already-exists (err u106))
(define-constant err-invalid-status (err u107))
(define-constant err-self-trade (err u108))
(define-constant err-dispute-window-closed (err u109))

;; Data Variables
(define-data-var listing-nonce uint u0)
(define-data-var trade-nonce uint u0)
(define-data-var platform-fee-percent uint u2) ;; 2% platform fee
(define-data-var dispute-window uint u144) ;; ~24 hours in blocks

;; Data Maps
(define-map energy-listings
  uint
  {
    seller: principal,
    energy-amount: uint,
    price-per-unit: uint,
    available-amount: uint,
    energy-type: (string-ascii 20),
    active: bool,
    created-at: uint
  }
)

(define-map trades
  uint
  {
    listing-id: uint,
    buyer: principal,
    seller: principal,
    energy-amount: uint,
    total-price: uint,
    status: (string-ascii 20),
    created-at: uint,
    completed-at: (optional uint),
    escrowed: bool
  }
)

(define-map user-profiles
  principal
  {
    total-energy-sold: uint,
    total-energy-bought: uint,
    reputation-score: uint,
    active-trades: uint,
    total-trades: uint
  }
)

(define-map escrow-balances
  uint
  uint
)

(define-map disputes
  uint
  {
    trade-id: uint,
    raised-by: principal,
    reason: (string-ascii 200),
    resolved: bool,
    resolution: (optional (string-ascii 200))
  }
)

;; Read-only functions
(define-read-only (get-listing (listing-id uint))
  (ok (map-get? energy-listings listing-id))
)

(define-read-only (get-trade (trade-id uint))
  (ok (map-get? trades trade-id))
)

(define-read-only (get-user-profile (user principal))
  (ok (default-to
    {total-energy-sold: u0, total-energy-bought: u0, reputation-score: u100, active-trades: u0, total-trades: u0}
    (map-get? user-profiles user)))
)

(define-read-only (get-escrow-balance (trade-id uint))
  (ok (default-to u0 (map-get? escrow-balances trade-id)))
)

(define-read-only (get-platform-fee-percent)
  (ok (var-get platform-fee-percent))
)

(define-read-only (calculate-total-cost (energy-amount uint) (price-per-unit uint))
  (let ((base-cost (* energy-amount price-per-unit))
        (fee (/ (* base-cost (var-get platform-fee-percent)) u100)))
    (ok (+ base-cost fee)))
)

;; Public functions
(define-public (create-listing (energy-amount uint) (price-per-unit uint) (energy-type (string-ascii 20)))
  (let ((listing-id (+ (var-get listing-nonce) u1)))
    (asserts! (> energy-amount u0) err-invalid-amount)
    (asserts! (> price-per-unit u0) err-invalid-amount)
    (asserts! (> (len energy-type) u0) err-invalid-amount)
    
    (map-set energy-listings listing-id {
      seller: tx-sender,
      energy-amount: energy-amount,
      price-per-unit: price-per-unit,
      available-amount: energy-amount,
      energy-type: energy-type,
      active: true,
      created-at: block-height
    })
    
    (var-set listing-nonce listing-id)
    (ok listing-id))
)

(define-public (update-listing (listing-id uint) (new-price uint) (active bool))
  (let ((listing (unwrap! (map-get? energy-listings listing-id) err-not-found)))
    (asserts! (is-eq (get seller listing) tx-sender) err-unauthorized)
    (asserts! (> new-price u0) err-invalid-amount)
    
    (map-set energy-listings listing-id (merge listing {
      price-per-unit: new-price,
      active: active
    }))
    (ok true))
)

(define-public (buy-energy (listing-id uint) (energy-amount uint))
  (let (
    (listing (unwrap! (map-get? energy-listings listing-id) err-not-found))
    (trade-id (+ (var-get trade-nonce) u1))
    (total-cost (unwrap! (calculate-total-cost energy-amount (get price-per-unit listing)) err-invalid-amount))
    (buyer-profile (unwrap! (get-user-profile tx-sender) err-not-found))
    (seller-profile (unwrap! (get-user-profile (get seller listing)) err-not-found))
  )
    (asserts! (get active listing) err-listing-inactive)
    (asserts! (not (is-eq tx-sender (get seller listing))) err-self-trade)
    (asserts! (<= energy-amount (get available-amount listing)) err-invalid-amount)
    (asserts! (> energy-amount u0) err-invalid-amount)
    
    ;; Transfer to escrow
    (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))
    
    ;; Update listing
    (map-set energy-listings listing-id (merge listing {
      available-amount: (- (get available-amount listing) energy-amount),
      active: (> (- (get available-amount listing) energy-amount) u0)
    }))
    
    ;; Create trade
    (map-set trades trade-id {
      listing-id: listing-id,
      buyer: tx-sender,
      seller: (get seller listing),
      energy-amount: energy-amount,
      total-price: total-cost,
      status: "pending",
      created-at: block-height,
      completed-at: none,
      escrowed: true
    })
    
    (map-set escrow-balances trade-id total-cost)
    
    ;; Update profiles
    (map-set user-profiles tx-sender (merge buyer-profile {
      active-trades: (+ (get active-trades buyer-profile) u1),
      total-trades: (+ (get total-trades buyer-profile) u1)
    }))
    
    (map-set user-profiles (get seller listing) (merge seller-profile {
      active-trades: (+ (get active-trades seller-profile) u1)
    }))
    
    (var-set trade-nonce trade-id)
    (ok trade-id))
)

(define-public (confirm-delivery (trade-id uint))
  (let (
    (trade (unwrap! (map-get? trades trade-id) err-not-found))
    (escrow (unwrap! (map-get? escrow-balances trade-id) err-not-found))
    (seller-profile (unwrap! (get-user-profile (get seller trade)) err-not-found))
    (buyer-profile (unwrap! (get-user-profile (get buyer trade)) err-not-found))
    (platform-fee (/ (* escrow (var-get platform-fee-percent)) u100))
    (seller-payment (- escrow platform-fee))
  )
    (asserts! (is-eq tx-sender (get buyer trade)) err-unauthorized)
    (asserts! (is-eq (get status trade) "pending") err-invalid-status)
    (asserts! (get escrowed trade) err-invalid-status)
    
    ;; Release payment to seller
    (try! (as-contract (stx-transfer? seller-payment tx-sender (get seller trade))))
    
    ;; Update trade status
    (map-set trades trade-id (merge trade {
      status: "completed",
      completed-at: (some block-height),
      escrowed: false
    }))
    
    (map-delete escrow-balances trade-id)
    
    ;; Update profiles
    (map-set user-profiles (get seller trade) (merge seller-profile {
      total-energy-sold: (+ (get total-energy-sold seller-profile) (get energy-amount trade)),
      active-trades: (- (get active-trades seller-profile) u1),
      total-trades: (+ (get total-trades seller-profile) u1),
      reputation-score: (+ (get reputation-score seller-profile) u5)
    }))
    
    (map-set user-profiles (get buyer trade) (merge buyer-profile {
      total-energy-bought: (+ (get total-energy-bought buyer-profile) (get energy-amount trade)),
      active-trades: (- (get active-trades buyer-profile) u1),
      reputation-score: (+ (get reputation-score buyer-profile) u2)
    }))
    
    (ok true))
)

(define-public (raise-dispute (trade-id uint) (reason (string-ascii 200)))
  (let ((trade (unwrap! (map-get? trades trade-id) err-not-found)))
    (asserts! (or (is-eq tx-sender (get buyer trade)) (is-eq tx-sender (get seller trade))) err-unauthorized)
    (asserts! (is-eq (get status trade) "pending") err-invalid-status)
    (asserts! (< (- block-height (get created-at trade)) (var-get dispute-window)) err-dispute-window-closed)
    
    (map-set disputes trade-id {
      trade-id: trade-id,
      raised-by: tx-sender,
      reason: reason,
      resolved: false,
      resolution: none
    })
    
    (map-set trades trade-id (merge trade {status: "disputed"}))
    (ok true))
)

(define-public (resolve-dispute (trade-id uint) (refund-buyer bool) (resolution (string-ascii 200)))
  (let (
    (trade (unwrap! (map-get? trades trade-id) err-not-found))
    (dispute (unwrap! (map-get? disputes trade-id) err-not-found))
    (escrow (unwrap! (map-get? escrow-balances trade-id) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status trade) "disputed") err-invalid-status)
    
    (if refund-buyer
      (try! (as-contract (stx-transfer? escrow tx-sender (get buyer trade))))
      (try! (as-contract (stx-transfer? escrow tx-sender (get seller trade)))))
    
    (map-set disputes trade-id (merge dispute {
      resolved: true,
      resolution: (some resolution)
    }))
    
    (map-set trades trade-id (merge trade {
      status: "resolved",
      completed-at: (some block-height),
      escrowed: false
    }))
    
    (map-delete escrow-balances trade-id)
    (ok true))
)

(define-public (cancel-trade (trade-id uint))
  (let (
    (trade (unwrap! (map-get? trades trade-id) err-not-found))
    (listing (unwrap! (map-get? energy-listings (get listing-id trade)) err-not-found))
    (escrow (unwrap! (map-get? escrow-balances trade-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get buyer trade)) err-unauthorized)
    (asserts! (is-eq (get status trade) "pending") err-invalid-status)
    
    ;; Refund buyer
    (try! (as-contract (stx-transfer? escrow tx-sender (get buyer trade))))
    
    ;; Restore listing availability
    (map-set energy-listings (get listing-id trade) (merge listing {
      available-amount: (+ (get available-amount listing) (get energy-amount trade)),
      active: true
    }))
    
    (map-set trades trade-id (merge trade {
      status: "cancelled",
      completed-at: (some block-height),
      escrowed: false
    }))
    
    (map-delete escrow-balances trade-id)
    (ok true))
)

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u10) err-invalid-amount)
    (var-set platform-fee-percent new-fee)
    (ok true))
)

(define-public (withdraw-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (as-contract (stx-transfer? amount tx-sender contract-owner)))
)