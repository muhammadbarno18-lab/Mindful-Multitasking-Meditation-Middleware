;; title: zen-interrupt-load-balancer
;; version: 1.0.0
;; summary: Distributes enlightenment requests across multiple consciousness servers
;; description: A smart contract that manages load balancing for zen interrupts and consciousness traffic distribution

;; traits
;;

;; token definitions
(define-fungible-token enlightenment-token)
(define-non-fungible-token consciousness-server-license uint)

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_SERVER_NOT_FOUND (err u201))
(define-constant ERR_SERVER_OVERLOADED (err u202))
(define-constant ERR_INVALID_REQUEST (err u203))
(define-constant ERR_INSUFFICIENT_CAPACITY (err u204))
(define-constant ERR_SERVER_OFFLINE (err u205))
(define-constant ERR_REQUEST_FAILED (err u206))
(define-constant MAX_SERVERS_COUNT u50)
(define-constant MAX_REQUESTS_PER_BLOCK u100)
(define-constant SERVER_HEALTH_THRESHOLD u80)
(define-constant ENLIGHTENMENT_REWARD_BASE u25)
(define-constant LOAD_BALANCE_FEE u5)

;; data vars
(define-data-var next-server-id uint u1)
(define-data-var next-request-id uint u1)
(define-data-var total-servers uint u0)
(define-data-var total-requests uint u0)
(define-data-var load-balancer-active bool true)
(define-data-var current-round-robin uint u0)

;; data maps
(define-map consciousness-servers
  { server-id: uint }
  {
    owner: principal,
    capacity: uint,
    current-load: uint,
    health-score: uint,
    location: (string-ascii 50),
    server-type: (string-ascii 30),
    is-active: bool,
    last-ping: uint,
    total-requests-served: uint,
    enlightenment-level: uint
  }
)

(define-map enlightenment-requests
  { request-id: uint }
  {
    requester: principal,
    request-type: (string-ascii 50),
    priority: uint,
    assigned-server: (optional uint),
    status: (string-ascii 20),
    created-at: uint,
    completed-at: (optional uint),
    processing-time: uint,
    enlightenment-gained: uint
  }
)

(define-map server-performance
  { server-id: uint, day: uint }
  {
    requests-handled: uint,
    average-response-time: uint,
    uptime-percentage: uint,
    enlightenment-distributed: uint
  }
)

(define-map request-queues
  { priority-level: uint }
  {
    queue-length: uint,
    average-wait-time: uint,
    last-processed: uint
  }
)

(define-map user-request-history
  { user: principal }
  {
    total-requests: uint,
    successful-requests: uint,
    total-enlightenment-received: uint,
    last-request-block: uint,
    priority-score: uint
  }
)

;; public functions

;; Register a new consciousness server
(define-public (register-consciousness-server (capacity uint) (location (string-ascii 50)) (server-type (string-ascii 30)))
  (let
    (
      (server-id (var-get next-server-id))
      (owner tx-sender)
    )
    (asserts! (< (var-get total-servers) MAX_SERVERS_COUNT) ERR_INSUFFICIENT_CAPACITY)
    (asserts! (> capacity u0) ERR_INVALID_REQUEST)
    
    ;; Create server entry
    (map-set consciousness-servers { server-id: server-id }
      {
        owner: owner,
        capacity: capacity,
        current-load: u0,
        health-score: u100,
        location: location,
        server-type: server-type,
        is-active: true,
        last-ping: stacks-block-height,
        total-requests-served: u0,
        enlightenment-level: u1
      }
    )
    
    ;; Mint server license NFT
    (try! (nft-mint? consciousness-server-license server-id owner))
    
    ;; Update counters
    (var-set next-server-id (+ server-id u1))
    (var-set total-servers (+ (var-get total-servers) u1))
    
    (ok server-id)
  )
)

