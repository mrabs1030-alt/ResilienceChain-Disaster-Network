;; title: mutual-aid-coordinator
;; Facilitates neighbor-to-neighbor support networks and coordinates resource sharing
;; between community members during emergencies

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-REQUEST-NOT-FOUND (err u201))
(define-constant ERR-INVALID-INPUT (err u202))
(define-constant ERR-REQUEST-ALREADY-FULFILLED (err u203))
(define-constant ERR-CANNOT-FULFILL-OWN-REQUEST (err u204))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u205))

;; data vars
(define-data-var next-request-id uint u1)
(define-data-var next-network-id uint u1)

;; data maps
(define-map mutual-aid-requests
  uint
  {
    requester: principal,
    request-type: (string-ascii 50),
    title: (string-ascii 100),
    description: (string-ascii 500),
    urgency-level: uint,
    location: (string-ascii 200),
    contact-method: (string-ascii 100),
    resource-needed: (string-ascii 200),
    quantity-needed: uint,
    is-fulfilled: bool,
    fulfiller: (optional principal),
    created-at: uint,
    fulfilled-at: (optional uint),
    expiry-height: uint,
    verification-required: bool
  }
)

(define-map request-responses
  { request-id: uint, responder: principal }
  {
    response-message: (string-ascii 300),
    offered-quantity: uint,
    availability-timeframe: (string-ascii 100),
    contact-info: (string-ascii 100),
    response-time: uint,
    is-accepted: bool
  }
)

(define-map care-networks
  uint
  {
    coordinator: principal,
    network-name: (string-ascii 100),
    description: (string-ascii 300),
    members: (list 50 principal),
    location-focus: (string-ascii 200),
    specializations: (list 10 (string-ascii 50)),
    created-at: uint,
    is-active: bool
  }
)

(define-map user-reputation
  principal
  {
    total-requests-made: uint,
    total-requests-fulfilled: uint,
    successful-fulfillments: uint,
    reputation-score: uint,
    last-activity: uint,
    trust-rating: uint,
    community-feedback: (list 10 uint)
  }
)

(define-map network-memberships
  principal
  {
    networks: (list 20 uint),
    primary-network: (optional uint),
    roles: (list 20 (string-ascii 50)),
    join-dates: (list 20 uint)
  }
)

;; private functions
(define-private (is-request-owner (request-id uint) (user principal))
  (match (map-get? mutual-aid-requests request-id)
    request (is-eq (get requester request) user)
    false
  )
)

(define-private (validate-request-type (request-type (string-ascii 50)))
  (or 
    (is-eq request-type "food-assistance")
    (is-eq request-type "shelter-support")
    (is-eq request-type "transportation")
    (is-eq request-type "childcare")
    (is-eq request-type "medical-help")
    (is-eq request-type "technical-support")
    (is-eq request-type "emotional-support")
    (is-eq request-type "supply-sharing")
  )
)

(define-private (calculate-reputation-score (user principal))
  (match (map-get? user-reputation user)
    reputation 
      (let (
        (success-rate (if (> (get total-requests-fulfilled reputation) u0)
                        (/ (* (get successful-fulfillments reputation) u100) 
                           (get total-requests-fulfilled reputation))
                        u0))
      )
        (+ success-rate (get trust-rating reputation))
      )
    u0
  )
)

(define-private (update-user-reputation (user principal) (fulfilled bool))
  (let (
    (current-rep (default-to 
                  { total-requests-made: u0, total-requests-fulfilled: u0, 
                    successful-fulfillments: u0, reputation-score: u50, 
                    last-activity: u0, trust-rating: u50,
                    community-feedback: (list) }
                  (map-get? user-reputation user)))
  )
    (map-set user-reputation user
      (merge current-rep {
        total-requests-fulfilled: (+ (get total-requests-fulfilled current-rep) u1),
        successful-fulfillments: (if fulfilled 
                                  (+ (get successful-fulfillments current-rep) u1)
                                  (get successful-fulfillments current-rep)),
        last-activity: stacks-block-height,
        reputation-score: (calculate-reputation-score user)
      })
    )
  )
)

