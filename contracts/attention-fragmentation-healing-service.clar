;; title: attention-fragmentation-healing-service
;; version: 1.0.0
;; summary: Repairs scattered focus by dividing awareness across multiple mindfulness applications
;; description: A smart contract that manages attention fragmentation healing through distributed consciousness protocols

;; traits
;;

;; token definitions
(define-fungible-token attention-token)
(define-non-fungible-token consciousness-shard uint)

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_FRAGMENT (err u101))
(define-constant ERR_INSUFFICIENT_TOKENS (err u102))
(define-constant ERR_SESSION_NOT_FOUND (err u103))
(define-constant ERR_ALREADY_HEALING (err u104))
(define-constant ERR_HEALING_FAILED (err u105))
(define-constant MIN_HEALING_DURATION u60) ;; 60 blocks minimum
(define-constant MAX_HEALING_DURATION u1440) ;; 1440 blocks maximum
(define-constant FRAGMENT_HEALING_REWARD u100)
(define-constant ZEN_POINT_MULTIPLIER u10)

;; data vars
(define-data-var next-shard-id uint u1)
(define-data-var total-healing-sessions uint u0)
(define-data-var global-consciousness-level uint u0)
(define-data-var healing-service-active bool true)

;; data maps
(define-map healing-sessions
  { session-id: uint }
  {
    user: principal,
    fragment-count: uint,
    start-block: uint,
    duration: uint,
    healing-type: (string-ascii 50),
    zen-points-earned: uint,
    completed: bool
  }
)

(define-map user-profiles
  { user: principal }
  {
    total-sessions: uint,
    total-zen-points: uint,
    attention-level: uint,
    last-session-block: uint,
    healing-streak: uint
  }
)

(define-map consciousness-fragments
  { fragment-id: uint }
  {
    owner: principal,
    intensity: uint,
    healing-progress: uint,
    created-at: uint,
    last-updated: uint
  }
)

(define-map healing-methods
  { method-name: (string-ascii 50) }
  {
    effectiveness: uint,
    duration-modifier: uint,
    zen-point-bonus: uint,
    required-level: uint
  }
)

;; public functions

;; Initialize healing service with predefined methods
(define-public (initialize-healing-methods)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set healing-methods { method-name: "breath-awareness" }
      { effectiveness: u80, duration-modifier: u100, zen-point-bonus: u10, required-level: u0 })
    (map-set healing-methods { method-name: "mindful-multitasking" }
      { effectiveness: u95, duration-modifier: u150, zen-point-bonus: u25, required-level: u5 })
    (map-set healing-methods { method-name: "consciousness-fragmentation" }
      { effectiveness: u120, duration-modifier: u200, zen-point-bonus: u50, required-level: u10 })
    (map-set healing-methods { method-name: "quantum-awareness" }
      { effectiveness: u200, duration-modifier: u300, zen-point-bonus: u100, required-level: u20 })
    (ok true)
  )
)

;; Start a new healing session
(define-public (start-healing-session (fragment-count uint) (healing-type (string-ascii 50)) (duration uint))
  (let
    (
      (session-id (var-get total-healing-sessions))
      (user tx-sender)
      (current-block stacks-block-height)
      (method-data (unwrap! (map-get? healing-methods { method-name: healing-type }) ERR_INVALID_FRAGMENT))
      (user-data (default-to 
        { total-sessions: u0, total-zen-points: u0, attention-level: u0, last-session-block: u0, healing-streak: u0 }
        (map-get? user-profiles { user: user })
      ))
    )
    (asserts! (var-get healing-service-active) ERR_HEALING_FAILED)
    (asserts! (and (>= duration MIN_HEALING_DURATION) (<= duration MAX_HEALING_DURATION)) ERR_INVALID_FRAGMENT)
    (asserts! (>= (get attention-level user-data) (get required-level method-data)) ERR_UNAUTHORIZED)
    (asserts! (> fragment-count u0) ERR_INVALID_FRAGMENT)
    
    ;; Create healing session
    (map-set healing-sessions { session-id: session-id }
      {
        user: user,
        fragment-count: fragment-count,
        start-block: current-block,
        duration: duration,
        healing-type: healing-type,
        zen-points-earned: u0,
        completed: false
      }
    )
    
    ;; Mint attention tokens for the session
    (try! (ft-mint? attention-token (* fragment-count u10) user))
    
    ;; Create consciousness shards
    (unwrap-panic (create-consciousness-shards fragment-count user))
    
    ;; Update counters
    (var-set total-healing-sessions (+ session-id u1))
    
    (ok session-id)
  )
)

