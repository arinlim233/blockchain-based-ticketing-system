;; Ticket Registry Smart Contract
;; Smart contract to mint and verify authentic event tickets

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-EVENT (err u101))
(define-constant ERR-EVENT-NOT-ACTIVE (err u102))
(define-constant ERR-TICKET-NOT-FOUND (err u103))
(define-constant ERR-TICKET-ALREADY-USED (err u104))
(define-constant ERR-INVALID-OWNER (err u105))
(define-constant ERR-SOLD-OUT (err u106))
(define-constant ERR-INVALID-PRICE (err u107))
(define-constant ERR-EVENT-ENDED (err u108))
(define-constant ERR-TRANSFER-NOT-ALLOWED (err u109))
(define-constant ERR-INVALID-CAPACITY (err u110))

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-TICKET-ID u999999)
(define-constant MAX-EVENT-CAPACITY u100000)

;; Event status definitions
(define-constant EVENT-ACTIVE u1)
(define-constant EVENT-PAUSED u2)
(define-constant EVENT-CANCELLED u3)
(define-constant EVENT-ENDED u4)

;; Data variables
(define-data-var next-event-id uint u1)
(define-data-var next-ticket-id uint u1)
(define-data-var platform-fee-rate uint u250) ;; 2.5% = 250 basis points

;; Event data structure
(define-map events 
  uint 
  {
    name: (string-utf8 100),
    description: (string-utf8 500),
    organizer: principal,
    venue: (string-utf8 200),
    date: uint,
    capacity: uint,
    tickets-sold: uint,
    ticket-price: uint,
    status: uint,
    transfers-allowed: bool,
    created-at: uint
  }
)

;; Ticket data structure
(define-map tickets 
  uint 
  {
    event-id: uint,
    owner: principal,
    seat-info: (string-utf8 50),
    purchase-price: uint,
    is-used: bool,
    created-at: uint,
    last-transfer: uint
  }
)

;; Event organizer permissions
(define-map event-organizers principal bool)

;; Ticket ownership tracking
(define-map user-tickets principal (list 100 uint))

;; Event ticket lists
(define-map event-ticket-list uint (list 1000 uint))

;; Revenue tracking
(define-map event-revenue uint uint)
(define-map organizer-earnings principal uint)

;; NFT trait implementation for tickets
(define-non-fungible-token event-ticket uint)

;; Administrative functions

;; Grant organizer permissions
(define-public (grant-organizer-role (organizer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-set event-organizers organizer true))
  )
)

;; Revoke organizer permissions
(define-public (revoke-organizer-role (organizer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-delete event-organizers organizer))
  )
)

;; Update platform fee rate
(define-public (update-platform-fee (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-rate u1000) ERR-INVALID-PRICE) ;; Max 10%
    (ok (var-set platform-fee-rate new-rate))
  )
)

;; Core event management functions

;; Create a new event
(define-public (create-event 
    (name (string-utf8 100))
    (description (string-utf8 500))
    (venue (string-utf8 200))
    (date uint)
    (capacity uint)
    (ticket-price uint)
    (transfers-allowed bool)
  )
  (let
    (
      (event-id (var-get next-event-id))
      (current-height stacks-block-height)
    )
    (begin
      (asserts! (or (is-eq tx-sender CONTRACT-OWNER) 
                   (default-to false (map-get? event-organizers tx-sender))) 
               ERR-NOT-AUTHORIZED)
      (asserts! (> capacity u0) ERR-INVALID-CAPACITY)
      (asserts! (<= capacity MAX-EVENT-CAPACITY) ERR-INVALID-CAPACITY)
      (asserts! (> ticket-price u0) ERR-INVALID-PRICE)
      (asserts! (> date current-height) ERR-EVENT-ENDED)
      
      (map-set events event-id {
        name: name,
        description: description,
        organizer: tx-sender,
        venue: venue,
        date: date,
        capacity: capacity,
        tickets-sold: u0,
        ticket-price: ticket-price,
        status: EVENT-ACTIVE,
        transfers-allowed: transfers-allowed,
        created-at: current-height
      })
      
      (map-set event-revenue event-id u0)
      (var-set next-event-id (+ event-id u1))
      (ok event-id)
    )
  )
)

;; Update event status
(define-public (set-event-status (event-id uint) (new-status uint))
  (let
    (
      (event (unwrap! (map-get? events event-id) ERR-INVALID-EVENT))
    )
    (begin
      (asserts! (or (is-eq tx-sender CONTRACT-OWNER)
                   (is-eq tx-sender (get organizer event)))
               ERR-NOT-AUTHORIZED)
      (asserts! (<= new-status EVENT-ENDED) ERR-INVALID-EVENT)
      
      (map-set events event-id 
        (merge event { status: new-status })
      )
      (ok true)
    )
  )
)

;; Core ticket functions

