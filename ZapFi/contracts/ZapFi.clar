;; ZapFi - DeFi Zapping Protocol for Stacks
;; Allows users to enter liquidity pools in a single transaction

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-amount (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-pool-not-found (err u103))
(define-constant err-slippage-exceeded (err u104))
(define-constant err-invalid-token (err u105))
(define-constant err-already-initialized (err u106))
(define-constant err-not-initialized (err u107))
(define-constant err-transfer-failed (err u108))

;; Data Variables
(define-data-var protocol-fee-rate uint u30) ;; 0.3% fee (30 basis points)
(define-data-var treasury principal contract-owner)
(define-data-var total-zaps uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map liquidity-pools
  { pool-id: uint }
  {
    token-a: principal,
    token-b: principal,
    reserve-a: uint,
    reserve-b: uint,
    total-liquidity: uint,
    active: bool
  }
)

(define-map user-liquidity
  { user: principal, pool-id: uint }
  { shares: uint }
)

(define-map pool-counter
  { counter: bool }
  { value: uint }
)

(define-map zap-history
  { zap-id: uint }
  {
    user: principal,
    pool-id: uint,
    amount-in: uint,
    liquidity-out: uint,
    timestamp: uint
  }
)

;; Initialize pool counter
(map-set pool-counter { counter: true } { value: u0 })

;; Read-only functions
(define-read-only (get-protocol-fee-rate)
  (ok (var-get protocol-fee-rate))
)

(define-read-only (get-treasury)
  (ok (var-get treasury))
)

(define-read-only (get-total-zaps)
  (ok (var-get total-zaps))
)

(define-read-only (is-paused)
  (ok (var-get contract-paused))
)

(define-read-only (get-pool (pool-id uint))
  (ok (map-get? liquidity-pools { pool-id: pool-id }))
)

(define-read-only (get-user-liquidity (user principal) (pool-id uint))
  (ok (map-get? user-liquidity { user: user, pool-id: pool-id }))
)

(define-read-only (get-pool-count)
  (ok (default-to u0 (get value (map-get? pool-counter { counter: true }))))
)

(define-read-only (get-zap-history (zap-id uint))
  (ok (map-get? zap-history { zap-id: zap-id }))
)

(define-read-only (calculate-zap-output (pool-id uint) (amount-in uint))
  (let (
    (pool (unwrap! (map-get? liquidity-pools { pool-id: pool-id }) err-pool-not-found))
    (reserve-a (get reserve-a pool))
    (reserve-b (get reserve-b pool))
    (total-liq (get total-liquidity pool))
    (fee (/ (* amount-in (var-get protocol-fee-rate)) u10000))
    (amount-after-fee (- amount-in fee))
    (amount-a (/ amount-after-fee u2))
    (amount-b (/ amount-after-fee u2))
  )
    (if (is-eq total-liq u0)
      (ok (* amount-a amount-b))
      (ok (/ (* (min amount-a amount-b) total-liq) (max reserve-a reserve-b)))
    )
  )
)

;; Private functions
(define-private (min (a uint) (b uint))
  (if (< a b) a b)
)

(define-private (max (a uint) (b uint))
  (if (> a b) a b)
)

(define-private (increment-pool-counter)
  (let (
    (current-count (default-to u0 (get value (map-get? pool-counter { counter: true }))))
    (new-count (+ current-count u1))
  )
    (map-set pool-counter { counter: true } { value: new-count })
    new-count
  )
)

;; Public functions
(define-public (create-pool (token-a principal) (token-b principal))
  (let (
    (new-pool-id (increment-pool-counter))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get contract-paused)) err-not-initialized)
    (asserts! (not (is-eq token-a token-b)) err-invalid-token)
    
    (ok (map-set liquidity-pools
      { pool-id: new-pool-id }
      {
        token-a: token-a,
        token-b: token-b,
        reserve-a: u0,
        reserve-b: u0,
        total-liquidity: u0,
        active: true
      }
    ))
  )
)

(define-public (add-initial-liquidity (pool-id uint) (amount-a uint) (amount-b uint))
  (let (
    (pool (unwrap! (map-get? liquidity-pools { pool-id: pool-id }) err-pool-not-found))
  )
    (asserts! (get active pool) err-pool-not-found)
    (asserts! (> amount-a u0) err-invalid-amount)
    (asserts! (> amount-b u0) err-invalid-amount)
    (asserts! (is-eq (get total-liquidity pool) u0) err-already-initialized)
    
    (let (
      (initial-liquidity (* amount-a amount-b))
      (user-current-shares (default-to u0 (get shares (map-get? user-liquidity { user: tx-sender, pool-id: pool-id }))))
    )
      (map-set liquidity-pools
        { pool-id: pool-id }
        (merge pool {
          reserve-a: amount-a,
          reserve-b: amount-b,
          total-liquidity: initial-liquidity
        })
      )
      
      (map-set user-liquidity
        { user: tx-sender, pool-id: pool-id }
        { shares: (+ user-current-shares initial-liquidity) }
      )
      
      (ok initial-liquidity)
    )
  )
)

