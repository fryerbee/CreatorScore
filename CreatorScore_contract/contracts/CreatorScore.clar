;; title: CreatorScore
;; version: 1.0.0
;; summary: NFT creator reputation tracking system
;; description: Tracks creator authenticity, royalty compliance, and collection performance
;;              with metadata oracle integration for quality verification

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-creator-not-found (err u102))
(define-constant err-collection-not-found (err u103))
(define-constant err-invalid-score (err u104))
(define-constant err-oracle-not-authorized (err u105))
(define-constant err-already-verified (err u106))
(define-constant err-not-verified (err u107))

;; Score weight constants (out of 100)
(define-constant authenticity-weight u30)
(define-constant royalty-weight u30)
(define-constant performance-weight u25)
(define-constant metadata-weight u15)

;; data vars
(define-data-var oracle-fee uint u1000000) ;; 1 STX in microSTX

;; data maps

;; Creator profile and reputation
(define-map creators
  principal
  {
    verified: bool,
    authenticity-score: uint,
    royalty-compliance-score: uint,
    total-collections: uint,
    total-sales-volume: uint,
    joined-height: uint
  }
)

;; Collection performance metrics
(define-map collections
  { creator: principal, collection-id: uint }
  {
    name: (string-ascii 50),
    total-items: uint,
    items-sold: uint,
    total-volume: uint,
    avg-sale-price: uint,
    performance-score: uint,
    metadata-quality-score: uint,
    metadata-verified: bool,
    royalty-percentage: uint,
    royalty-payments-received: uint,
    royalty-payments-expected: uint
  }
)

;; Oracle addresses authorized to verify metadata
(define-map authorized-oracles principal bool)

;; Metadata verification records
(define-map metadata-verifications
  { creator: principal, collection-id: uint }
  {
    oracle: principal,
    verified-at: uint,
    quality-score: uint,
    ipfs-verified: bool,
    standards-compliant: bool
  }
)

;; Royalty compliance tracking
(define-map royalty-records
  { creator: principal, collection-id: uint, sale-id: uint }
  {
    sale-price: uint,
    royalty-paid: uint,
    royalty-expected: uint,
    timestamp: uint
  }
)

;; Collection ID counter per creator
(define-map creator-collection-counter principal uint)

;; public functions

;; Register a new creator
(define-public (register-creator)
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? creators caller)) err-already-verified)
    (ok (map-set creators caller
      {
        verified: false,
        authenticity-score: u50,
        royalty-compliance-score: u50,
        total-collections: u0,
        total-sales-volume: u0,
        joined-height: stacks-block-height
      }
    ))
  )
)

;; Create a new collection
(define-public (create-collection
  (name (string-ascii 50))
  (total-items uint)
  (royalty-percentage uint))
  (let
    (
      (caller tx-sender)
      (creator-data (unwrap! (map-get? creators caller) err-creator-not-found))
      (current-counter (default-to u0 (map-get? creator-collection-counter caller)))
      (new-collection-id (+ current-counter u1))
    )
    ;; Validate royalty percentage (0-25%)
    (asserts! (<= royalty-percentage u2500) err-invalid-score)

    ;; Update creator's collection count
    (map-set creators caller
      (merge creator-data { total-collections: (+ (get total-collections creator-data) u1) })
    )

    ;; Create collection
    (map-set collections
      { creator: caller, collection-id: new-collection-id }
      {
        name: name,
        total-items: total-items,
        items-sold: u0,
        total-volume: u0,
        avg-sale-price: u0,
        performance-score: u50,
        metadata-quality-score: u0,
        metadata-verified: false,
        royalty-percentage: royalty-percentage,
        royalty-payments-received: u0,
        royalty-payments-expected: u0
      }
    )

    ;; Update counter
    (map-set creator-collection-counter caller new-collection-id)
    (ok new-collection-id)
  )
)

