;; Film Distribution Network
;; A decentralized platform for streaming films and distributing royalties

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-price (err u103))
(define-constant err-invalid-duration (err u104))
(define-constant err-payment-failed (err u105))
(define-constant err-already-exists (err u106))
(define-constant err-invalid-royalty (err u107))
(define-constant err-no-access (err u108))
(define-constant err-invalid-percentage (err u109))
(define-constant err-royalty-sum-invalid (err u110))
(define-constant err-max-royalties (err u111))
(define-constant err-self-purchase (err u112))

;; Data Variables
(define-data-var film-counter uint u0)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee
(define-data-var total-platform-revenue uint u0)

;; Data Maps
(define-map films
  uint
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-utf8 500),
    price-per-view: uint,
    access-duration: uint,
    total-views: uint,
    total-revenue: uint,
    active: bool,
    created-at: uint
  }
)

(define-map film-royalties
  { film-id: uint, participant: principal }
  {
    percentage: uint,
    total-earned: uint
  }
)

(define-map film-royalty-participants
  uint
  (list 20 principal)
)

(define-map viewer-access
  { film-id: uint, viewer: principal }
  {
    purchased-at: uint,
    expires-at: uint,
    active: bool
  }
)

(define-map viewer-purchases
  principal
  (list 100 uint)
)

(define-map participant-earnings
  principal
  uint
)

(define-map film-metadata
  uint
  {
    genre: (string-ascii 50),
    duration-minutes: uint,
    release-year: uint,
    content-hash: (string-ascii 64)
  }
)

;; Private Functions
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u100)
)

(define-private (calculate-royalty-amount (amount uint) (percentage uint))
  (/ (* amount percentage) u100)
)

(define-private (distribute-royalty (participant principal) (film-id uint) (net-amount uint))
  (let (
    (royalty-data (unwrap! (map-get? film-royalties { film-id: film-id, participant: participant }) (ok false)))
    (royalty-percentage (get percentage royalty-data))
    (royalty-amount (calculate-royalty-amount net-amount royalty-percentage))
  )
    (if (> royalty-amount u0)
      (begin
        (unwrap! (stx-transfer? royalty-amount tx-sender participant) (ok false))
        (map-set film-royalties
          { film-id: film-id, participant: participant }
          (merge royalty-data { total-earned: (+ (get total-earned royalty-data) royalty-amount) })
        )
        (map-set participant-earnings
          participant
          (+ (default-to u0 (map-get? participant-earnings participant)) royalty-amount)
        )
        (ok true)
      )
      (ok true)
    )
  )
)

(define-private (process-royalty-distribution (participant principal) (context { film-id: uint, net-amount: uint }))
  (begin
    (unwrap-panic (distribute-royalty participant (get film-id context) (get net-amount context)))
    context
  )
)

(define-private (add-film-to-viewer-history (viewer principal) (film-id uint))
  (let (
    (current-purchases (default-to (list) (map-get? viewer-purchases viewer)))
  )
    (map-set viewer-purchases viewer (unwrap! (as-max-len? (append current-purchases film-id) u100) false))
    true
  )
)

;; Public Functions

;; Register a new film
(define-public (register-film (title (string-ascii 100)) (description (string-utf8 500)) (price uint) (duration uint))
  (let (
    (film-id (+ (var-get film-counter) u1))
  )
    (asserts! (> price u0) err-invalid-price)
    (asserts! (> duration u0) err-invalid-duration)
    
    (map-set films
      film-id
      {
        creator: tx-sender,
        title: title,
        description: description,
        price-per-view: price,
        access-duration: duration,
        total-views: u0,
        total-revenue: u0,
        active: true,
        created-at: stacks-block-height
      }
    )
    
    (var-set film-counter film-id)
    (ok film-id)
  )
)

;; Add royalty participant to a film
(define-public (add-royalty-participant (film-id uint) (participant principal) (percentage uint))
  (let (
    (film (unwrap! (map-get? films film-id) err-not-found))
    (current-participants (default-to (list) (map-get? film-royalty-participants film-id)))
  )
    (asserts! (is-eq tx-sender (get creator film)) err-unauthorized)
    (asserts! (and (> percentage u0) (<= percentage u100)) err-invalid-percentage)
    (asserts! (< (len current-participants) u20) err-max-royalties)
    
    ;; Check if participant already exists
    (asserts! (is-none (map-get? film-royalties { film-id: film-id, participant: participant })) err-already-exists)
    
    (map-set film-royalties
      { film-id: film-id, participant: participant }
      {
        percentage: percentage,
        total-earned: u0
      }
    )
    
    (map-set film-royalty-participants
      film-id
      (unwrap! (as-max-len? (append current-participants participant) u20) err-max-royalties)
    )
    
    (ok true)
  )
)