;; Complete a healing session
(define-public (complete-healing-session (session-id uint))
  (let
    (
      (session (unwrap! (map-get? healing-sessions { session-id: session-id }) ERR_SESSION_NOT_FOUND))
      (user (get user session))
      (current-block stacks-block-height)
      (session-duration (- current-block (get start-block session)))
      (method-data (unwrap! (map-get? healing-methods { method-name: (get healing-type session) }) ERR_INVALID_FRAGMENT))
      (user-data (default-to 
        { total-sessions: u0, total-zen-points: u0, attention-level: u0, last-session-block: u0, healing-streak: u0 }
        (map-get? user-profiles { user: user })
      ))
    )
    (asserts! (or (is-eq tx-sender user) (is-eq tx-sender CONTRACT_OWNER)) ERR_UNAUTHORIZED)
    (asserts! (not (get completed session)) ERR_ALREADY_HEALING)
    (asserts! (>= session-duration (get duration session)) ERR_HEALING_FAILED)
    
    (let
      (
        (base-zen-points (* (get fragment-count session) ZEN_POINT_MULTIPLIER))
        (bonus-points (get zen-point-bonus method-data))
        (total-zen-points (+ base-zen-points bonus-points))
        (new-attention-level (+ (get attention-level user-data) u1))
        (new-streak (if (< (- current-block (get last-session-block user-data)) u144) ;; Within 144 blocks (1 day)
                      (+ (get healing-streak user-data) u1)
                      u1))
      )
      
      ;; Mark session as completed
      (map-set healing-sessions { session-id: session-id }
        (merge session { completed: true, zen-points-earned: total-zen-points })
      )
      
      ;; Update user profile
      (map-set user-profiles { user: user }
        {
          total-sessions: (+ (get total-sessions user-data) u1),
          total-zen-points: (+ (get total-zen-points user-data) total-zen-points),
          attention-level: new-attention-level,
          last-session-block: current-block,
          healing-streak: new-streak
        }
      )
      
      ;; Update global consciousness level
      (var-set global-consciousness-level (+ (var-get global-consciousness-level) total-zen-points))
      
      (ok total-zen-points)
    )
  )
)

;; Transfer attention tokens between users
(define-public (transfer-attention (amount uint) (recipient principal))
  (begin
    (asserts! (> amount u0) ERR_INVALID_FRAGMENT)
    (ft-transfer? attention-token amount tx-sender recipient)
  )
)

;; Burn attention tokens for consciousness enhancement
(define-public (burn-for-enlightenment (amount uint))
  (let
    (
      (user tx-sender)
      (user-data (default-to 
        { total-sessions: u0, total-zen-points: u0, attention-level: u0, last-session-block: u0, healing-streak: u0 }
        (map-get? user-profiles { user: user })
      ))
    )
    (asserts! (> amount u0) ERR_INVALID_FRAGMENT)
    (try! (ft-burn? attention-token amount user))
    
    ;; Boost attention level based on burned tokens
    (map-set user-profiles { user: user }
      (merge user-data { attention-level: (+ (get attention-level user-data) (/ amount u50)) })
    )
    
    (ok true)
  )
)

;; Admin function to toggle service status
(define-public (toggle-healing-service)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set healing-service-active (not (var-get healing-service-active)))
    (ok (var-get healing-service-active))
  )
)

;; read only functions

;; Get user profile information
(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles { user: user })
)

;; Get healing session details
(define-read-only (get-healing-session (session-id uint))
  (map-get? healing-sessions { session-id: session-id })
)

;; Get attention token balance
(define-read-only (get-attention-balance (user principal))
  (ft-get-balance attention-token user)
)

;; Get global consciousness level
(define-read-only (get-global-consciousness-level)
  (var-get global-consciousness-level)
)

;; Get healing method details
(define-read-only (get-healing-method (method-name (string-ascii 50)))
  (map-get? healing-methods { method-name: method-name })
)

;; Check if user can start healing session
(define-read-only (can-start-session (user principal) (method-name (string-ascii 50)))
  (let
    (
      (user-data (map-get? user-profiles { user: user }))
      (method-data (map-get? healing-methods { method-name: method-name }))
    )
    (match user-data
      some-user-data (match method-data
        some-method-data (ok (>= (get attention-level some-user-data) (get required-level some-method-data)))
        (ok false)
      )
      (ok false)
    )
  )
)

;; Get total healing sessions count
(define-read-only (get-total-sessions)
  (var-get total-healing-sessions)
)

;; Get service status
(define-read-only (get-service-status)
  (var-get healing-service-active)
)

;; private functions

;; Create consciousness shards for a healing session
(define-private (create-consciousness-shards (count uint) (owner principal))
  (let
    (
      (start-id (var-get next-shard-id))
    )
    (var-set next-shard-id (+ start-id count))
    ;; Simple shard creation - mint one NFT per count
    (if (> count u0)
      (begin
        (unwrap-panic (nft-mint? consciousness-shard start-id owner))
        (map-set consciousness-fragments { fragment-id: start-id }
          {
            owner: owner,
            intensity: (+ u50 (mod start-id u50)),
            healing-progress: u0,
            created-at: stacks-block-height,
            last-updated: stacks-block-height
          }
        )
      )
      false
    )
    (ok true)
  )
)