;; Record a sale for a collection
(define-public (record-sale
  (creator principal)
  (collection-id uint)
  (sale-price uint))
  (let
    (
      (collection-key { creator: creator, collection-id: collection-id })
      (collection-data (unwrap! (map-get? collections collection-key) err-collection-not-found))
      (creator-data (unwrap! (map-get? creators creator) err-creator-not-found))
      (new-items-sold (+ (get items-sold collection-data) u1))
      (new-total-volume (+ (get total-volume collection-data) sale-price))
      (new-avg-price (/ new-total-volume new-items-sold))
      (expected-royalty (/ (* sale-price (get royalty-percentage collection-data)) u10000))
    )
    ;; Update collection metrics
    (map-set collections collection-key
      (merge collection-data
        {
          items-sold: new-items-sold,
          total-volume: new-total-volume,
          avg-sale-price: new-avg-price,
          royalty-payments-expected: (+ (get royalty-payments-expected collection-data) expected-royalty)
        }
      )
    )

    ;; Update creator total volume
    (map-set creators creator
      (merge creator-data
        { total-sales-volume: (+ (get total-sales-volume creator-data) sale-price) }
      )
    )

    (ok true)
  )
)

;; Record royalty payment
(define-public (record-royalty-payment
  (creator principal)
  (collection-id uint)
  (sale-id uint)
  (sale-price uint)
  (royalty-paid uint))
  (let
    (
      (collection-key { creator: creator, collection-id: collection-id })
      (collection-data (unwrap! (map-get? collections collection-key) err-collection-not-found))
      (expected-royalty (/ (* sale-price (get royalty-percentage collection-data)) u10000))
    )
    ;; Record the royalty payment
    (map-set royalty-records
      { creator: creator, collection-id: collection-id, sale-id: sale-id }
      {
        sale-price: sale-price,
        royalty-paid: royalty-paid,
        royalty-expected: expected-royalty,
        timestamp: stacks-block-height
      }
    )

    ;; Update collection royalty tracking
    (map-set collections collection-key
      (merge collection-data
        {
          royalty-payments-received: (+ (get royalty-payments-received collection-data) royalty-paid)
        }
      )
    )

    ;; Recalculate royalty compliance score
    (try! (update-royalty-compliance-score creator collection-id))
    (ok true)
  )
)

;; Oracle submits metadata verification
(define-public (verify-metadata
  (creator principal)
  (collection-id uint)
  (quality-score uint)
  (ipfs-verified bool)
  (standards-compliant bool))
  (let
    (
      (caller tx-sender)
      (collection-key { creator: creator, collection-id: collection-id })
      (collection-data (unwrap! (map-get? collections collection-key) err-collection-not-found))
    )
    ;; Check oracle authorization
    (asserts! (default-to false (map-get? authorized-oracles caller)) err-oracle-not-authorized)

    ;; Validate quality score (0-100)
    (asserts! (<= quality-score u100) err-invalid-score)

    ;; Record verification
    (map-set metadata-verifications
      { creator: creator, collection-id: collection-id }
      {
        oracle: caller,
        verified-at: stacks-block-height,
        quality-score: quality-score,
        ipfs-verified: ipfs-verified,
        standards-compliant: standards-compliant
      }
    )

    ;; Update collection
    (map-set collections collection-key
      (merge collection-data
        {
          metadata-quality-score: quality-score,
          metadata-verified: true
        }
      )
    )

    ;; Recalculate overall creator score
    (try! (update-creator-score creator))
    (ok true)
  )
)

