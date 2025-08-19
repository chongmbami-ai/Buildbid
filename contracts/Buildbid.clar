;; title: Buildbid
;; Open Construction Bidding System - Anti-corruption infrastructure tenders

(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-PROJECT (err u101))
(define-constant ERR-INVALID-BID (err u102))
(define-constant ERR-BIDDING-CLOSED (err u103))
(define-constant ERR-BIDDING-NOT-CLOSED (err u104))
(define-constant ERR-PROJECT-NOT-FOUND (err u105))
(define-constant ERR-BID-EXISTS (err u106))
(define-constant ERR-INSUFFICIENT-DEPOSIT (err u107))
(define-constant ERR-INVALID-STATUS (err u108))

(define-constant MIN-DEPOSIT-PERCENT u10)
(define-constant MAX-BID-AMOUNT u1000000000)
(define-constant MIN-BIDDING-DURATION u144)

(define-data-var project-counter uint u0)
(define-data-var contract-admin principal tx-sender)

(define-map projects 
  uint
  {
    title: (string-ascii 128),
    description: (string-ascii 512),
    owner: principal,
    budget: uint,
    min-deposit: uint,
    bidding-start: uint,
    bidding-end: uint,
    status: (string-ascii 20),
    winner: (optional principal),
    winning-bid: (optional uint)
  }
)

(define-map bids
  {project-id: uint, bidder: principal}
  {
    amount: uint,
    deposit: uint,
    description: (string-ascii 256),
    timestamp: uint,
    status: (string-ascii 20)
  }
)

(define-map project-bidders
  uint
  (list 50 principal)
)

(define-map user-deposits
  {project-id: uint, user: principal}
  uint
)

(define-map user-reputation
  principal
  {
    completed-projects: uint,
    total-bids: uint,
    score: uint
  }
)

(define-public (create-project 
  (title (string-ascii 128))
  (description (string-ascii 512))
  (budget uint)
  (duration uint))
  (let 
    (
      (project-id (+ (var-get project-counter) u1))
      (current-block burn-block-height)
      (min-deposit (/ (* budget MIN-DEPOSIT-PERCENT) u100))
    )
    (asserts! (> budget u0) ERR-INVALID-PROJECT)
    (asserts! (>= duration MIN-BIDDING-DURATION) ERR-INVALID-PROJECT)
    (asserts! (<= budget MAX-BID-AMOUNT) ERR-INVALID-PROJECT)
    
    (map-set projects project-id
      {
        title: title,
        description: description,
        owner: tx-sender,
        budget: budget,
        min-deposit: min-deposit,
        bidding-start: current-block,
        bidding-end: (+ current-block duration),
        status: "open",
        winner: none,
        winning-bid: none
      }
    )
    
    (var-set project-counter project-id)
    (ok project-id)
  )
)