;; Submit enlightenment request
(define-public (submit-enlightenment-request (request-type (string-ascii 50)) (priority uint))
  (let
    (
      (request-id (var-get next-request-id))
      (requester tx-sender)
      (user-history (default-to
        { total-requests: u0, successful-requests: u0, total-enlightenment-received: u0, last-request-block: u0, priority-score: u1 }
        (map-get? user-request-history { user: requester })
      ))
      (effective-priority (if (<= priority (get priority-score user-history)) priority (get priority-score user-history)))
    )
    (asserts! (var-get load-balancer-active) ERR_REQUEST_FAILED)
    (asserts! (and (>= effective-priority u1) (<= effective-priority u5)) ERR_INVALID_REQUEST)
    
    ;; Create request entry
    (map-set enlightenment-requests { request-id: request-id }
      {
        requester: requester,
        request-type: request-type,
        priority: effective-priority,
        assigned-server: none,
        status: "pending",
        created-at: stacks-block-height,
        completed-at: none,
        processing-time: u0,
        enlightenment-gained: u0
      }
    )
    
    ;; Update user history
    (map-set user-request-history { user: requester }
      (merge user-history { 
        total-requests: (+ (get total-requests user-history) u1),
        last-request-block: stacks-block-height
      })
    )
    
    ;; Update counters
    (var-set next-request-id (+ request-id u1))
    (var-set total-requests (+ (var-get total-requests) u1))
    
    (ok request-id)
  )
)

;; Complete an enlightenment request
(define-public (complete-enlightenment-request (request-id uint) (processing-time uint))
  (let
    (
      (request (unwrap! (map-get? enlightenment-requests { request-id: request-id }) ERR_INVALID_REQUEST))
      (server-id (unwrap! (get assigned-server request) ERR_SERVER_NOT_FOUND))
      (server (unwrap! (map-get? consciousness-servers { server-id: server-id }) ERR_SERVER_NOT_FOUND))
      (requester (get requester request))
    )
    (asserts! (is-eq tx-sender (get owner server)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status request) "processing") ERR_INVALID_REQUEST)
    
    (let
      (
        (enlightenment-reward (* ENLIGHTENMENT_REWARD_BASE (get priority request)))
        (user-history (default-to
          { total-requests: u0, successful-requests: u0, total-enlightenment-received: u0, last-request-block: u0, priority-score: u1 }
          (map-get? user-request-history { user: requester })
        ))
      )
      
      ;; Mark request as completed
      (map-set enlightenment-requests { request-id: request-id }
        (merge request {
          status: "completed",
          completed-at: (some stacks-block-height),
          processing-time: processing-time,
          enlightenment-gained: enlightenment-reward
        })
      )
      
      ;; Update server load and stats
      (map-set consciousness-servers { server-id: server-id }
        (merge server {
          current-load: (- (get current-load server) u1),
          total-requests-served: (+ (get total-requests-served server) u1),
          enlightenment-level: (+ (get enlightenment-level server) u1)
        })
      )
      
      ;; Update user history
      (map-set user-request-history { user: requester }
        (merge user-history {
          successful-requests: (+ (get successful-requests user-history) u1),
          total-enlightenment-received: (+ (get total-enlightenment-received user-history) enlightenment-reward),
          priority-score: (if (<= (+ (get priority-score user-history) u1) u5) (+ (get priority-score user-history) u1) u5)
        })
      )
      
      ;; Mint enlightenment tokens to requester
      (try! (ft-mint? enlightenment-token enlightenment-reward requester))
      
      (ok enlightenment-reward)
    )
  )
)

;; Update server health (ping)
(define-public (update-server-health (server-id uint) (health-score uint))
  (let
    (
      (server (unwrap! (map-get? consciousness-servers { server-id: server-id }) ERR_SERVER_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get owner server)) ERR_UNAUTHORIZED)
    (asserts! (and (>= health-score u0) (<= health-score u100)) ERR_INVALID_REQUEST)
    
    ;; Update server health and last ping
    (map-set consciousness-servers { server-id: server-id }
      (merge server {
        health-score: health-score,
        last-ping: stacks-block-height,
        is-active: (>= health-score SERVER_HEALTH_THRESHOLD)
      })
    )
    
    (ok true)
  )
)

;; Scale server capacity
(define-public (scale-server-capacity (server-id uint) (new-capacity uint))
  (let
    (
      (server (unwrap! (map-get? consciousness-servers { server-id: server-id }) ERR_SERVER_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get owner server)) ERR_UNAUTHORIZED)
    (asserts! (>= new-capacity (get current-load server)) ERR_SERVER_OVERLOADED)
    
    (map-set consciousness-servers { server-id: server-id }
      (merge server { capacity: new-capacity })
    )
    
    (ok true)
  )
)

