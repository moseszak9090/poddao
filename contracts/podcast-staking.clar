;; PodDAO - Decentralized Podcast Network Staking Contract
;; Enables listeners to stake STX on podcast creators and earn rewards

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-stake (err u103))
(define-constant err-no-rewards (err u104))
(define-constant err-cooldown-active (err u105))
(define-constant err-not-authorized (err u106))
(define-constant err-invalid-amount (err u107))
(define-constant err-podcast-inactive (err u108))
(define-constant err-platform-paused (err u109))
(define-constant err-invalid-percentage (err u110))
(define-constant err-no-stake-found (err u111))
(define-constant err-cooldown-not-complete (err u112))

;; Minimum stake amount (1 STX in microstacks)
(define-constant min-stake-amount u1000000)

;; Cooldown period for unstaking (144 blocks = ~1 day)
(define-constant unstake-cooldown-blocks u144)

;; Platform fee percentage (5%)
(define-constant platform-fee-percentage u5)

;; Data Variables
(define-data-var platform-paused bool false)
(define-data-var total-podcasts uint u0)
(define-data-var total-platform-fees uint u0)
(define-data-var next-podcast-id uint u1)

;; Podcast Data Structure
(define-map podcasts
  { podcast-id: uint }
  {
    creator: principal,
    name: (string-ascii 50),
    description: (string-ascii 200),
    total-staked: uint,
    reward-pool: uint,
    staker-count: uint,
    active: bool,
    created-at: uint,
    reward-rate: uint
  }
)

;; Creator to Podcast ID mapping
(define-map creator-podcasts
  { creator: principal }
  { podcast-id: uint }
)

;; Stake Position Data Structure
(define-map stakes
  { podcast-id: uint, staker: principal }
  {
    amount: uint,
    staked-at: uint,
    last-claim-at: uint,
    total-claimed: uint,
    unstake-requested-at: uint
  }
)

;; Podcast statistics tracking
(define-map podcast-stats
  { podcast-id: uint }
  {
    total-rewards-distributed: uint,
    total-stakes-count: uint,
    highest-stake: uint,
    last-reward-distribution: uint
  }
)

;; User statistics
(define-map user-stats
  { user: principal }
  {
    total-staked: uint,
    total-claimed: uint,
    podcast-count: uint
  }
)

;; Read-only functions

(define-read-only (get-podcast-info (podcast-id uint))
  (map-get? podcasts { podcast-id: podcast-id })
)

(define-read-only (get-stake-position (podcast-id uint) (staker principal))
  (map-get? stakes { podcast-id: podcast-id, staker: staker })
)

(define-read-only (get-creator-podcast (creator principal))
  (map-get? creator-podcasts { creator: creator })
)

(define-read-only (get-platform-status)
  {
    paused: (var-get platform-paused),
    total-podcasts: (var-get total-podcasts),
    total-fees: (var-get total-platform-fees),
    next-id: (var-get next-podcast-id)
  }
)

(define-read-only (get-podcast-stats (podcast-id uint))
  (map-get? podcast-stats { podcast-id: podcast-id })
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-stats { user: user })
)

(define-read-only (calculate-pending-rewards (podcast-id uint) (staker principal) (current-height uint))
  (let
    (
      (podcast-data (unwrap! (get-podcast-info podcast-id) (err err-not-found)))
      (stake-data (unwrap! (get-stake-position podcast-id staker) (err err-no-stake-found)))
      (blocks-since-claim (- current-height (get last-claim-at stake-data)))
      (reward-pool (get reward-pool podcast-data))
      (total-staked (get total-staked podcast-data))
      (staker-amount (get amount stake-data))
    )
    (if (is-eq total-staked u0)
      (ok u0)
      (ok (/ (* (* staker-amount blocks-since-claim) reward-pool) (* total-staked u1000)))
    )
  )
)

(define-read-only (is-cooldown-complete (podcast-id uint) (staker principal) (current-height uint))
  (let
    (
      (stake-data (unwrap! (get-stake-position podcast-id staker) (err err-no-stake-found)))
      (unstake-time (get unstake-requested-at stake-data))
    )
    (if (is-eq unstake-time u0)
      (ok false)
      (ok (>= current-height (+ unstake-time unstake-cooldown-blocks)))
    )
  )
)

;; Public functions