;; Update performance score based on collection metrics
(define-public (update-performance-score (creator principal) (collection-id uint))
  (let
    (
      (collection-key { creator: creator, collection-id: collection-id })
      (collection-data (unwrap! (map-get? collections collection-key) err-collection-not-found))
      (sell-through-rate (if (> (get total-items collection-data) u0)
        (/ (* (get items-sold collection-data) u100) (get total-items collection-data))
        u0))
      (volume-score (if (> (get total-volume collection-data) u10000000000) ;; > 10,000 STX
        u100
        (min-uint u100 (/ (get total-volume collection-data) u100000000)))) ;; Scale to 100
      (performance-score (/ (+ sell-through-rate volume-score) u2))
    )
    (ok (map-set collections collection-key
      (merge collection-data { performance-score: performance-score })
    ))
  )
)

;; Update royalty compliance score
(define-public (update-royalty-compliance-score (creator principal) (collection-id uint))
  (let
    (
      (collection-key { creator: creator, collection-id: collection-id })
      (collection-data (unwrap! (map-get? collections collection-key) err-collection-not-found))
      (expected (get royalty-payments-expected collection-data))
      (received (get royalty-payments-received collection-data))
      (compliance-score (if (> expected u0)
        (min-uint u100 (/ (* received u100) expected))
        u100))
    )
    (ok compliance-score)
  )
)

;; Calculate and update overall creator score
(define-public (update-creator-score (creator principal))
  (let
    (
      (creator-data (unwrap! (map-get? creators creator) err-creator-not-found))
      (avg-royalty-score (get-avg-royalty-compliance creator))
      (avg-performance-score (get-avg-performance-score creator))
      (avg-metadata-score (get-avg-metadata-score creator))
    )
    ;; Weighted average of all scores
    (ok (map-set creators creator
      (merge creator-data
        {
          royalty-compliance-score: avg-royalty-score
        }
      )
    ))
  )
)

;; Verify creator authenticity (owner only)
(define-public (verify-creator (creator principal) (authenticity-score uint))
  (let
    (
      (creator-data (unwrap! (map-get? creators creator) err-creator-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= authenticity-score u100) err-invalid-score)

    (ok (map-set creators creator
      (merge creator-data
        {
          verified: true,
          authenticity-score: authenticity-score
        }
      )
    ))
  )
)

;; Authorize oracle (owner only)
(define-public (authorize-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-oracles oracle true))
  )
)

;; Revoke oracle authorization (owner only)
(define-public (revoke-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-oracles oracle false))
  )
)

;; Update oracle fee (owner only)
(define-public (set-oracle-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set oracle-fee new-fee))
  )
)

;; read only functions

;; Get creator profile
(define-read-only (get-creator (creator principal))
  (map-get? creators creator)
)

;; Get collection details
(define-read-only (get-collection (creator principal) (collection-id uint))
  (map-get? collections { creator: creator, collection-id: collection-id })
)

;; Get metadata verification
(define-read-only (get-metadata-verification (creator principal) (collection-id uint))
  (map-get? metadata-verifications { creator: creator, collection-id: collection-id })
)

;; Get royalty record
(define-read-only (get-royalty-record (creator principal) (collection-id uint) (sale-id uint))
  (map-get? royalty-records { creator: creator, collection-id: collection-id, sale-id: sale-id })
)

;; Check if oracle is authorized
(define-read-only (is-oracle-authorized (oracle principal))
  (default-to false (map-get? authorized-oracles oracle))
)

;; Get current oracle fee
(define-read-only (get-oracle-fee)
  (var-get oracle-fee)
)

;; Calculate overall creator reputation score
(define-read-only (get-creator-reputation-score (creator principal))
  (match (map-get? creators creator)
    creator-data
      (let
        (
          (auth-score (get authenticity-score creator-data))
          (royalty-score (get royalty-compliance-score creator-data))
          (perf-score (get-avg-performance-score creator))
          (meta-score (get-avg-metadata-score creator))
          (weighted-score (+
            (/ (* auth-score authenticity-weight) u100)
            (/ (* royalty-score royalty-weight) u100)
            (/ (* perf-score performance-weight) u100)
            (/ (* meta-score metadata-weight) u100)
          ))
        )
        (ok weighted-score)
      )
    err-creator-not-found
  )
)