;; public functions
(define-public (create-aid-request
    (request-type (string-ascii 50))
    (title (string-ascii 100))
    (description (string-ascii 500))
    (urgency-level uint)
    (location (string-ascii 200))
    (contact-method (string-ascii 100))
    (resource-needed (string-ascii 200))
    (quantity-needed uint)
    (expiry-blocks uint)
    (verification-required bool)
  )
  (let (
    (request-id (var-get next-request-id))
  )
    (asserts! (validate-request-type request-type) ERR-INVALID-INPUT)
    (asserts! (<= urgency-level u10) ERR-INVALID-INPUT)
    (asserts! (> quantity-needed u0) ERR-INVALID-INPUT)
    (asserts! (> expiry-blocks u0) ERR-INVALID-INPUT)
    
    (map-set mutual-aid-requests request-id
      {
        requester: tx-sender,
        request-type: request-type,
        title: title,
        description: description,
        urgency-level: urgency-level,
        location: location,
        contact-method: contact-method,
        resource-needed: resource-needed,
        quantity-needed: quantity-needed,
        is-fulfilled: false,
        fulfiller: none,
        created-at: stacks-block-height,
        fulfilled-at: none,
        expiry-height: (+ stacks-block-height expiry-blocks),
        verification-required: verification-required
      }
    )
    
    (let (
      (current-rep (default-to 
                    { total-requests-made: u0, total-requests-fulfilled: u0, 
                      successful-fulfillments: u0, reputation-score: u50, 
                      last-activity: stacks-block-height, trust-rating: u50, 
                      community-feedback: (list) }
                    (map-get? user-reputation tx-sender)))
    )
      (map-set user-reputation tx-sender
        (merge current-rep {
          total-requests-made: (+ (get total-requests-made current-rep) u1),
          last-activity: stacks-block-height
        })
      )
    )
    
    (var-set next-request-id (+ request-id u1))
    (ok request-id)
  )
)

(define-public (respond-to-request
    (request-id uint)
    (response-message (string-ascii 300))
    (offered-quantity uint)
    (availability-timeframe (string-ascii 100))
    (contact-info (string-ascii 100))
  )
  (let (
    (request (unwrap! (map-get? mutual-aid-requests request-id) ERR-REQUEST-NOT-FOUND))
  )
    (asserts! (not (is-eq tx-sender (get requester request))) ERR-CANNOT-FULFILL-OWN-REQUEST)
    (asserts! (not (get is-fulfilled request)) ERR-REQUEST-ALREADY-FULFILLED)
    (asserts! (< stacks-block-height (get expiry-height request)) ERR-INVALID-INPUT)
    (asserts! (> offered-quantity u0) ERR-INVALID-INPUT)
    
    (map-set request-responses { request-id: request-id, responder: tx-sender }
      {
        response-message: response-message,
        offered-quantity: offered-quantity,
        availability-timeframe: availability-timeframe,
        contact-info: contact-info,
        response-time: stacks-block-height,
        is-accepted: false
      }
    )
    (ok true)
  )
)

(define-public (accept-response
    (request-id uint)
    (responder principal)
  )
  (let (
    (request (unwrap! (map-get? mutual-aid-requests request-id) ERR-REQUEST-NOT-FOUND))
    (response (unwrap! (map-get? request-responses { request-id: request-id, responder: responder }) ERR-REQUEST-NOT-FOUND))
  )
    (asserts! (is-request-owner request-id tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-fulfilled request)) ERR-REQUEST-ALREADY-FULFILLED)
    
    (map-set mutual-aid-requests request-id
      (merge request {
        is-fulfilled: true,
        fulfiller: (some responder),
        fulfilled-at: (some stacks-block-height)
      })
    )
    
    (map-set request-responses { request-id: request-id, responder: responder }
      (merge response { is-accepted: true })
    )
    
    (try! (update-user-reputation responder true))
    (ok true)
  )
)

(define-public (create-care-network
    (network-name (string-ascii 100))
    (description (string-ascii 300))
    (location-focus (string-ascii 200))
    (specializations (list 10 (string-ascii 50)))
  )
  (let (
    (network-id (var-get next-network-id))
  )
    (map-set care-networks network-id
      {
        coordinator: tx-sender,
        network-name: network-name,
        description: description,
        members: (list tx-sender),
        location-focus: location-focus,
        specializations: specializations,
        created-at: stacks-block-height,
        is-active: true
      }
    )
    
    (var-set next-network-id (+ network-id u1))
    (ok network-id)
  )
)

(define-public (join-network (network-id uint))
  (let (
    (network (unwrap! (map-get? care-networks network-id) ERR-REQUEST-NOT-FOUND))
    (current-members (get members network))
  )
    (asserts! (get is-active network) ERR-INVALID-INPUT)
    (asserts! (< (len current-members) u50) ERR-INVALID-INPUT)
    
    (map-set care-networks network-id
      (merge network {
        members: (unwrap! (as-max-len? (append current-members tx-sender) u50) ERR-INVALID-INPUT)
      })
    )
    (ok true)
  )
)

;; read only functions
(define-read-only (get-request (request-id uint))
  (map-get? mutual-aid-requests request-id)
)

(define-read-only (get-request-response (request-id uint) (responder principal))
  (map-get? request-responses { request-id: request-id, responder: responder })
)

(define-read-only (get-user-reputation (user principal))
  (map-get? user-reputation user)
)

(define-read-only (get-care-network (network-id uint))
  (map-get? care-networks network-id)
)

(define-read-only (get-total-requests)
  (- (var-get next-request-id) u1)
)

(define-read-only (get-active-requests-count)
  (var-get next-request-id)
)
