;; Photography Licensing Smart Contract
;; A comprehensive system for licensing and managing photography rights

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-price (err u104))
(define-constant err-insufficient-payment (err u105))
(define-constant err-expired (err u106))
(define-constant err-inactive (err u107))
(define-constant err-transfer-failed (err u108))
(define-constant err-invalid-duration (err u109))
(define-constant err-invalid-license-type (err u110))
(define-constant err-invalid-input (err u111))

;; License types
(define-constant license-personal u1)
(define-constant license-commercial u2)
(define-constant license-editorial u3)
(define-constant license-exclusive u4)

;; Data Variables
(define-data-var photo-nonce uint u0)
(define-data-var license-nonce uint u0)
(define-data-var platform-fee-percent uint u5) ;; 5% platform fee
(define-data-var total-revenue uint u0)

;; Data Maps
(define-map photos
  uint
  {
    photographer: principal,
    title: (string-ascii 100),
    description: (string-utf8 500),
    ipfs-hash: (string-ascii 64),
    thumbnail-hash: (string-ascii 64),
    personal-price: uint,
    commercial-price: uint,
    editorial-price: uint,
    exclusive-price: uint,
    active: bool,
    created-at: uint,
    total-licenses: uint
  }
)

(define-map licenses
  uint
  {
    photo-id: uint,
    licensee: principal,
    license-type: uint,
    price-paid: uint,
    start-block: uint,
    duration-blocks: uint,
    active: bool,
    exclusive: bool
  }
)

(define-map photographer-stats
  principal
  {
    total-photos: uint,
    total-earnings: uint,
    active-licenses: uint
  }
)

(define-map user-licenses
  {user: principal, photo-id: uint}
  (list 50 uint)
)

(define-map photo-exclusive-license
  uint
  (optional uint)
)

;; Read-only functions
(define-read-only (get-photo (photo-id uint))
  (map-get? photos photo-id)
)

(define-read-only (get-license (license-id uint))
  (map-get? licenses license-id)
)

(define-read-only (get-photographer-stats (photographer principal))
  (default-to 
    {total-photos: u0, total-earnings: u0, active-licenses: u0}
    (map-get? photographer-stats photographer)
  )
)

(define-read-only (get-user-licenses (user principal) (photo-id uint))
  (default-to (list) (map-get? user-licenses {user: user, photo-id: photo-id}))
)

(define-read-only (get-platform-fee)
  (var-get platform-fee-percent)
)

(define-read-only (get-total-revenue)
  (var-get total-revenue)
)

(define-read-only (is-license-valid (license-id uint))
  (match (map-get? licenses license-id)
    license-data
      (and 
        (get active license-data)
        (< block-height (+ (get start-block license-data) (get duration-blocks license-data)))
      )
    false
  )
)

(define-read-only (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percent)) u100)
)

(define-read-only (has-exclusive-license (photo-id uint))
  (is-some (map-get? photo-exclusive-license photo-id))
)

;; Input validation functions
(define-private (is-valid-string-ascii (input (string-ascii 100)))
  (> (len input) u0)
)

(define-private (is-valid-string-utf8 (input (string-utf8 500)))
  (> (len input) u0)
)

(define-private (is-valid-hash (input (string-ascii 64)))
  (and (> (len input) u0) (<= (len input) u64))
)

;; Private functions
(define-private (update-photographer-stats (photographer principal) (earnings uint) (photo-delta int) (license-delta int))
  (let (
    (current-stats (get-photographer-stats photographer))
    (new-total-photos (if (>= photo-delta 0)
      (+ (get total-photos current-stats) (to-uint photo-delta))
      (- (get total-photos current-stats) (to-uint (* photo-delta -1)))
    ))
    (new-active-licenses (if (>= license-delta 0)
      (+ (get active-licenses current-stats) (to-uint license-delta))
      (- (get active-licenses current-stats) (to-uint (* license-delta -1)))
    ))
  )
    (map-set photographer-stats photographer {
      total-photos: new-total-photos,
      total-earnings: (+ (get total-earnings current-stats) earnings),
      active-licenses: new-active-licenses
    })
  )
)

(define-private (add-user-license (user principal) (photo-id uint) (license-id uint))
  (let (
    (current-licenses (get-user-licenses user photo-id))
    (updated-licenses (unwrap! (as-max-len? (append current-licenses license-id) u50) false))
  )
    (map-set user-licenses {user: user, photo-id: photo-id} updated-licenses)
  )
)

