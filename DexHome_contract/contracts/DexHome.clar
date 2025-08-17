
;; title: DexHome - Synthetic Real Estate Asset Protocol
;; version: 1.0.0
;; summary: A synthetic asset protocol for tracking residential real estate prices
;; description: DexHome enables users to create synthetic exposure to traditional residential real estate markets through collateralized positions

;; Error constants
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-ASSET-NOT-FOUND (err u103))
(define-constant ERR-POSITION-NOT-FOUND (err u104))
(define-constant ERR-PRICE-TOO-OLD (err u105))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u106))
(define-constant ERR-LIQUIDATION-NOT-ALLOWED (err u107))
(define-constant ERR-ORACLE-FAILURE (err u108))

;; Protocol constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant COLLATERAL-RATIO u150) ;; 150% minimum collateral ratio
(define-constant LIQUIDATION-RATIO u120) ;; 120% liquidation threshold
(define-constant MAX-PRICE-AGE u3600) ;; 1 hour max price age in seconds
(define-constant BASIS-POINTS u10000)
(define-constant LIQUIDATION-PENALTY u500) ;; 5% liquidation penalty

;; Data variables
(define-data-var contract-owner principal CONTRACT-OWNER)
(define-data-var oracle-address (optional principal) none)
(define-data-var total-synthetic-supply uint u0)
(define-data-var protocol-treasury uint u0)

;; Token trait for synthetic assets
(define-trait synthetic-token-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-name () (response (string-ascii 32) uint))
    (get-symbol () (response (string-ascii 32) uint))
    (get-decimals () (response uint uint))
    (get-balance (principal) (response uint uint))
    (get-total-supply () (response uint uint))
  )
)

;; Real estate asset definitions
(define-map real-estate-assets
  { asset-id: (string-ascii 32) }
  {
    name: (string-ascii 64),
    symbol: (string-ascii 16),
    price-per-sqft: uint,
    last-updated: uint,
    is-active: bool,
    total-supply: uint
  }
)

;; User positions for synthetic assets
(define-map user-positions
  { user: principal, asset-id: (string-ascii 32) }
  {
    collateral-amount: uint, ;; STX collateral
    synthetic-amount: uint,  ;; Synthetic tokens minted
    entry-price: uint,
    created-at: uint
  }
)

;; Synthetic token balances
(define-map synthetic-balances
  { user: principal, asset-id: (string-ascii 32) }
  { balance: uint }
)

;; Oracle price feeds
(define-map price-feeds
  { asset-id: (string-ascii 32) }
  {
    price: uint,
    timestamp: uint,
    confidence: uint
  }
)

;; Administrative functions