(define-public (register-podcast (name (string-ascii 50)) (description (string-ascii 200)) (initial-reward-rate uint))
  (let
    (
      (podcast-id (var-get next-podcast-id))
      (creator tx-sender)
    )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (is-none (get-creator-podcast creator)) err-already-exists)
    (asserts! (<= initial-reward-rate u100) err-invalid-percentage)
    
    (map-set podcasts
      { podcast-id: podcast-id }
      {
        creator: creator,
        name: name,
        description: description,
        total-staked: u0,
        reward-pool: u0,
        staker-count: u0,
        active: true,
        created-at: burn-block-height,
        reward-rate: initial-reward-rate
      }
    )
    
    (map-set creator-podcasts
      { creator: creator }
      { podcast-id: podcast-id }
    )
    
    (map-set podcast-stats
      { podcast-id: podcast-id }
      {
        total-rewards-distributed: u0,
        total-stakes-count: u0,
        highest-stake: u0,
        last-reward-distribution: burn-block-height
      }
    )
    
    (var-set next-podcast-id (+ podcast-id u1))
    (var-set total-podcasts (+ (var-get total-podcasts) u1))
    
    (ok podcast-id)
  )
)

(define-public (stake-on-podcast (podcast-id uint) (amount uint))
  (let
    (
      (staker tx-sender)
      (podcast-data (unwrap! (get-podcast-info podcast-id) err-not-found))
      (existing-stake (get-stake-position podcast-id staker))
      (is-new-staker (is-none existing-stake))
      (current-amount (if is-new-staker u0 (get amount (unwrap-panic existing-stake))))
      (new-stake-amount (+ current-amount amount))
    )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (get active podcast-data) err-podcast-inactive)
    (asserts! (>= amount min-stake-amount) err-insufficient-stake)
    
    (try! (stx-transfer? amount staker (as-contract tx-sender)))
    
    (map-set stakes
      { podcast-id: podcast-id, staker: staker }
      {
        amount: new-stake-amount,
        staked-at: (if is-new-staker burn-block-height (get staked-at (unwrap-panic existing-stake))),
        last-claim-at: burn-block-height,
        total-claimed: (if is-new-staker u0 (get total-claimed (unwrap-panic existing-stake))),
        unstake-requested-at: u0
      }
    )
    
    (map-set podcasts
      { podcast-id: podcast-id }
      (merge podcast-data {
        total-staked: (+ (get total-staked podcast-data) amount),
        staker-count: (if is-new-staker (+ (get staker-count podcast-data) u1) (get staker-count podcast-data))
      })
    )
    
    (let
      (
        (stats (default-to 
          { total-rewards-distributed: u0, total-stakes-count: u0, highest-stake: u0, last-reward-distribution: burn-block-height }
          (get-podcast-stats podcast-id)))
      )
      (map-set podcast-stats
        { podcast-id: podcast-id }
        (merge stats {
          total-stakes-count: (+ (get total-stakes-count stats) u1),
          highest-stake: (if (> new-stake-amount (get highest-stake stats)) new-stake-amount (get highest-stake stats))
        })
      )
    )
    
    (let
      (
        (user-stat (default-to { total-staked: u0, total-claimed: u0, podcast-count: u0 } (get-user-stats staker)))
      )
      (map-set user-stats
        { user: staker }
        (merge user-stat {
          total-staked: (+ (get total-staked user-stat) amount),
          podcast-count: (if is-new-staker (+ (get podcast-count user-stat) u1) (get podcast-count user-stat))
        })
      )
    )
    
    (ok new-stake-amount)
  )
)

(define-public (add-reward-pool (podcast-id uint) (amount uint))
  (let
    (
      (caller tx-sender)
      (podcast-data (unwrap! (get-podcast-info podcast-id) err-not-found))
      (platform-fee (/ (* amount platform-fee-percentage) u100))
      (reward-amount (- amount platform-fee))
    )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (is-eq caller (get creator podcast-data)) err-not-authorized)
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? amount caller (as-contract tx-sender)))
    
    (map-set podcasts
      { podcast-id: podcast-id }
      (merge podcast-data {
        reward-pool: (+ (get reward-pool podcast-data) reward-amount)
      })
    )
    
    (var-set total-platform-fees (+ (var-get total-platform-fees) platform-fee))
    
    (let
      (
        (stats (unwrap! (get-podcast-stats podcast-id) err-not-found))
      )
      (map-set podcast-stats
        { podcast-id: podcast-id }
        (merge stats { last-reward-distribution: burn-block-height })
      )
    )
    
    (ok reward-amount)
  )
)

