;; Renewex Auction Smart Contract
;; On-Chain Renewable Energy Auctions with Fair Pricing
;; Enables energy producers to auction renewable energy capacity
;; Buyers can bid competitively for energy contracts

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AUCTION (err u101))
(define-constant ERR-AUCTION-ENDED (err u102))
(define-constant ERR-AUCTION-ACTIVE (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-INVALID-BID (err u105))
(define-constant ERR-PRODUCER-NOT-REGISTERED (err u106))
(define-constant ERR-INVALID-ENERGY-TYPE (err u107))
(define-constant ERR-INVALID-CAPACITY (err u108))
(define-constant ERR-ALREADY-FINALIZED (err u109))
(define-constant ERR-NO-BIDS (err u110))
(define-constant ERR-TRANSFER-FAILED (err u111))

;; Minimum bid deposit (in STX microtokens)
(define-constant MIN-BID-DEPOSIT u1000000) ;; 1 STX
(define-constant MIN-AUCTION-DURATION u144) ;; ~1 day in blocks
(define-constant MAX-AUCTION-DURATION u1008000) ;; ~1 year in blocks

;; Energy types (as string identifiers)
(define-constant ENERGY-SOLAR "solar")
(define-constant ENERGY-WIND "wind")
(define-constant ENERGY-HYDRO "hydro")
(define-constant ENERGY-GEOTHERMAL "geothermal")
(define-constant ENERGY-BIOMASS "biomass")

;; Data Variables
(define-data-var auction-counter uint u0)
(define-data-var total-volume-traded uint u0)
(define-data-var total-revenue uint u0)

;; Data Maps

;; Producer registration and verification
(define-map producers
  { producer-id: principal }
  {
    name: (string-ascii 100),
    energy-types: (list 5 (string-ascii 20)),
    verified: bool,
    registration-block: uint,
    total-auctions: uint,
    total-capacity-sold: uint
  }
)

;; Main auction data structure
(define-map auctions
  { auction-id: uint }
  {
    producer: principal,
    energy-type: (string-ascii 20),
    capacity-kwh: uint,
    contract-duration-days: uint,
    min-price-per-kwh: uint,
    start-block: uint,
    end-block: uint,
    status: (string-ascii 20), ;; "active", "ended", "finalized", "cancelled"
    highest-bidder: (optional principal),
    highest-bid: uint,
    total-bids: uint,
    reserve-met: bool
  }
)

;; Bid tracking for each auction
(define-map auction-bids
  { auction-id: uint, bidder: principal }
  {
    bid-amount: uint,
    deposit-amount: uint,
    bid-block: uint,
    is-active: bool
  }
)

;; User balances and deposits
(define-map user-balances
  { user: principal }
  {
    available-balance: uint,
    locked-deposits: uint,
    total-spent: uint,
    total-earned: uint
  }
)

;; Auction history for analytics
(define-map auction-results
  { auction-id: uint }
  {
    final-price: uint,
    winner: principal,
    settlement-block: uint,
    capacity-sold: uint,
    revenue-generated: uint
  }
)

;; Private Functions

;; Validate energy type
(define-private (is-valid-energy-type (energy-type (string-ascii 20)))
  (or
    (is-eq energy-type ENERGY-SOLAR)
    (or
      (is-eq energy-type ENERGY-WIND)
      (or
        (is-eq energy-type ENERGY-HYDRO)
        (or
          (is-eq energy-type ENERGY-GEOTHERMAL)
          (is-eq energy-type ENERGY-BIOMASS)
        )
      )
    )
  )
)

;; Calculate total bid cost (bid + deposit)
(define-private (calculate-total-bid-cost (bid-amount uint))
  (+ bid-amount MIN-BID-DEPOSIT)
)

;; Update user balance helper
(define-private (update-user-balance (user principal) (available-change int) (locked-change int))
  (let
    (
      (current-balance (default-to { available-balance: u0, locked-deposits: u0, total-spent: u0, total-earned: u0 }
                                  (map-get? user-balances { user: user })))
      (new-available (if (< available-change 0)
                       (- (get available-balance current-balance) (to-uint (- available-change)))
                       (+ (get available-balance current-balance) (to-uint available-change))))
      (new-locked (if (< locked-change 0)
                    (- (get locked-deposits current-balance) (to-uint (- locked-change)))
                    (+ (get locked-deposits current-balance) (to-uint locked-change))))
    )
    (map-set user-balances
      { user: user }
      (merge current-balance
        {
          available-balance: new-available,
          locked-deposits: new-locked
        }
      )
    )
  )
)

;; Check if auction is still active
(define-private (is-auction-active (auction-id uint))
  (match (map-get? auctions { auction-id: auction-id })
    auction
    (and
      (is-eq (get status auction) "active")
      (<= stacks-block-height (get end-block auction))
    )
    false
  )
)

;; Public Functions

;; Register as an energy producer
(define-public (register-producer
  (name (string-ascii 100))
  (energy-types (list 5 (string-ascii 20)))
)
  (begin
    ;; Validate all energy types
    (asserts! (fold validate-energy-type-in-list energy-types true) ERR-INVALID-ENERGY-TYPE)
    
    ;; Register the producer
    (map-set producers
      { producer-id: tx-sender }
      {
        name: name,
        energy-types: energy-types,
        verified: true, ;; Auto-verify for demo purposes
        registration-block: stacks-block-height,
        total-auctions: u0,
        total-capacity-sold: u0
      }
    )
    (ok true)
  )
)

;; Helper function for energy type validation in list
(define-private (validate-energy-type-in-list (energy-type (string-ascii 20)) (prev-valid bool))
  (and prev-valid (is-valid-energy-type energy-type))
)

;; Create a new energy auction
(define-public (create-auction
  (energy-type (string-ascii 20))
  (capacity-kwh uint)
  (contract-duration-days uint)
  (min-price-per-kwh uint)
  (auction-duration-blocks uint)
)
  (let
    (
      (auction-id (+ (var-get auction-counter) u1))
      (producer-info (unwrap! (map-get? producers { producer-id: tx-sender }) ERR-PRODUCER-NOT-REGISTERED))
    )
    ;; Validate inputs
    (asserts! (is-valid-energy-type energy-type) ERR-INVALID-ENERGY-TYPE)
    (asserts! (> capacity-kwh u0) ERR-INVALID-CAPACITY)
    (asserts! (> min-price-per-kwh u0) ERR-INVALID-BID)
    (asserts! (>= auction-duration-blocks MIN-AUCTION-DURATION) ERR-INVALID-AUCTION)
    (asserts! (<= auction-duration-blocks MAX-AUCTION-DURATION) ERR-INVALID-AUCTION)
    
    ;; Check if producer is registered and verified
    (asserts! (get verified producer-info) ERR-NOT-AUTHORIZED)
    
    ;; Create the auction
    (map-set auctions
      { auction-id: auction-id }
      {
        producer: tx-sender,
        energy-type: energy-type,
        capacity-kwh: capacity-kwh,
        contract-duration-days: contract-duration-days,
        min-price-per-kwh: min-price-per-kwh,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height auction-duration-blocks),
        status: "active",
        highest-bidder: none,
        highest-bid: u0,
        total-bids: u0,
        reserve-met: false
      }
    )
    
    ;; Update producer stats
    (map-set producers
      { producer-id: tx-sender }
      (merge producer-info { total-auctions: (+ (get total-auctions producer-info) u1) })
    )
    
    ;; Update auction counter
    (var-set auction-counter auction-id)
    
    (ok auction-id)
  )
)