;; Get collection count for creator
(define-read-only (get-creator-collection-count (creator principal))
  (default-to u0 (map-get? creator-collection-counter creator))
)

;; private functions

;; Helper function to get minimum of two uints
(define-private (min-uint (a uint) (b uint))
  (if (<= a b) a b)
)

;; Calculate average royalty compliance across all collections
(define-private (get-avg-royalty-compliance (creator principal))
  (match (map-get? creators creator)
    creator-data
      (let
        ((total-collections (get total-collections creator-data)))
        (if (> total-collections u0)
          (let
            ((result (fold calculate-royalty-compliance-fold
              (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10)
              { creator: creator, total: u0, count: u0, max: total-collections }
            )))
            (if (> (get count result) u0)
              (/ (get total result) (get count result))
              u50
            )
          )
          u50
        )
      )
    u50
  )
)

;; Calculate average performance score across all collections
(define-private (get-avg-performance-score (creator principal))
  (match (map-get? creators creator)
    creator-data
      (let
        ((total-collections (get total-collections creator-data)))
        (if (> total-collections u0)
          (let
            ((result (fold calculate-performance-fold
              (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10)
              { creator: creator, total: u0, count: u0, max: total-collections }
            )))
            (if (> (get count result) u0)
              (/ (get total result) (get count result))
              u50
            )
          )
          u50
        )
      )
    u50
  )
)

;; Calculate average metadata quality score
(define-private (get-avg-metadata-score (creator principal))
  (match (map-get? creators creator)
    creator-data
      (let
        ((total-collections (get total-collections creator-data)))
        (if (> total-collections u0)
          (let
            ((result (fold calculate-metadata-fold
              (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10)
              { creator: creator, total: u0, count: u0, max: total-collections }
            )))
            (if (> (get count result) u0)
              (/ (get total result) (get count result))
              u0
            )
          )
          u0
        )
      )
    u0
  )
)

;; Fold function for royalty compliance calculation
(define-private (calculate-royalty-compliance-fold
  (collection-id uint)
  (acc { creator: principal, total: uint, count: uint, max: uint }))
  (if (> collection-id (get max acc))
    acc
    (match (map-get? collections { creator: (get creator acc), collection-id: collection-id })
      collection-data
        (let
          (
            (expected (get royalty-payments-expected collection-data))
            (received (get royalty-payments-received collection-data))
            (score (if (> expected u0)
              (min-uint u100 (/ (* received u100) expected))
              u100))
          )
          {
            creator: (get creator acc),
            total: (if (> expected u0) (+ (get total acc) score) (get total acc)),
            count: (if (> expected u0) (+ (get count acc) u1) (get count acc)),
            max: (get max acc)
          }
        )
      acc
    )
  )
)

;; Fold function for performance score calculation
(define-private (calculate-performance-fold
  (collection-id uint)
  (acc { creator: principal, total: uint, count: uint, max: uint }))
  (if (> collection-id (get max acc))
    acc
    (match (map-get? collections { creator: (get creator acc), collection-id: collection-id })
      collection-data
        {
          creator: (get creator acc),
          total: (+ (get total acc) (get performance-score collection-data)),
          count: (+ (get count acc) u1),
          max: (get max acc)
        }
      acc
    )
  )
)

;; Fold function for metadata score calculation
(define-private (calculate-metadata-fold
  (collection-id uint)
  (acc { creator: principal, total: uint, count: uint, max: uint }))
  (if (> collection-id (get max acc))
    acc
    (match (map-get? collections { creator: (get creator acc), collection-id: collection-id })
      collection-data
        (if (get metadata-verified collection-data)
          {
            creator: (get creator acc),
            total: (+ (get total acc) (get metadata-quality-score collection-data)),
            count: (+ (get count acc) u1),
            max: (get max acc)
          }
          acc
        )
      acc
    )
  )
)