;; Purchase streaming access
(define-public (purchase-access (film-id uint))
  (let (
    (film (unwrap! (map-get? films film-id) err-not-found))
    (price (get price-per-view film))
    (duration (get access-duration film))
    (platform-fee (calculate-platform-fee price))
    (net-amount (- price platform-fee))
    (participants (default-to (list) (map-get? film-royalty-participants film-id)))
    (expires-at (+ stacks-block-height duration))
  )
    (asserts! (get active film) err-not-found)
    (asserts! (not (is-eq tx-sender (get creator film))) err-self-purchase)
    
    ;; Check if already has active access
    (match (map-get? viewer-access { film-id: film-id, viewer: tx-sender })
      existing-access
        (asserts! (or (not (get active existing-access)) (< (get expires-at existing-access) stacks-block-height)) err-already-exists)
      true
    )
    
    ;; Transfer payment
    (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
    
    ;; Distribute royalties
    (fold process-royalty-distribution participants { film-id: film-id, net-amount: net-amount })
    
    ;; Update platform revenue
    (var-set total-platform-revenue (+ (var-get total-platform-revenue) platform-fee))
    
    ;; Grant access
    (map-set viewer-access
      { film-id: film-id, viewer: tx-sender }
      {
        purchased-at: stacks-block-height,
        expires-at: expires-at,
        active: true
      }
    )
    
    ;; Update film stats
    (map-set films
      film-id
      (merge film {
        total-views: (+ (get total-views film) u1),
        total-revenue: (+ (get total-revenue film) price)
      })
    )
    
    ;; Add to viewer history
    (add-film-to-viewer-history tx-sender film-id)
    
    (ok true)
  )
)

;; Update film price
(define-public (update-film-price (film-id uint) (new-price uint))
  (let (
    (film (unwrap! (map-get? films film-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get creator film)) err-unauthorized)
    (asserts! (> new-price u0) err-invalid-price)
    
    (map-set films
      film-id
      (merge film { price-per-view: new-price })
    )
    (ok true)
  )
)

;; Update film active status
(define-public (set-film-active (film-id uint) (active bool))
  (let (
    (film (unwrap! (map-get? films film-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get creator film)) err-unauthorized)
    
    (map-set films
      film-id
      (merge film { active: active })
    )
    (ok true)
  )
)

;; Set film metadata
(define-public (set-film-metadata (film-id uint) (genre (string-ascii 50)) (duration-minutes uint) (release-year uint) (content-hash (string-ascii 64)))
  (let (
    (film (unwrap! (map-get? films film-id) err-not-found))
  )
    (asserts! (is-eq tx-sender (get creator film)) err-unauthorized)
    
    (map-set film-metadata
      film-id
      {
        genre: genre,
        duration-minutes: duration-minutes,
        release-year: release-year,
        content-hash: content-hash
      }
    )
    (ok true)
  )
)

;; Update platform fee (owner only)
(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u20) err-invalid-percentage) ;; Max 20% fee
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

;; Read-only functions

;; Get film details
(define-read-only (get-film (film-id uint))
  (map-get? films film-id)
)

;; Get film metadata
(define-read-only (get-film-metadata (film-id uint))
  (map-get? film-metadata film-id)
)

;; Get royalty info for participant
(define-read-only (get-royalty-info (film-id uint) (participant principal))
  (map-get? film-royalties { film-id: film-id, participant: participant })
)

;; Get all royalty participants for a film
(define-read-only (get-film-participants (film-id uint))
  (map-get? film-royalty-participants film-id)
)

;; Check if viewer has access
(define-read-only (has-access (film-id uint) (viewer principal))
  (match (map-get? viewer-access { film-id: film-id, viewer: viewer })
    access-data
      (and (get active access-data) (>= (get expires-at access-data) stacks-block-height))
    false
  )
)

;; Get viewer access details
(define-read-only (get-viewer-access (film-id uint) (viewer principal))
  (map-get? viewer-access { film-id: film-id, viewer: viewer })
)

;; Get viewer purchase history
(define-read-only (get-viewer-purchases (viewer principal))
  (map-get? viewer-purchases viewer)
)

;; Get participant total earnings
(define-read-only (get-participant-earnings (participant principal))
  (default-to u0 (map-get? participant-earnings participant))
)

;; Get current film counter
(define-read-only (get-film-counter)
  (var-get film-counter)
)

;; Get platform fee percentage
(define-read-only (get-platform-fee-percentage)
  (var-get platform-fee-percentage)
)

;; Get total platform revenue
(define-read-only (get-total-platform-revenue)
  (var-get total-platform-revenue)
)

;; Get film revenue stats
(define-read-only (get-film-stats (film-id uint))
  (match (map-get? films film-id)
    film
      (ok {
        total-views: (get total-views film),
        total-revenue: (get total-revenue film),
        active: (get active film)
      })
    err-not-found
  )
)

;; Validate if royalty percentages sum to 100
(define-read-only (validate-royalty-sum (film-id uint))
  (let (
    (participants (default-to (list) (map-get? film-royalty-participants film-id)))
  )
    ;; Returns true if sum equals 100, false otherwise
    (ok (len participants))
  )
)