;; Place a bid on an auction
(define-public (place-bid (auction-id uint) (bid-amount uint))
  (let
    (
      (auction (unwrap! (map-get? auctions { auction-id: auction-id }) ERR-INVALID-AUCTION))
      (total-cost (calculate-total-bid-cost bid-amount))
      (current-balance (get available-balance
                        (default-to { available-balance: u0, locked-deposits: u0, total-spent: u0, total-earned: u0 }
                                   (map-get? user-balances { user: tx-sender }))))
    )
    ;; Validate auction and bid
    (asserts! (is-auction-active auction-id) ERR-AUCTION-ENDED)
    (asserts! (> bid-amount (get highest-bid auction)) ERR-INVALID-BID)
    (asserts! (>= bid-amount (get min-price-per-kwh auction)) ERR-INVALID-BID)
    (asserts! (not (is-eq tx-sender (get producer auction))) ERR-NOT-AUTHORIZED)
    
    ;; Check sufficient funds (require funds in contract balance)
    (asserts! (>= current-balance total-cost) ERR-INSUFFICIENT-FUNDS)
    
    ;; Refund previous highest bidder if exists
    (match (get highest-bidder auction)
      prev-bidder
      (begin
        (let
          (
            (prev-bid (unwrap-panic (map-get? auction-bids { auction-id: auction-id, bidder: prev-bidder })))
          )
          ;; Return funds to previous bidder
          (update-user-balance prev-bidder
            (to-int (+ (get bid-amount prev-bid) (get deposit-amount prev-bid)))
            (to-int (- (get deposit-amount prev-bid))))
          
          ;; Mark previous bid as inactive
          (map-set auction-bids
            { auction-id: auction-id, bidder: prev-bidder }
            (merge prev-bid { is-active: false })
          )
        )
      )
      true ;; No previous bidder
    )
    
    ;; Deduct funds from bidder
    (update-user-balance tx-sender (to-int (- total-cost)) (to-int MIN-BID-DEPOSIT))
    
    ;; Record the new bid
    (map-set auction-bids
      { auction-id: auction-id, bidder: tx-sender }
      {
        bid-amount: bid-amount,
        deposit-amount: MIN-BID-DEPOSIT,
        bid-block: stacks-block-height,
        is-active: true
      }
    )
    
    ;; Update auction with new highest bid
    (map-set auctions
      { auction-id: auction-id }
      (merge auction
        {
          highest-bidder: (some tx-sender),
          highest-bid: bid-amount,
          total-bids: (+ (get total-bids auction) u1),
          reserve-met: true
        }
      )
    )
    
    (ok true)
  )
)