;; Admin function to toggle load balancer
(define-public (toggle-load-balancer)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set load-balancer-active (not (var-get load-balancer-active)))
    (ok (var-get load-balancer-active))
  )
)

;; Assign request to a server
(define-public (assign-request (request-id uint))
  (let
    (
      (request (unwrap! (map-get? enlightenment-requests { request-id: request-id }) ERR_INVALID_REQUEST))
      (available-server-id (get-next-available-server))
    )
    (asserts! (is-eq (get status request) "pending") ERR_INVALID_REQUEST)
    (asserts! (> available-server-id u0) ERR_SERVER_OVERLOADED)
    
    ;; Update request with assigned server
    (map-set enlightenment-requests { request-id: request-id }
      (merge request { assigned-server: (some available-server-id), status: "processing" })
    )
    
    ;; Update server load
    (let ((server (unwrap! (map-get? consciousness-servers { server-id: available-server-id }) ERR_SERVER_NOT_FOUND)))
      (map-set consciousness-servers { server-id: available-server-id }
        (merge server { current-load: (+ (get current-load server) u1) })
      )
    )
    
    ;; Update round-robin counter
    (var-set current-round-robin 
      (if (< available-server-id (var-get total-servers)) (+ available-server-id u1) u1)
    )
    
    (ok available-server-id)
  )
)

;; Transfer enlightenment tokens
(define-public (transfer-enlightenment (amount uint) (recipient principal))
  (begin
    (asserts! (> amount u0) ERR_INVALID_REQUEST)
    (ft-transfer? enlightenment-token amount tx-sender recipient)
  )
)

;; read only functions

;; Get server information
(define-read-only (get-server-info (server-id uint))
  (map-get? consciousness-servers { server-id: server-id })
)

;; Get request details
(define-read-only (get-request-details (request-id uint))
  (map-get? enlightenment-requests { request-id: request-id })
)

;; Get user request history
(define-read-only (get-user-history (user principal))
  (map-get? user-request-history { user: user })
)

;; Get enlightenment token balance
(define-read-only (get-enlightenment-balance (user principal))
  (ft-get-balance enlightenment-token user)
)

;; Find optimal server for load balancing
(define-read-only (find-optimal-server (priority uint))
  (let
    (
      (current-round (var-get current-round-robin))
      (next-round (if (< current-round (var-get total-servers)) (+ current-round u1) u1))
    )
    ;; Simple round-robin for now, can be enhanced with more sophisticated algorithms
    (get-server-info next-round)
  )
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-servers: (var-get total-servers),
    total-requests: (var-get total-requests),
    load-balancer-active: (var-get load-balancer-active),
    current-round-robin: (var-get current-round-robin)
  }
)

;; Get server load statistics
(define-read-only (get-load-stats)
  (let
    (
      (active-servers (get-active-server-count))
    )
    {
      active-servers: active-servers,
      average-load: (if (> active-servers u0) (/ (get-total-load) active-servers) u0)
    }
  )
)

;; Check if server can handle request
(define-read-only (can-server-handle-request (server-id uint))
  (match (map-get? consciousness-servers { server-id: server-id })
    server (and 
      (get is-active server)
      (< (get current-load server) (get capacity server))
      (>= (get health-score server) SERVER_HEALTH_THRESHOLD)
    )
    false
  )
)

;; Get next available server using round-robin
(define-read-only (get-next-available-server)
  (let
    (
      (current-round (var-get current-round-robin))
      (start-server (if (> current-round u0) current-round u1))
    )
    (if (<= start-server (var-get total-servers))
      (if (can-server-handle-request start-server)
        start-server
        (if (> (var-get total-servers) u1)
          (+ start-server u1)
          u1)
      )
      u1
    )
  )
)

;; Get load balancer status
(define-read-only (get-load-balancer-status)
  (var-get load-balancer-active)
)

;; private functions

;; Get count of active servers
(define-private (get-active-server-count)
  ;; Simplified for now - in a full implementation, this would iterate through all servers
  (var-get total-servers)
)

;; Get total load across all servers
(define-private (get-total-load)
  ;; Simplified for now - in a full implementation, this would sum up all server loads
  (* (var-get total-servers) u10) ;; Placeholder calculation
)
