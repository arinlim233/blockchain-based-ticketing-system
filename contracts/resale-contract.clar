;; Resale Contract Smart Contract
;; Smart contract to allow secure ticket resales with capped pricing

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-TICKET (err u201))
(define-constant ERR-TICKET-NOT-FOR-SALE (err u202))
(define-constant ERR-PRICE-TOO-HIGH (err u203))
(define-constant ERR-INSUFFICIENT-FUNDS (err u204))
(define-constant ERR-ALREADY-LISTED (err u205))
(define-constant ERR-NOT-TICKET-OWNER (err u206))
(define-constant ERR-CANNOT-BUY-OWN-TICKET (err u207))
(define-constant ERR-TICKET-ALREADY-USED (err u208))
(define-constant ERR-EVENT-ENDED (err u209))
(define-constant ERR-TRANSFERS-NOT-ALLOWED (err u210))
(define-constant ERR-INVALID-PRICE (err u211))
(define-constant ERR-ESCROW-FAILED (err u212))
(define-constant ERR-LISTING-EXPIRED (err u213))
(define-constant ERR-INVALID-MULTIPLIER (err u214))

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant DEFAULT-PRICE-CAP-MULTIPLIER u150) ;; 1.5x original price
(define-constant MAX-PRICE-CAP-MULTIPLIER u300) ;; 3x original price
(define-constant PLATFORM-FEE-RATE u200) ;; 2% = 200 basis points
(define-constant LISTING-DURATION u144) ;; ~24 hours in blocks (assuming 10 min blocks)

;; Data variables
(define-data-var next-listing-id uint u1)
(define-data-var global-price-cap-multiplier uint DEFAULT-PRICE-CAP-MULTIPLIER)
(define-data-var total-platform-fees uint u0)

;; Resale listing structure
(define-map resale-listings 
  uint 
  {
    ticket-id: uint,
    seller: principal,
    price: uint,
    original-price: uint,
    created-at: uint,
    expires-at: uint,
    is-active: bool
  }
)

;; Ticket to listing mapping for quick lookups
(define-map ticket-listings uint uint)

;; User listing history
(define-map user-listings principal (list 50 uint))

;; Escrow for pending transactions
(define-map pending-escrows 
  uint 
  {
    buyer: principal,
    amount: uint,
    created-at: uint
  }
)

;; Market statistics
(define-map market-stats 
  uint ;; event-id
  {
    total-listings: uint,
    completed-sales: uint,
    total-volume: uint,
    average-price: uint
  }
)

;; Event-specific price caps
(define-map event-price-caps uint uint)

;; Administrative functions

;; Update global price cap multiplier
(define-public (update-global-price-cap (new-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (>= new-multiplier u100) ERR-INVALID-MULTIPLIER) ;; At least 1x
    (asserts! (<= new-multiplier MAX-PRICE-CAP-MULTIPLIER) ERR-INVALID-MULTIPLIER)
    (ok (var-set global-price-cap-multiplier new-multiplier))
  )
)

;; Set event-specific price cap
(define-public (set-event-price-cap (event-id uint) (multiplier uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (>= multiplier u100) ERR-INVALID-MULTIPLIER)
    (asserts! (<= multiplier MAX-PRICE-CAP-MULTIPLIER) ERR-INVALID-MULTIPLIER)
    (ok (map-set event-price-caps event-id multiplier))
  )
)