;; Mint a new ticket
(define-public (mint-ticket 
    (event-id uint) 
    (recipient principal) 
    (seat-info (string-utf8 50))
  )
  (let
    (
      (event (unwrap! (map-get? events event-id) ERR-INVALID-EVENT))
      (ticket-id (var-get next-ticket-id))
      (current-height stacks-block-height)
      (ticket-price (get ticket-price event))
      (platform-fee (/ (* ticket-price (var-get platform-fee-rate)) u10000))
      (organizer-amount (- ticket-price platform-fee))
    )
    (begin
      ;; Validation checks
      (asserts! (is-eq (get status event) EVENT-ACTIVE) ERR-EVENT-NOT-ACTIVE)
      (asserts! (> (get date event) current-height) ERR-EVENT-ENDED)
      (asserts! (< (get tickets-sold event) (get capacity event)) ERR-SOLD-OUT)
      
      ;; Create ticket
      (try! (nft-mint? event-ticket ticket-id recipient))
      
      (map-set tickets ticket-id {
        event-id: event-id,
        owner: recipient,
        seat-info: seat-info,
        purchase-price: ticket-price,
        is-used: false,
        created-at: current-height,
        last-transfer: current-height
      })
      
      ;; Update event sales count
      (map-set events event-id 
        (merge event { 
          tickets-sold: (+ (get tickets-sold event) u1)
        })
      )
      
      ;; Update revenue tracking
      (let 
        (
          (current-revenue (default-to u0 (map-get? event-revenue event-id)))
          (current-earnings (default-to u0 (map-get? organizer-earnings (get organizer event))))
        )
        (begin
          (map-set event-revenue event-id (+ current-revenue ticket-price))
          (map-set organizer-earnings (get organizer event) (+ current-earnings organizer-amount))
        )
      )
      
      ;; Update user ticket list
      (let
        (
          (user-ticket-list (default-to (list) (map-get? user-tickets recipient)))
        )
        (map-set user-tickets recipient (unwrap! (as-max-len? (append user-ticket-list ticket-id) u100) ERR-INVALID-EVENT))
      )
      
      ;; Update event ticket list
      (let
        (
          (event-tickets (default-to (list) (map-get? event-ticket-list event-id)))
        )
        (map-set event-ticket-list event-id (unwrap! (as-max-len? (append event-tickets ticket-id) u1000) ERR-INVALID-EVENT))
      )
      
      (var-set next-ticket-id (+ ticket-id u1))
      (ok ticket-id)
    )
  )
)

;; Transfer ticket ownership
(define-public (transfer-ticket (ticket-id uint) (recipient principal))
  (let
    (
      (ticket (unwrap! (map-get? tickets ticket-id) ERR-TICKET-NOT-FOUND))
      (event (unwrap! (map-get? events (get event-id ticket)) ERR-INVALID-EVENT))
      (current-height stacks-block-height)
    )
    (begin
      ;; Validation checks
      (asserts! (is-eq tx-sender (get owner ticket)) ERR-INVALID-OWNER)
      (asserts! (not (get is-used ticket)) ERR-TICKET-ALREADY-USED)
      (asserts! (get transfers-allowed event) ERR-TRANSFER-NOT-ALLOWED)
      (asserts! (> (get date event) current-height) ERR-EVENT-ENDED)
      
      ;; Transfer NFT
      (try! (nft-transfer? event-ticket ticket-id tx-sender recipient))
      
      ;; Update ticket ownership
      (map-set tickets ticket-id 
        (merge ticket { 
          owner: recipient,
          last-transfer: current-height
        })
      )
      
      (ok true)
    )
  )
)

;; Verify and use ticket
(define-public (use-ticket (ticket-id uint))
  (let
    (
      (ticket (unwrap! (map-get? tickets ticket-id) ERR-TICKET-NOT-FOUND))
      (event (unwrap! (map-get? events (get event-id ticket)) ERR-INVALID-EVENT))
    )
    (begin
      ;; Only event organizer or contract owner can mark tickets as used
      (asserts! (or (is-eq tx-sender CONTRACT-OWNER)
                   (is-eq tx-sender (get organizer event)))
               ERR-NOT-AUTHORIZED)
      (asserts! (not (get is-used ticket)) ERR-TICKET-ALREADY-USED)
      
      ;; Mark ticket as used
      (map-set tickets ticket-id 
        (merge ticket { is-used: true })
      )
      
      (ok true)
    )
  )
)

;; Read-only functions

;; Get event information
(define-read-only (get-event-info (event-id uint))
  (map-get? events event-id)
)

;; Get ticket information
(define-read-only (get-ticket-info (ticket-id uint))
  (map-get? tickets ticket-id)
)

;; Verify ticket authenticity and ownership
(define-read-only (verify-ticket (ticket-id uint) (claimed-owner principal))
  (match (map-get? tickets ticket-id)
    ticket 
      (and 
        (is-eq (get owner ticket) claimed-owner)
        (not (get is-used ticket))
      )
    false
  )
)

;; Get event statistics
(define-read-only (get-event-stats (event-id uint))
  (match (map-get? events event-id)
    event
      (some {
        tickets-sold: (get tickets-sold event),
        capacity: (get capacity event),
        revenue: (default-to u0 (map-get? event-revenue event-id)),
        status: (get status event)
      })
    none
  )
)

;; Get user's tickets
(define-read-only (get-user-tickets (user principal))
  (default-to (list) (map-get? user-tickets user))
)

;; Get tickets for an event
(define-read-only (get-event-tickets (event-id uint))
  (default-to (list) (map-get? event-ticket-list event-id))
)

;; Check if user is an organizer
(define-read-only (is-organizer (user principal))
  (default-to false (map-get? event-organizers user))
)

;; Get platform fee rate
(define-read-only (get-platform-fee-rate)
  (var-get platform-fee-rate)
)

;; Get organizer earnings
(define-read-only (get-organizer-earnings (organizer principal))
  (default-to u0 (map-get? organizer-earnings organizer))
)

;; Get current event ID counter
(define-read-only (get-next-event-id)
  (var-get next-event-id)
)

;; Get current ticket ID counter
(define-read-only (get-next-ticket-id)
  (var-get next-ticket-id)
)

;; NFT metadata functions
(define-read-only (get-last-token-id)
  (ok (- (var-get next-ticket-id) u1))
)

(define-read-only (get-token-uri (token-id uint))
  (ok (some "https://api.ticketing.blockchain/metadata/"))
)

(define-read-only (get-owner (token-id uint))
  (ok (nft-get-owner? event-ticket token-id))
)

;; title: ticket-registry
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

