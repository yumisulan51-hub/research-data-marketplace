;; Research Data Access Marketplace
;; A decentralized platform for tokenized access to academic and scientific datasets

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-price (err u103))
(define-constant err-invalid-duration (err u104))
(define-constant err-dataset-inactive (err u105))
(define-constant err-license-expired (err u106))
(define-constant err-insufficient-payment (err u107))
(define-constant err-already-registered (err u108))
(define-constant err-invalid-access-type (err u109))
(define-constant err-transfer-failed (err u110))
(define-constant err-license-inactive (err u111))
(define-constant err-cannot-renew (err u112))
(define-constant err-already-has-access (err u113))

;; Data Variables
(define-data-var dataset-counter uint u0)
(define-data-var license-counter uint u0)
(define-data-var platform-fee-percent uint u5)
(define-data-var platform-revenue uint u0)
(define-data-var min-dataset-price uint u1000000)
(define-data-var max-access-duration uint u31536000)

;; Access Type Constants
(define-constant access-type-permanent "permanent")
(define-constant access-type-subscription "subscription")
(define-constant access-type-single-use "single-use")

;; Data Maps
(define-map datasets
  { dataset-id: uint }
  {
    owner: principal,
    title: (string-utf8 256),
    metadata-uri: (string-ascii 256),
    price: uint,
    access-duration: uint,
    access-type: (string-ascii 12),
    is-active: bool,
    category: (string-ascii 50),
    created-at: uint,
    updated-at: uint
  }
)

(define-map access-licenses
  { license-id: uint }
  {
    dataset-id: uint,
    purchaser: principal,
    purchase-time: uint,
    expiration-time: uint,
    is-active: bool,
    is-transferable: bool,
    access-count: uint
  }
)

(define-map user-dataset-access
  { user: principal, dataset-id: uint }
  { license-id: uint, has-access: bool }
)

(define-map dataset-statistics
  { dataset-id: uint }
  {
    total-purchases: uint,
    total-revenue: uint,
    active-licenses: uint,
    total-accesses: uint
  }
)

(define-map dataset-revenue
  { dataset-id: uint, owner: principal }
  { withdrawable-amount: uint }
)

;; Private Functions
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percent)) u100)
)

(define-private (calculate-owner-revenue (amount uint))
  (- amount (calculate-platform-fee amount))
)

(define-private (is-access-expired (expiration-time uint))
  (> stacks-block-height expiration-time)
)

(define-private (get-current-time)
  stacks-block-height
)

(define-private (increment-dataset-counter)
  (let ((current (var-get dataset-counter)))
    (var-set dataset-counter (+ current u1))
    current
  )
)

(define-private (increment-license-counter)
  (let ((current (var-get license-counter)))
    (var-set license-counter (+ current u1))
    current
  )
)

;; Read-Only Functions
(define-read-only (get-dataset-info (dataset-id uint))
  (ok (map-get? datasets { dataset-id: dataset-id }))
)

(define-read-only (get-license-info (license-id uint))
  (ok (map-get? access-licenses { license-id: license-id }))
)

(define-read-only (get-dataset-stats (dataset-id uint))
  (ok (map-get? dataset-statistics { dataset-id: dataset-id }))
)

(define-read-only (get-user-access (user principal) (dataset-id uint))
  (ok (map-get? user-dataset-access { user: user, dataset-id: dataset-id }))
)

(define-read-only (check-access-validity (user principal) (dataset-id uint))
  (let (
    (access-info (map-get? user-dataset-access { user: user, dataset-id: dataset-id }))
  )
    (match access-info
      access-data
        (let (
          (license-info (unwrap! (map-get? access-licenses { license-id: (get license-id access-data) }) (ok false)))
        )
          (ok (and 
            (get is-active license-info)
            (get has-access access-data)
            (not (is-access-expired (get expiration-time license-info)))
          ))
        )
      (ok false)
    )
  )
)

(define-read-only (calculate-purchase-cost (dataset-id uint))
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) err-not-found))
    (price (get price dataset))
    (platform-fee (calculate-platform-fee price))
  )
    (ok { total-cost: price, platform-fee: platform-fee, owner-revenue: (calculate-owner-revenue price) })
  )
)

(define-read-only (get-dataset-revenue (dataset-id uint) (owner principal))
  (ok (map-get? dataset-revenue { dataset-id: dataset-id, owner: owner }))
)

(define-read-only (get-platform-revenue)
  (ok (var-get platform-revenue))
)