(define-public (submit-bid 
  (project-id uint)
  (bid-amount uint)
  (description (string-ascii 256)))
  (let 
    (
      (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
      (current-block burn-block-height)
      (required-deposit (get min-deposit project))
      (existing-bid (map-get? bids {project-id: project-id, bidder: tx-sender}))
      (current-bidders (default-to (list) (map-get? project-bidders project-id)))
    )
    (asserts! (is-eq (get status project) "open") ERR-BIDDING-CLOSED)
    (asserts! (< current-block (get bidding-end project)) ERR-BIDDING-CLOSED)
    (asserts! (>= current-block (get bidding-start project)) ERR-INVALID-BID)
    (asserts! (> bid-amount u0) ERR-INVALID-BID)
    (asserts! (<= bid-amount (get budget project)) ERR-INVALID-BID)
    (asserts! (is-none existing-bid) ERR-BID-EXISTS)
    
    (try! (stx-transfer? required-deposit tx-sender (as-contract tx-sender)))
    
    (map-set bids 
      {project-id: project-id, bidder: tx-sender}
      {
        amount: bid-amount,
        deposit: required-deposit,
        description: description,
        timestamp: current-block,
        status: "submitted"
      }
    )
    
    (map-set user-deposits 
      {project-id: project-id, user: tx-sender}
      required-deposit
    )
    
    (map-set project-bidders project-id
      (unwrap! (as-max-len? (append current-bidders tx-sender) u50) ERR-INVALID-BID)
    )
    
    (unwrap-panic (update-user-reputation tx-sender u0 u1 u0))
    (ok true)
  )
)

(define-public (close-bidding (project-id uint))
  (let 
    (
      (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
      (current-block burn-block-height)
    )
    (asserts! (is-eq tx-sender (get owner project)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status project) "open") ERR-INVALID-STATUS)
    (asserts! (>= current-block (get bidding-end project)) ERR-BIDDING-NOT-CLOSED)
    
    (map-set projects project-id
      (merge project {status: "closed"})
    )
    (ok true)
  )
)

(define-public (select-winner 
  (project-id uint)
  (winner principal))
  (let 
    (
      (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
      (winning-bid-data (unwrap! (map-get? bids {project-id: project-id, bidder: winner}) ERR-INVALID-BID))
    )
    (asserts! (is-eq tx-sender (get owner project)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status project) "closed") ERR-INVALID-STATUS)
    (asserts! (is-eq (get status winning-bid-data) "submitted") ERR-INVALID-BID)
    
    (map-set projects project-id
      (merge project 
        {
          status: "awarded",
          winner: (some winner),
          winning-bid: (some (get amount winning-bid-data))
        }
      )
    )
    
    (map-set bids 
      {project-id: project-id, bidder: winner}
      (merge winning-bid-data {status: "won"})
    )
    
    (unwrap-panic (update-user-reputation winner u1 u0 u5))
    (ok true)
  )
)

(define-public (complete-project (project-id uint))
  (let 
    (
      (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
      (winner (unwrap! (get winner project) ERR-INVALID-PROJECT))
    )
    (asserts! (is-eq tx-sender (get owner project)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status project) "awarded") ERR-INVALID-STATUS)
    
    (map-set projects project-id
      (merge project {status: "completed"})
    )
    
    (try! (release-winner-deposit project-id winner))
    (unwrap-panic (update-user-reputation winner u0 u0 u10))
    (ok true)
  )
)

(define-public (withdraw-deposit (project-id uint))
  (let 
    (
      (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
      (deposit-amount (unwrap! (map-get? user-deposits {project-id: project-id, user: tx-sender}) ERR-INVALID-BID))
      (bid-data (map-get? bids {project-id: project-id, bidder: tx-sender}))
    )
    (asserts! (or 
      (is-eq (get status project) "completed")
      (and 
        (is-eq (get status project) "awarded")
        (not (is-eq (some tx-sender) (get winner project)))
      )
    ) ERR-INVALID-STATUS)
    
    (map-delete user-deposits {project-id: project-id, user: tx-sender})
    
    (match bid-data
      bid (map-set bids 
        {project-id: project-id, bidder: tx-sender}
        (merge bid {status: "refunded"})
      )
      true
    )
    
    (as-contract (stx-transfer? deposit-amount tx-sender tx-sender))
  )
)

(define-private (release-winner-deposit (project-id uint) (winner principal))
  (let 
    (
      (deposit-amount (unwrap! (map-get? user-deposits {project-id: project-id, user: winner}) ERR-INVALID-BID))
    )
    (map-delete user-deposits {project-id: project-id, user: winner})
    (as-contract (stx-transfer? deposit-amount tx-sender winner))
  )
)

(define-private (update-user-reputation 
  (user principal)
  (completed-delta uint)
  (bids-delta uint)
  (score-delta uint))
  (let 
    (
      (current-rep (default-to 
        {completed-projects: u0, total-bids: u0, score: u0}
        (map-get? user-reputation user)
      ))
    )
    (map-set user-reputation user
      {
        completed-projects: (+ (get completed-projects current-rep) completed-delta),
        total-bids: (+ (get total-bids current-rep) bids-delta),
        score: (+ (get score current-rep) score-delta)
      }
    )
    (ok true)
  )
)

(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

(define-read-only (get-bid (project-id uint) (bidder principal))
  (map-get? bids {project-id: project-id, bidder: bidder})
)

(define-read-only (get-project-bidders (project-id uint))
  (map-get? project-bidders project-id)
)

(define-read-only (get-user-reputation (user principal))
  (map-get? user-reputation user)
)

(define-read-only (get-user-deposit (project-id uint) (user principal))
  (map-get? user-deposits {project-id: project-id, user: user})
)

(define-read-only (get-project-count)
  (var-get project-counter)
)

(define-read-only (is-bidding-open (project-id uint))
  (match (map-get? projects project-id)
    project (and 
      (is-eq (get status project) "open")
      (< burn-block-height (get bidding-end project))
      (>= burn-block-height (get bidding-start project))
    )
    false
  )
)

(define-read-only (get-contract-admin)
  (var-get contract-admin)
)