;; Finalize an auction (can be called by anyone after auction ends)
(define-public (finalize-auction (auction-id uint))
  (let
    (
      (auction (unwrap! (map-get? auctions { auction-id: auction-id }) ERR-INVALID-AUCTION))
    )
    ;; Check if auction has ended
    (asserts! (> stacks-block-height (get end-block auction)) ERR-AUCTION-ACTIVE)
    (asserts! (not (is-eq (get status auction) "finalized")) ERR-ALREADY-FINALIZED)
    
    ;; Check if there are bids
    (match (get highest-bidder auction)
      winner
      (let
        (
          (winning-bid (get highest-bid auction))
          (capacity (get capacity-kwh auction))
          (auction-revenue (* winning-bid capacity))
          (winner-bid (unwrap-panic (map-get? auction-bids { auction-id: auction-id, bidder: winner })))
        )
        ;; Update auction status
        (map-set auctions
          { auction-id: auction-id }
          (merge auction { status: "finalized" })
        )
        
        ;; Record auction results
        (map-set auction-results
          { auction-id: auction-id }
          {
            final-price: winning-bid,
            winner: winner,
            settlement-block: stacks-block-height,
            capacity-sold: capacity,
            revenue-generated: auction-revenue
          }
        )
        
        ;; Transfer payment to producer
        (let
          (
            (producer-balance (default-to { available-balance: u0, locked-deposits: u0, total-spent: u0, total-earned: u0 }
                                         (map-get? user-balances { user: (get producer auction) })))
          )
          (map-set user-balances
            { user: (get producer auction) }
            (merge producer-balance
              {
                available-balance: (+ (get available-balance producer-balance) auction-revenue),
                total-earned: (+ (get total-earned producer-balance) auction-revenue)
              }
            )
          )
        )
        
        ;; Return deposit to winner and update their balance
        (let
          (
            (winner-balance (default-to { available-balance: u0, locked-deposits: u0, total-spent: u0, total-earned: u0 }
                                       (map-get? user-balances { user: winner })))
          )
          (map-set user-balances
            { user: winner }
            (merge winner-balance
              {
                available-balance: (+ (get available-balance winner-balance) (get deposit-amount winner-bid)),
                locked-deposits: (- (get locked-deposits winner-balance) (get deposit-amount winner-bid)),
                total-spent: (+ (get total-spent winner-balance) auction-revenue)
              }
            )
          )
        )
        
        ;; Update global statistics
        (var-set total-volume-traded (+ (var-get total-volume-traded) capacity))
        (var-set total-revenue (+ (var-get total-revenue) auction-revenue))
        
        ;; Update producer statistics
        (let
          (
            (producer-info (unwrap-panic (map-get? producers { producer-id: (get producer auction) })))
          )
          (map-set producers
            { producer-id: (get producer auction) }
            (merge producer-info
              { total-capacity-sold: (+ (get total-capacity-sold producer-info) capacity) }
            )
          )
        )
        
        (ok true)
      )
      ;; No bids - mark as ended without sale
      (begin
        (map-set auctions
          { auction-id: auction-id }
          (merge auction { status: "ended" })
        )
        ERR-NO-BIDS
      )
    )
  )
)