(define-read-only (get-dataset-counter)
  (ok (var-get dataset-counter))
)

(define-read-only (get-license-counter)
  (ok (var-get license-counter))
)

;; Public Functions
(define-public (register-dataset 
  (title (string-utf8 256))
  (metadata-uri (string-ascii 256))
  (price uint)
  (access-duration uint)
  (access-type (string-ascii 12))
  (category (string-ascii 50))
)
  (let (
    (dataset-id (increment-dataset-counter))
    (current-time (get-current-time))
  )
    (asserts! (>= price (var-get min-dataset-price)) err-invalid-price)
    (asserts! (<= access-duration (var-get max-access-duration)) err-invalid-duration)
    (asserts! 
      (or 
        (is-eq access-type access-type-permanent)
        (or (is-eq access-type access-type-subscription) (is-eq access-type access-type-single-use))
      )
      err-invalid-access-type
    )
    
    (map-set datasets
      { dataset-id: dataset-id }
      {
        owner: tx-sender,
        title: title,
        metadata-uri: metadata-uri,
        price: price,
        access-duration: access-duration,
        access-type: access-type,
        is-active: true,
        category: category,
        created-at: current-time,
        updated-at: current-time
      }
    )
    
    (map-set dataset-statistics
      { dataset-id: dataset-id }
      {
        total-purchases: u0,
        total-revenue: u0,
        active-licenses: u0,
        total-accesses: u0
      }
    )
    
    (ok dataset-id)
  )
)

(define-public (purchase-access (dataset-id uint))
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) err-not-found))
    (price (get price dataset))
    (platform-fee (calculate-platform-fee price))
    (owner-revenue (calculate-owner-revenue price))
    (license-id (increment-license-counter))
    (current-time (get-current-time))
    (expiration-time (+ current-time (get access-duration dataset)))
    (stats (unwrap! (map-get? dataset-statistics { dataset-id: dataset-id }) err-not-found))
    (existing-access (map-get? user-dataset-access { user: tx-sender, dataset-id: dataset-id }))
  )
    (asserts! (get is-active dataset) err-dataset-inactive)
    (asserts! (is-none existing-access) err-already-has-access)
    
    (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
    
    (map-set access-licenses
      { license-id: license-id }
      {
        dataset-id: dataset-id,
        purchaser: tx-sender,
        purchase-time: current-time,
        expiration-time: expiration-time,
        is-active: true,
        is-transferable: false,
        access-count: u0
      }
    )
    
    (map-set user-dataset-access
      { user: tx-sender, dataset-id: dataset-id }
      { license-id: license-id, has-access: true }
    )
    
    (map-set dataset-statistics
      { dataset-id: dataset-id }
      {
        total-purchases: (+ (get total-purchases stats) u1),
        total-revenue: (+ (get total-revenue stats) price),
        active-licenses: (+ (get active-licenses stats) u1),
        total-accesses: (get total-accesses stats)
      }
    )
    
    (let (
      (current-revenue (default-to { withdrawable-amount: u0 } 
        (map-get? dataset-revenue { dataset-id: dataset-id, owner: (get owner dataset) })))
    )
      (map-set dataset-revenue
        { dataset-id: dataset-id, owner: (get owner dataset) }
        { withdrawable-amount: (+ (get withdrawable-amount current-revenue) owner-revenue) }
      )
    )
    
    (var-set platform-revenue (+ (var-get platform-revenue) platform-fee))
    
    (ok license-id)
  )
)

(define-public (verify-access (dataset-id uint))
  (let (
    (access-info (unwrap! (map-get? user-dataset-access { user: tx-sender, dataset-id: dataset-id }) err-unauthorized))
    (license-info (unwrap! (map-get? access-licenses { license-id: (get license-id access-info) }) err-not-found))
  )
    (asserts! (get is-active license-info) err-license-inactive)
    (asserts! (get has-access access-info) err-unauthorized)
    (asserts! (not (is-access-expired (get expiration-time license-info))) err-license-expired)
    
    (map-set access-licenses
      { license-id: (get license-id access-info) }
      (merge license-info { access-count: (+ (get access-count license-info) u1) })
    )
    
    (ok true)
  )
)