;; Withdraw platform fees
(define-public (withdraw-platform-fees (amount uint))
  (let
    (
      (available-fees (var-get total-platform-fees))
    )
    (begin
      (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
      (asserts! (<= amount available-fees) ERR-INSUFFICIENT-FUNDS)
      
      (var-set total-platform-fees (- available-fees amount))
      (try! (stx-transfer? amount tx-sender CONTRACT-OWNER))
      (ok amount)
    )
  )
)

;; Core resale functions

;; List a ticket for resale
(define-public (list-for-resale 
    (ticket-id uint) 
    (price uint)
    (ticket-registry-contract principal)
  )
  (let
    (
      (listing-id (var-get next-listing-id))
      (current-height stacks-block-height)
      (expires-at (+ stacks-block-height LISTING-DURATION))
    )
    (begin
      ;; Verify ticket ownership and get ticket details
      ;; Note: In a real implementation, this would make a contract call
      ;; to the ticket registry contract to verify ownership
      
      ;; Basic validations
      (asserts! (> price u0) ERR-INVALID-PRICE)
      (asserts! (is-none (map-get? ticket-listings ticket-id)) ERR-ALREADY-LISTED)
      
      ;; Create listing
      (map-set resale-listings listing-id {
        ticket-id: ticket-id,
        seller: tx-sender,
        price: price,
        original-price: price, ;; This would be fetched from ticket registry
        created-at: current-height,
        expires-at: expires-at,
        is-active: true
      })
      
      ;; Map ticket to listing
      (map-set ticket-listings ticket-id listing-id)
      
      ;; Update user listings
      (let
        (
          (user-listing-list (default-to (list) (map-get? user-listings tx-sender)))
        )
        (map-set user-listings tx-sender 
          (unwrap! (as-max-len? (append user-listing-list listing-id) u50) ERR-ALREADY-LISTED)
        )
      )
      
      (var-set next-listing-id (+ listing-id u1))
      (ok listing-id)
    )
  )
)

;; Purchase a ticket from resale market
(define-public (purchase-resale 
    (listing-id uint)
    (ticket-registry-contract principal)
  )
  (let
    (
      (listing (unwrap! (map-get? resale-listings listing-id) ERR-TICKET-NOT-FOR-SALE))
      (current-height stacks-block-height)
      (seller (get seller listing))
      (price (get price listing))
      (platform-fee (/ (* price PLATFORM-FEE-RATE) u10000))
      (seller-amount (- price platform-fee))
    )
    (begin
      ;; Validation checks
      (asserts! (get is-active listing) ERR-TICKET-NOT-FOR-SALE)
      (asserts! (< current-height (get expires-at listing)) ERR-LISTING-EXPIRED)
      (asserts! (not (is-eq tx-sender seller)) ERR-CANNOT-BUY-OWN-TICKET)
      
      ;; Validate price cap (simplified - would check actual original price from registry)
      (let
        (
          (original-price (get original-price listing))
          (price-cap-multiplier (default-to (var-get global-price-cap-multiplier) 
                                           (map-get? event-price-caps u1))) ;; Simplified
          (max-price (/ (* original-price price-cap-multiplier) u100))
        )
        (asserts! (<= price max-price) ERR-PRICE-TOO-HIGH)
      )
      
      ;; Transfer funds from buyer to seller and platform
      (try! (stx-transfer? seller-amount tx-sender seller))
      (try! (stx-transfer? platform-fee tx-sender (as-contract tx-sender)))
      
      ;; Update platform fee tracking
      (var-set total-platform-fees (+ (var-get total-platform-fees) platform-fee))
      
      ;; Mark listing as inactive
      (map-set resale-listings listing-id 
        (merge listing { is-active: false })
      )
      
      ;; Remove ticket from active listings
      (map-delete ticket-listings (get ticket-id listing))
      
      ;; Update market statistics (simplified)
      (let
        (
          (event-id u1) ;; This would be fetched from ticket registry
          (current-stats (default-to 
            { total-listings: u0, completed-sales: u0, total-volume: u0, average-price: u0 }
            (map-get? market-stats event-id)
          ))
          (new-completed-sales (+ (get completed-sales current-stats) u1))
          (new-total-volume (+ (get total-volume current-stats) price))
          (new-average-price (/ new-total-volume new-completed-sales))
        )
        (map-set market-stats event-id {
          total-listings: (get total-listings current-stats),
          completed-sales: new-completed-sales,
          total-volume: new-total-volume,
          average-price: new-average-price
        })
      )
      
      (ok {
        ticket-id: (get ticket-id listing),
        price: price,
        seller: seller,
        buyer: tx-sender
      })
    )
  )
)

;; Cancel a resale listing
(define-public (cancel-listing (listing-id uint))
  (let
    (
      (listing (unwrap! (map-get? resale-listings listing-id) ERR-TICKET-NOT-FOR-SALE))
    )
    (begin
      ;; Only seller or contract owner can cancel
      (asserts! (or (is-eq tx-sender (get seller listing))
                   (is-eq tx-sender CONTRACT-OWNER))
               ERR-NOT-AUTHORIZED)
      (asserts! (get is-active listing) ERR-TICKET-NOT-FOR-SALE)
      
      ;; Mark listing as inactive
      (map-set resale-listings listing-id 
        (merge listing { is-active: false })
      )
      
      ;; Remove from ticket listings mapping
      (map-delete ticket-listings (get ticket-id listing))
      
      (ok true)
    )
  )
)

;; Update listing price
(define-public (update-listing-price (listing-id uint) (new-price uint))
  (let
    (
      (listing (unwrap! (map-get? resale-listings listing-id) ERR-TICKET-NOT-FOR-SALE))
    )
    (begin
      (asserts! (is-eq tx-sender (get seller listing)) ERR-NOT-AUTHORIZED)
      (asserts! (get is-active listing) ERR-TICKET-NOT-FOR-SALE)
      (asserts! (> new-price u0) ERR-INVALID-PRICE)
      
      ;; Validate price cap
      (let
        (
          (original-price (get original-price listing))
          (price-cap-multiplier (default-to (var-get global-price-cap-multiplier) 
                                           (map-get? event-price-caps u1)))
          (max-price (/ (* original-price price-cap-multiplier) u100))
        )
        (asserts! (<= new-price max-price) ERR-PRICE-TOO-HIGH)
      )
      
      ;; Update listing price
      (map-set resale-listings listing-id 
        (merge listing { price: new-price })
      )
      
      (ok true)
    )
  )
)

;; Extend listing duration
(define-public (extend-listing (listing-id uint))
  (let
    (
      (listing (unwrap! (map-get? resale-listings listing-id) ERR-TICKET-NOT-FOR-SALE))
      (new-expires-at (+ stacks-block-height LISTING-DURATION))
    )
    (begin
      (asserts! (is-eq tx-sender (get seller listing)) ERR-NOT-AUTHORIZED)
      (asserts! (get is-active listing) ERR-TICKET-NOT-FOR-SALE)
      
      ;; Update expiration
      (map-set resale-listings listing-id 
        (merge listing { expires-at: new-expires-at })
      )
      
      (ok new-expires-at)
    )
  )
)

;; Read-only functions

;; Get listing details
(define-read-only (get-listing-details (listing-id uint))
  (map-get? resale-listings listing-id)
)

;; Get active listings for a ticket
(define-read-only (get-ticket-listing (ticket-id uint))
  (match (map-get? ticket-listings ticket-id)
    listing-id (map-get? resale-listings listing-id)
    none
  )
)

;; Get user's listings
(define-read-only (get-user-listings (user principal))
  (default-to (list) (map-get? user-listings user))
)

;; Check if resale is valid (price within cap)
(define-read-only (validate-resale (ticket-id uint) (price uint) (original-price uint))
  (let
    (
      (price-cap-multiplier (default-to (var-get global-price-cap-multiplier) 
                                       (map-get? event-price-caps u1)))
      (max-price (/ (* original-price price-cap-multiplier) u100))
    )
    (<= price max-price)
  )
)

;; Get market statistics for an event
(define-read-only (get-market-stats (event-id uint))
  (default-to 
    { total-listings: u0, completed-sales: u0, total-volume: u0, average-price: u0 }
    (map-get? market-stats event-id)
  )
)

;; Get price cap for an event
(define-read-only (get-price-cap-multiplier (event-id uint))
  (default-to (var-get global-price-cap-multiplier) (map-get? event-price-caps event-id))
)

;; Calculate maximum resale price
(define-read-only (calculate-max-price (original-price uint) (event-id uint))
  (let
    (
      (multiplier (get-price-cap-multiplier event-id))
    )
    (/ (* original-price multiplier) u100)
  )
)

;; Get global price cap multiplier
(define-read-only (get-global-price-cap)
  (var-get global-price-cap-multiplier)
)

;; Get total platform fees collected
(define-read-only (get-total-platform-fees)
  (var-get total-platform-fees)
)

;; Get next listing ID
(define-read-only (get-next-listing-id)
  (var-get next-listing-id)
)

;; Check if a listing is expired
(define-read-only (is-listing-expired (listing-id uint))
  (match (map-get? resale-listings listing-id)
    listing (>= stacks-block-height (get expires-at listing))
    true
  )
)

;; Get active listings count (simplified implementation)
(define-read-only (get-active-listings-count)
  u0 ;; Simplified - would require iteration through all listings
)

;; Emergency functions

;; Emergency pause all listings (contract owner only)
(define-public (emergency-pause-all)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    ;; In a full implementation, this would iterate through active listings
    ;; and pause them. For this example, we'll just return success.
    (ok true)
  )
)

;; Get contract info
(define-read-only (get-contract-info)
  {
    total-listings: (- (var-get next-listing-id) u1),
    total-fees: (var-get total-platform-fees),
    global-price-cap: (var-get global-price-cap-multiplier),
    platform-fee-rate: PLATFORM-FEE-RATE
  }
)

;; title: resale-contract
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