;; Initialize or update a real estate asset
(define-public (create-real-estate-asset 
    (asset-id (string-ascii 32)) 
    (name (string-ascii 64)) 
    (symbol (string-ascii 16)) 
    (initial-price uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (asserts! (> initial-price u0) ERR-INVALID-AMOUNT)
    (map-set real-estate-assets
      { asset-id: asset-id }
      {
        name: name,
        symbol: symbol,
        price-per-sqft: initial-price,
        last-updated: block-height,
        is-active: true,
        total-supply: u0
      }
    )
    (ok true)
  )
)

;; Set oracle address (only owner)
(define-public (set-oracle (new-oracle principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-UNAUTHORIZED)
    (var-set oracle-address (some new-oracle))
    (ok true)
  )
)

;; Update price feed (only oracle)
(define-public (update-price-feed 
    (asset-id (string-ascii 32)) 
    (new-price uint) 
    (confidence uint))
  (let ((oracle (var-get oracle-address)))
    (asserts! (is-some oracle) ERR-ORACLE-FAILURE)
    (asserts! (is-eq tx-sender (unwrap-panic oracle)) ERR-UNAUTHORIZED)
    (asserts! (> new-price u0) ERR-INVALID-AMOUNT)
    
    ;; Update price feed
    (map-set price-feeds
      { asset-id: asset-id }
      {
        price: new-price,
        timestamp: block-height,
        confidence: confidence
      }
    )
    
    ;; Update asset price if asset exists
    (match (map-get? real-estate-assets { asset-id: asset-id })
      asset-data (begin
        (map-set real-estate-assets
          { asset-id: asset-id }
          (merge asset-data { price-per-sqft: new-price, last-updated: block-height })
        )
        (ok true)
      )
      (ok true) ;; Return success even if asset doesn't exist yet
    )
  )
)

;; Core synthetic asset functions

;; Mint synthetic tokens by providing STX collateral
(define-public (mint-synthetic 
    (asset-id (string-ascii 32)) 
    (collateral-amount uint) 
    (synthetic-amount uint))
  (let (
    (asset-data (unwrap! (map-get? real-estate-assets { asset-id: asset-id }) ERR-ASSET-NOT-FOUND))
    (current-price (get price-per-sqft asset-data))
    (required-collateral (calculate-required-collateral synthetic-amount current-price))
    (existing-position (default-to 
      { collateral-amount: u0, synthetic-amount: u0, entry-price: u0, created-at: u0 }
      (map-get? user-positions { user: tx-sender, asset-id: asset-id })
    ))
  )
    ;; Validate inputs
    (asserts! (get is-active asset-data) ERR-ASSET-NOT-FOUND)
    (asserts! (> collateral-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> synthetic-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= collateral-amount required-collateral) ERR-INSUFFICIENT-COLLATERAL)
    (asserts! (is-price-fresh asset-id) ERR-PRICE-TOO-OLD)
    
    ;; Transfer STX collateral to contract
    (try! (stx-transfer? collateral-amount tx-sender (as-contract tx-sender)))
    
    ;; Update user position
    (map-set user-positions
      { user: tx-sender, asset-id: asset-id }
      {
        collateral-amount: (+ (get collateral-amount existing-position) collateral-amount),
        synthetic-amount: (+ (get synthetic-amount existing-position) synthetic-amount),
        entry-price: current-price,
        created-at: (if (is-eq (get created-at existing-position) u0) 
                      block-height 
                      (get created-at existing-position))
      }
    )
    
    ;; Update synthetic token balance
    (update-synthetic-balance tx-sender asset-id synthetic-amount true)
    
    ;; Update total supply
    (map-set real-estate-assets
      { asset-id: asset-id }
      (merge asset-data { total-supply: (+ (get total-supply asset-data) synthetic-amount) })
    )
    
    (var-set total-synthetic-supply (+ (var-get total-synthetic-supply) synthetic-amount))
    (ok true)
  )
)

;; Burn synthetic tokens and redeem collateral
(define-public (burn-synthetic 
    (asset-id (string-ascii 32)) 
    (synthetic-amount uint))
  (let (
    (position (unwrap! (map-get? user-positions { user: tx-sender, asset-id: asset-id }) ERR-POSITION-NOT-FOUND))
    (asset-data (unwrap! (map-get? real-estate-assets { asset-id: asset-id }) ERR-ASSET-NOT-FOUND))
    (user-balance (get-synthetic-balance tx-sender asset-id))
    (collateral-to-return (calculate-collateral-return position synthetic-amount))
  )
    ;; Validate inputs
    (asserts! (> synthetic-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= user-balance synthetic-amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (>= (get synthetic-amount position) synthetic-amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (is-price-fresh asset-id) ERR-PRICE-TOO-OLD)
    
    ;; Update synthetic balance
    (update-synthetic-balance tx-sender asset-id synthetic-amount false)
    
    ;; Update position
    (if (is-eq (get synthetic-amount position) synthetic-amount)
      ;; Close position entirely
      (map-delete user-positions { user: tx-sender, asset-id: asset-id })
      ;; Partially close position
      (map-set user-positions
        { user: tx-sender, asset-id: asset-id }
        (merge position {
          collateral-amount: (- (get collateral-amount position) collateral-to-return),
          synthetic-amount: (- (get synthetic-amount position) synthetic-amount)
        })
      )
    )
    
    ;; Return collateral
    (try! (as-contract (stx-transfer? collateral-to-return tx-sender tx-sender)))
    
    ;; Update total supply
    (map-set real-estate-assets
      { asset-id: asset-id }
      (merge asset-data { total-supply: (- (get total-supply asset-data) synthetic-amount) })
    )
    
    (var-set total-synthetic-supply (- (var-get total-synthetic-supply) synthetic-amount))
    (ok true)
  )
)

;; Liquidate undercollateralized position
(define-public (liquidate-position 
    (user principal) 
    (asset-id (string-ascii 32)))
  (let (
    (position (unwrap! (map-get? user-positions { user: user, asset-id: asset-id }) ERR-POSITION-NOT-FOUND))
    (asset-data (unwrap! (map-get? real-estate-assets { asset-id: asset-id }) ERR-ASSET-NOT-FOUND))
    (current-price (get price-per-sqft asset-data))
    (collateral-ratio (calculate-collateral-ratio position current-price))
    (liquidation-amount (get synthetic-amount position))
    (penalty-amount (/ (* (get collateral-amount position) LIQUIDATION-PENALTY) BASIS-POINTS))
  )
    ;; Check if position can be liquidated
    (asserts! (is-price-fresh asset-id) ERR-PRICE-TOO-OLD)
    (asserts! (< collateral-ratio LIQUIDATION-RATIO) ERR-LIQUIDATION-NOT-ALLOWED)
    
    ;; Liquidator must pay to cover the synthetic tokens
    (update-synthetic-balance tx-sender asset-id liquidation-amount false)
    
    ;; Remove user's position
    (map-delete user-positions { user: user, asset-id: asset-id })
    (map-delete synthetic-balances { user: user, asset-id: asset-id })
    
    ;; Transfer collateral to liquidator (minus penalty)
    (try! (as-contract (stx-transfer? 
      (- (get collateral-amount position) penalty-amount) 
      tx-sender 
      tx-sender)))
    
    ;; Add penalty to protocol treasury
    (var-set protocol-treasury (+ (var-get protocol-treasury) penalty-amount))
    
    ;; Update total supply
    (map-set real-estate-assets
      { asset-id: asset-id }
      (merge asset-data { total-supply: (- (get total-supply asset-data) liquidation-amount) })
    )
    
    (var-set total-synthetic-supply (- (var-get total-synthetic-supply) liquidation-amount))
    (ok true)
  )
)

;; Read-only functions

;; Get real estate asset information
(define-read-only (get-asset-info (asset-id (string-ascii 32)))
  (map-get? real-estate-assets { asset-id: asset-id })
)

;; Get user position
(define-read-only (get-user-position (user principal) (asset-id (string-ascii 32)))
  (map-get? user-positions { user: user, asset-id: asset-id })
)

;; Get synthetic token balance
(define-read-only (get-synthetic-balance (user principal) (asset-id (string-ascii 32)))
  (default-to u0 (get balance (map-get? synthetic-balances { user: user, asset-id: asset-id })))
)

;; Get current price feed
(define-read-only (get-price-feed (asset-id (string-ascii 32)))
  (map-get? price-feeds { asset-id: asset-id })
)

;; Calculate collateral ratio for a position
(define-read-only (calculate-position-health (user principal) (asset-id (string-ascii 32)))
  (match (map-get? user-positions { user: user, asset-id: asset-id })
    position 
    (match (map-get? real-estate-assets { asset-id: asset-id })
      asset-data (some (calculate-collateral-ratio position (get price-per-sqft asset-data)))
      none
    )
    none
  )
)

;; Get protocol statistics
(define-read-only (get-protocol-stats)
  {
    total-synthetic-supply: (var-get total-synthetic-supply),
    protocol-treasury: (var-get protocol-treasury),
    oracle-address: (var-get oracle-address)
  }
)

;; Private helper functions

;; Update synthetic token balance
(define-private (update-synthetic-balance (user principal) (asset-id (string-ascii 32)) (amount uint) (is-mint bool))
  (let ((current-balance (get-synthetic-balance user asset-id)))
    (map-set synthetic-balances
      { user: user, asset-id: asset-id }
      { balance: (if is-mint 
                   (+ current-balance amount) 
                   (- current-balance amount)) }
    )
  )
)

;; Calculate required collateral for minting
(define-private (calculate-required-collateral (synthetic-amount uint) (price uint))
  (/ (* (* synthetic-amount price) COLLATERAL-RATIO) BASIS-POINTS)
)

;; Calculate collateral return amount for burning
(define-private (calculate-collateral-return (position { collateral-amount: uint, synthetic-amount: uint, entry-price: uint, created-at: uint }) (burn-amount uint))
  (/ (* (get collateral-amount position) burn-amount) (get synthetic-amount position))
)

;; Calculate collateral ratio (in basis points)
(define-private (calculate-collateral-ratio (position { collateral-amount: uint, synthetic-amount: uint, entry-price: uint, created-at: uint }) (current-price uint))
  (if (is-eq (get synthetic-amount position) u0)
    u0
    (/ (* (get collateral-amount position) BASIS-POINTS) (* (get synthetic-amount position) current-price))
  )
)

;; Check if price is fresh enough
(define-private (is-price-fresh (asset-id (string-ascii 32)))
  (match (map-get? price-feeds { asset-id: asset-id })
    price-data (< (- block-height (get timestamp price-data)) MAX-PRICE-AGE)
    false
  )
)