(define-public (renew-subscription (dataset-id uint))
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) err-not-found))
    (access-info (unwrap! (map-get? user-dataset-access { user: tx-sender, dataset-id: dataset-id }) err-unauthorized))
    (license-info (unwrap! (map-get? access-licenses { license-id: (get license-id access-info) }) err-not-found))
    (price (get price dataset))
    (platform-fee (calculate-platform-fee price))
    (owner-revenue (calculate-owner-revenue price))
    (current-time (get-current-time))
    (new-expiration (+ current-time (get access-duration dataset)))
  )
    (asserts! (is-eq (get access-type dataset) access-type-subscription) err-cannot-renew)
    (asserts! (get is-active dataset) err-dataset-inactive)
    
    (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
    
    (map-set access-licenses
      { license-id: (get license-id access-info) }
      (merge license-info { 
        expiration-time: new-expiration,
        is-active: true
      })
    )
    
    (let (
      (current-revenue (default-to { withdrawable-amount: u0 } 
        (map-get? dataset-revenue { dataset-id: dataset-id, owner: (get owner dataset) })))
    )
      (map-set dataset-revenue
        { dataset-id: dataset-id, owner: (get owner dataset) }
        { withdrawable-amount: (+ (get withdrawable-amount current-revenue) owner-revenue) }
      )
    )
    
    (var-set platform-revenue (+ (var-get platform-revenue) platform-fee))
    
    (ok true)
  )
)

(define-public (transfer-license (license-id uint) (recipient principal))
  (let (
    (license-info (unwrap! (map-get? access-licenses { license-id: license-id }) err-not-found))
    (dataset-id (get dataset-id license-info))
  )
    (asserts! (is-eq tx-sender (get purchaser license-info)) err-unauthorized)
    (asserts! (get is-transferable license-info) err-unauthorized)
    (asserts! (get is-active license-info) err-license-inactive)
    
    (map-delete user-dataset-access { user: tx-sender, dataset-id: dataset-id })
    
    (map-set user-dataset-access
      { user: recipient, dataset-id: dataset-id }
      { license-id: license-id, has-access: true }
    )
    
    (map-set access-licenses
      { license-id: license-id }
      (merge license-info { purchaser: recipient })
    )
    
    (ok true)
  )
)

(define-public (revoke-license (license-id uint))
  (let (
    (license-info (unwrap! (map-get? access-licenses { license-id: license-id }) err-not-found))
    (dataset (unwrap! (map-get? datasets { dataset-id: (get dataset-id license-info) }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get owner dataset)) err-unauthorized)
    
    (map-set access-licenses
      { license-id: license-id }
      (merge license-info { is-active: false })
    )
    
    (map-set user-dataset-access
      { user: (get purchaser license-info), dataset-id: (get dataset-id license-info) }
      { license-id: license-id, has-access: false }
    )
    
    (ok true)
  )
)

(define-public (update-dataset-price (dataset-id uint) (new-price uint))
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get owner dataset)) err-unauthorized)
    (asserts! (>= new-price (var-get min-dataset-price)) err-invalid-price)
    
    (map-set datasets
      { dataset-id: dataset-id }
      (merge dataset { 
        price: new-price,
        updated-at: (get-current-time)
      })
    )
    
    (ok true)
  )
)

(define-public (toggle-dataset-status (dataset-id uint))
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get owner dataset)) err-unauthorized)
    
    (map-set datasets
      { dataset-id: dataset-id }
      (merge dataset { 
        is-active: (not (get is-active dataset)),
        updated-at: (get-current-time)
      })
    )
    
    (ok true)
  )
)

(define-public (withdraw-revenue (dataset-id uint))
  (let (
    (dataset (unwrap! (map-get? datasets { dataset-id: dataset-id }) err-not-found))
    (revenue-info (unwrap! (map-get? dataset-revenue { dataset-id: dataset-id, owner: tx-sender }) err-not-found))
    (amount (get withdrawable-amount revenue-info))
  )
    (asserts! (is-eq tx-sender (get owner dataset)) err-unauthorized)
    (asserts! (> amount u0) err-insufficient-payment)
    
    (try! (as-contract (stx-transfer? amount tx-sender (get owner dataset))))
    
    (map-set dataset-revenue
      { dataset-id: dataset-id, owner: tx-sender }
      { withdrawable-amount: u0 }
    )
    
    (ok amount)
  )
)

(define-public (withdraw-platform-revenue)
  (let (
    (amount (var-get platform-revenue))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-insufficient-payment)
    
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    
    (var-set platform-revenue u0)
    
    (ok amount)
  )
)

(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u20) err-invalid-price)
    (var-set platform-fee-percent new-fee)
    (ok true)
  )
)

(define-public (update-min-price (new-min uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set min-dataset-price new-min)
    (ok true)
  )
)