;; Deposit funds to user balance
(define-public (deposit-funds)
  (let
    (
      (amount (stx-get-balance tx-sender))
    )
    (asserts! (> amount u0) ERR-INSUFFICIENT-FUNDS)
    
    ;; Transfer STX to contract (this is a simplified version)
    (update-user-balance tx-sender (to-int amount) 0)
    (ok amount)
  )
)

;; Withdraw available funds
(define-public (withdraw-funds (amount uint))
  (let
    (
      (user-balance (unwrap! (map-get? user-balances { user: tx-sender }) ERR-INSUFFICIENT-FUNDS))
    )
    (asserts! (>= (get available-balance user-balance) amount) ERR-INSUFFICIENT-FUNDS)
    
    ;; Update user balance
    (update-user-balance tx-sender (to-int (- amount)) 0)
    
    ;; In a real implementation, you would transfer STX here
    (ok amount)
  )
)

;; Read-only functions

;; Get auction details
(define-read-only (get-auction (auction-id uint))
  (map-get? auctions { auction-id: auction-id })
)

;; Get highest bid for an auction
(define-read-only (get-highest-bid (auction-id uint))
  (match (map-get? auctions { auction-id: auction-id })
    auction (some (get highest-bid auction))
    none
  )
)

;; Get producer information
(define-read-only (get-producer-info (producer principal))
  (map-get? producers { producer-id: producer })
)

;; Get user balance
(define-read-only (get-user-balance (user principal))
  (map-get? user-balances { user: user })
)

;; Get auction results
(define-read-only (get-auction-results (auction-id uint))
  (map-get? auction-results { auction-id: auction-id })
)

;; Get current auction counter
(define-read-only (get-auction-counter)
  (var-get auction-counter)
)

;; Get global statistics
(define-read-only (get-global-stats)
  {
    total-auctions: (var-get auction-counter),
    total-volume-traded: (var-get total-volume-traded),
    total-revenue: (var-get total-revenue)
  }
)

;; Check if auction is active
(define-read-only (is-auction-active-query (auction-id uint))
  (is-auction-active auction-id)
)

;; Get user's bid for specific auction
(define-read-only (get-user-bid (auction-id uint) (user principal))
  (map-get? auction-bids { auction-id: auction-id, bidder: user })
)