(define-public (claim-rewards (podcast-id uint))
  (let
    (
      (staker tx-sender)
      (podcast-data (unwrap! (get-podcast-info podcast-id) err-not-found))
      (stake-data (unwrap! (get-stake-position podcast-id staker) err-no-stake-found))
      (pending-rewards (unwrap! (calculate-pending-rewards podcast-id staker burn-block-height) err-no-rewards))
    )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (get active podcast-data) err-podcast-inactive)
    (asserts! (> pending-rewards u0) err-no-rewards)
    (asserts! (>= (get reward-pool podcast-data) pending-rewards) err-no-rewards)
    
    (try! (as-contract (stx-transfer? pending-rewards tx-sender staker)))
    
    (map-set stakes
      { podcast-id: podcast-id, staker: staker }
      (merge stake-data {
        last-claim-at: burn-block-height,
        total-claimed: (+ (get total-claimed stake-data) pending-rewards)
      })
    )
    
    (map-set podcasts
      { podcast-id: podcast-id }
      (merge podcast-data {
        reward-pool: (- (get reward-pool podcast-data) pending-rewards)
      })
    )
    
    (let
      (
        (stats (unwrap! (get-podcast-stats podcast-id) err-not-found))
      )
      (map-set podcast-stats
        { podcast-id: podcast-id }
        (merge stats {
          total-rewards-distributed: (+ (get total-rewards-distributed stats) pending-rewards)
        })
      )
    )
    
    (let
      (
        (user-stat (unwrap! (get-user-stats staker) err-not-found))
      )
      (map-set user-stats
        { user: staker }
        (merge user-stat {
          total-claimed: (+ (get total-claimed user-stat) pending-rewards)
        })
      )
    )
    
    (ok pending-rewards)
  )
)

(define-public (request-unstake (podcast-id uint))
  (let
    (
      (staker tx-sender)
      (stake-data (unwrap! (get-stake-position podcast-id staker) err-no-stake-found))
    )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (is-eq (get unstake-requested-at stake-data) u0) err-cooldown-active)
    
    (map-set stakes
      { podcast-id: podcast-id, staker: staker }
      (merge stake-data { unstake-requested-at: burn-block-height })
    )
    
    (ok burn-block-height)
  )
)

(define-public (complete-unstake (podcast-id uint))
  (let
    (
      (staker tx-sender)
      (podcast-data (unwrap! (get-podcast-info podcast-id) err-not-found))
      (stake-data (unwrap! (get-stake-position podcast-id staker) err-no-stake-found))
      (unstake-time (get unstake-requested-at stake-data))
      (stake-amount (get amount stake-data))
    )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (> unstake-time u0) err-cooldown-not-complete)
    (asserts! (>= burn-block-height (+ unstake-time unstake-cooldown-blocks)) err-cooldown-not-complete)
    
    (try! (as-contract (stx-transfer? stake-amount tx-sender staker)))
    
    (map-delete stakes { podcast-id: podcast-id, staker: staker })
    
    (map-set podcasts
      { podcast-id: podcast-id }
      (merge podcast-data {
        total-staked: (- (get total-staked podcast-data) stake-amount),
        staker-count: (- (get staker-count podcast-data) u1)
      })
    )
    
    (let
      (
        (user-stat (unwrap! (get-user-stats staker) err-not-found))
      )
      (map-set user-stats
        { user: staker }
        (merge user-stat {
          total-staked: (- (get total-staked user-stat) stake-amount),
          podcast-count: (- (get podcast-count user-stat) u1)
        })
      )
    )
    
    (ok stake-amount)
  )
)

(define-public (toggle-podcast-status (podcast-id uint))
  (let
    (
      (caller tx-sender)
      (podcast-data (unwrap! (get-podcast-info podcast-id) err-not-found))
    )
    (asserts! (is-eq caller (get creator podcast-data)) err-not-authorized)
    
    (map-set podcasts
      { podcast-id: podcast-id }
      (merge podcast-data { active: (not (get active podcast-data)) })
    )
    
    (ok (not (get active podcast-data)))
  )
)

(define-public (update-reward-rate (podcast-id uint) (new-rate uint))
  (let
    (
      (caller tx-sender)
      (podcast-data (unwrap! (get-podcast-info podcast-id) err-not-found))
    )
    (asserts! (is-eq caller (get creator podcast-data)) err-not-authorized)
    (asserts! (<= new-rate u100) err-invalid-percentage)
    
    (map-set podcasts
      { podcast-id: podcast-id }
      (merge podcast-data { reward-rate: new-rate })
    )
    
    (ok new-rate)
  )
)

;; Admin functions

(define-public (toggle-platform-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set platform-paused (not (var-get platform-paused)))
    (ok (var-get platform-paused))
  )
)

(define-public (withdraw-platform-fees (recipient principal))
  (let
    (
      (fees (var-get total-platform-fees))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> fees u0) err-invalid-amount)
    
    (try! (as-contract (stx-transfer? fees tx-sender recipient)))
    (var-set total-platform-fees u0)
    
    (ok fees)
  )
)

;; title: podcast-staking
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