(define-public (zap-in (pool-id uint) (amount-in uint) (min-liquidity-out uint))
  (let (
    (pool (unwrap! (map-get? liquidity-pools { pool-id: pool-id }) err-pool-not-found))
    (reserve-a (get reserve-a pool))
    (reserve-b (get reserve-b pool))
    (total-liq (get total-liquidity pool))
  )
    (asserts! (not (var-get contract-paused)) err-not-initialized)
    (asserts! (get active pool) err-pool-not-found)
    (asserts! (> amount-in u0) err-invalid-amount)
    (asserts! (> total-liq u0) err-not-initialized)
    
    (let (
      (fee (/ (* amount-in (var-get protocol-fee-rate)) u10000))
      (amount-after-fee (- amount-in fee))
      (amount-a (/ amount-after-fee u2))
      (amount-b (/ amount-after-fee u2))
      (liquidity-minted (/ (* (min amount-a amount-b) total-liq) (max reserve-a reserve-b)))
      (user-current-shares (default-to u0 (get shares (map-get? user-liquidity { user: tx-sender, pool-id: pool-id }))))
      (current-zap-count (var-get total-zaps))
    )
      (asserts! (>= liquidity-minted min-liquidity-out) err-slippage-exceeded)
      
      (map-set liquidity-pools
        { pool-id: pool-id }
        (merge pool {
          reserve-a: (+ reserve-a amount-a),
          reserve-b: (+ reserve-b amount-b),
          total-liquidity: (+ total-liq liquidity-minted)
        })
      )
      
      (map-set user-liquidity
        { user: tx-sender, pool-id: pool-id }
        { shares: (+ user-current-shares liquidity-minted) }
      )
      
      (map-set zap-history
        { zap-id: current-zap-count }
        {
          user: tx-sender,
          pool-id: pool-id,
          amount-in: amount-in,
          liquidity-out: liquidity-minted,
          timestamp: stacks-block-height
        }
      )
      
      (var-set total-zaps (+ current-zap-count u1))
      
      (ok liquidity-minted)
    )
  )
)

(define-public (zap-out (pool-id uint) (shares-to-burn uint) (min-amount-out uint))
  (let (
    (pool (unwrap! (map-get? liquidity-pools { pool-id: pool-id }) err-pool-not-found))
    (user-shares-data (unwrap! (map-get? user-liquidity { user: tx-sender, pool-id: pool-id }) err-insufficient-balance))
    (user-shares (get shares user-shares-data))
    (total-liq (get total-liquidity pool))
    (reserve-a (get reserve-a pool))
    (reserve-b (get reserve-b pool))
  )
    (asserts! (not (var-get contract-paused)) err-not-initialized)
    (asserts! (get active pool) err-pool-not-found)
    (asserts! (> shares-to-burn u0) err-invalid-amount)
    (asserts! (>= user-shares shares-to-burn) err-insufficient-balance)
    
    (let (
      (amount-a-out (/ (* shares-to-burn reserve-a) total-liq))
      (amount-b-out (/ (* shares-to-burn reserve-b) total-liq))
      (total-amount-out (+ amount-a-out amount-b-out))
    )
      (asserts! (>= total-amount-out min-amount-out) err-slippage-exceeded)
      
      (map-set liquidity-pools
        { pool-id: pool-id }
        (merge pool {
          reserve-a: (- reserve-a amount-a-out),
          reserve-b: (- reserve-b amount-b-out),
          total-liquidity: (- total-liq shares-to-burn)
        })
      )
      
      (map-set user-liquidity
        { user: tx-sender, pool-id: pool-id }
        { shares: (- user-shares shares-to-burn) }
      )
      
      (ok total-amount-out)
    )
  )
)

;; Admin functions
(define-public (set-protocol-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-amount)
    (var-set protocol-fee-rate new-fee)
    (ok true)
  )
)

(define-public (set-treasury (new-treasury principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set treasury new-treasury)
    (ok true)
  )
)

(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

(define-public (deactivate-pool (pool-id uint))
  (let (
    (pool (unwrap! (map-get? liquidity-pools { pool-id: pool-id }) err-pool-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set liquidity-pools
      { pool-id: pool-id }
      (merge pool { active: false })
    ))
  )
)