;; Public functions
(define-public (register-photo 
  (title (string-ascii 100))
  (description (string-utf8 500))
  (ipfs-hash (string-ascii 64))
  (thumbnail-hash (string-ascii 64))
  (personal-price uint)
  (commercial-price uint)
  (editorial-price uint)
  (exclusive-price uint)
)
  (let (
    (photo-id (+ (var-get photo-nonce) u1))
  )
    ;; Input validation
    (asserts! (is-valid-string-ascii title) err-invalid-input)
    (asserts! (is-valid-string-utf8 description) err-invalid-input)
    (asserts! (is-valid-hash ipfs-hash) err-invalid-input)
    (asserts! (is-valid-hash thumbnail-hash) err-invalid-input)
    (asserts! (> personal-price u0) err-invalid-price)
    (asserts! (> commercial-price u0) err-invalid-price)
    (asserts! (> editorial-price u0) err-invalid-price)
    (asserts! (> exclusive-price u0) err-invalid-price)
    
    (map-set photos photo-id {
      photographer: tx-sender,
      title: title,
      description: description,
      ipfs-hash: ipfs-hash,
      thumbnail-hash: thumbnail-hash,
      personal-price: personal-price,
      commercial-price: commercial-price,
      editorial-price: editorial-price,
      exclusive-price: exclusive-price,
      active: true,
      created-at: block-height,
      total-licenses: u0
    })
    
    (var-set photo-nonce photo-id)
    (update-photographer-stats tx-sender u0 1 0)
    (ok photo-id)
  )
)

(define-public (purchase-license (photo-id uint) (license-type uint) (duration-blocks uint))
  (let (
    (photo (unwrap! (map-get? photos photo-id) err-not-found))
    (license-price (if (is-eq license-type license-personal)
      (get personal-price photo)
      (if (is-eq license-type license-commercial)
        (get commercial-price photo)
        (if (is-eq license-type license-editorial)
          (get editorial-price photo)
          (if (is-eq license-type license-exclusive)
            (get exclusive-price photo)
            u0
          )
        )
      )
    ))
    (platform-fee (calculate-platform-fee license-price))
    (photographer-payment (- license-price platform-fee))
    (license-id (+ (var-get license-nonce) u1))
    (is-exclusive (is-eq license-type license-exclusive))
  )
    (asserts! (get active photo) err-inactive)
    (asserts! (> license-price u0) err-invalid-license-type)
    (asserts! (> duration-blocks u0) err-invalid-duration)
    (asserts! (not (has-exclusive-license photo-id)) err-unauthorized)
    
    (try! (stx-transfer? license-price tx-sender (as-contract tx-sender)))
    (try! (as-contract (stx-transfer? photographer-payment tx-sender (get photographer photo))))
    
    (map-set licenses license-id {
      photo-id: photo-id,
      licensee: tx-sender,
      license-type: license-type,
      price-paid: license-price,
      start-block: block-height,
      duration-blocks: duration-blocks,
      active: true,
      exclusive: is-exclusive
    })
    
    (map-set photos photo-id (merge photo {total-licenses: (+ (get total-licenses photo) u1)}))
    
    (if is-exclusive
      (map-set photo-exclusive-license photo-id (some license-id))
      true
    )
    
    (var-set license-nonce license-id)
    (var-set total-revenue (+ (var-get total-revenue) platform-fee))
    (update-photographer-stats (get photographer photo) photographer-payment 0 1)
    (add-user-license tx-sender photo-id license-id)
    
    (ok license-id)
  )
)

(define-public (update-photo-status (photo-id uint) (active bool))
  (let (
    (photo (unwrap! (map-get? photos photo-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get photographer photo)) err-unauthorized)
    (map-set photos photo-id (merge photo {active: active}))
    (ok true)
  )
)

(define-public (update-photo-prices 
  (photo-id uint)
  (personal-price uint)
  (commercial-price uint)
  (editorial-price uint)
  (exclusive-price uint)
)
  (let (
    (photo (unwrap! (map-get? photos photo-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get photographer photo)) err-unauthorized)
    (asserts! (> personal-price u0) err-invalid-price)
    (asserts! (> commercial-price u0) err-invalid-price)
    (asserts! (> editorial-price u0) err-invalid-price)
    (asserts! (> exclusive-price u0) err-invalid-price)
    
    (map-set photos photo-id (merge photo {
      personal-price: personal-price,
      commercial-price: commercial-price,
      editorial-price: editorial-price,
      exclusive-price: exclusive-price
    }))
    (ok true)
  )
)

(define-public (revoke-license (license-id uint))
  (let (
    (license (unwrap! (map-get? licenses license-id) err-not-found))
    (photo (unwrap! (map-get? photos (get photo-id license)) err-not-found))
  )
    (asserts! (is-eq tx-sender (get photographer photo)) err-unauthorized)
    (asserts! (get active license) err-inactive)
    
    (map-set licenses license-id (merge license {active: false}))
    
    (if (get exclusive license)
      (map-delete photo-exclusive-license (get photo-id license))
      true
    )
    
    (update-photographer-stats (get photographer photo) u0 0 -1)
    (ok true)
  )
)

(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u20) err-invalid-price)
    (var-set platform-fee-percent new-fee)
    (ok true)
  )
)

(define-public (withdraw-platform-revenue (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get total-revenue)) err-insufficient-payment)
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (var-set total-revenue (- (var-get total-revenue) amount))
    (ok true)
  )
)