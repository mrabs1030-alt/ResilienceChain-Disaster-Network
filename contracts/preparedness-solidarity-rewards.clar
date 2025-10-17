;; title: preparedness-solidarity-rewards
;; Provides token incentives for disaster preparedness training, mutual aid volunteering,
;; and community resilience building activities

;; token definitions
(define-fungible-token resilience-token)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u400))
(define-constant ERR-ACTIVITY-NOT-FOUND (err u401))
(define-constant ERR-INVALID-INPUT (err u402))
(define-constant ERR-INSUFFICIENT-BALANCE (err u403))
(define-constant ERR-ALREADY-CLAIMED (err u404))
(define-constant ERR-INVALID-VERIFIER (err u405))
(define-constant ERR-TOKEN-TRANSFER-FAILED (err u406))

;; Token rewards amounts
(define-constant REWARD-TRAINING-BASIC u100)
(define-constant REWARD-TRAINING-ADVANCED u250)
(define-constant REWARD-VOLUNTEER-SESSION u50)
(define-constant REWARD-RESOURCE-REGISTRATION u25)
(define-constant REWARD-COMMUNITY-BUILDING u150)
(define-constant REWARD-EMERGENCY-RESPONSE u500)
(define-constant REWARD-LEADERSHIP-ROLE u300)

;; data vars
(define-data-var next-activity-id uint u1)
(define-data-var total-tokens-distributed uint u0)
(define-data-var contract-admin principal tx-sender)
(define-data-var reward-pool-balance uint u1000000)

;; data maps
(define-map reward-activities
  uint
  {
    participant: principal,
    activity-type: (string-ascii 50),
    activity-name: (string-ascii 100),
    description: (string-ascii 300),
    completion-date: uint,
    verification-status: bool,
    verifier: (optional principal),
    reward-amount: uint,
    is-claimed: bool,
    evidence-hash: (optional (string-ascii 64)),
    community-benefit-score: uint,
    created-at: uint
  }
)

(define-map user-balances
  principal
  {
    total-earned: uint,
    total-claimed: uint,
    current-balance: uint,
    activities-completed: uint,
    reputation-level: uint,
    last-activity: uint,
    consecutive-months: uint
  }
)

(define-map training-certifications
  { participant: principal, certification-type: (string-ascii 50) }
  {
    completion-date: uint,
    certification-level: (string-ascii 20),
    instructor: (optional principal),
    expiry-date: (optional uint),
    renewal-required: bool,
    verification-hash: (optional (string-ascii 64))
  }
)

(define-map volunteer-sessions
  { participant: principal, session-id: uint }
  {
    session-type: (string-ascii 50),
    duration-hours: uint,
    location: (string-ascii 200),
    supervisor: (optional principal),
    session-date: uint,
    impact-rating: uint,
    feedback: (string-ascii 300)
  }
)

(define-map community-projects
  uint
  {
    project-leader: principal,
    project-name: (string-ascii 100),
    project-type: (string-ascii 50),
    participants: (list 20 principal),
    start-date: uint,
    target-completion: uint,
    actual-completion: (optional uint),
    community-impact: uint,
    funding-goal: uint,
    is-active: bool
  }
)

(define-map authorized-verifiers
  principal
  {
    verifier-type: (string-ascii 50),
    authorization-date: uint,
    authorized-by: principal,
    verification-scope: (list 10 (string-ascii 50)),
    is-active: bool
  }
)

;; private functions
(define-private (is-authorized-verifier (verifier principal) (activity-type (string-ascii 50)))
  (match (map-get? authorized-verifiers verifier)
    verifier-info 
      (and 
        (get is-active verifier-info)
        (is-some (index-of (get verification-scope verifier-info) activity-type))
      )
    false
  )
)

(define-private (calculate-reward-amount (activity-type (string-ascii 50)) (community-benefit uint))
  (let (
    (base-reward (if (is-eq activity-type "training-basic")
                    REWARD-TRAINING-BASIC
                    (if (is-eq activity-type "training-advanced")
                      REWARD-TRAINING-ADVANCED
                      (if (is-eq activity-type "volunteer-session")
                        REWARD-VOLUNTEER-SESSION
                        (if (is-eq activity-type "resource-registration")
                          REWARD-RESOURCE-REGISTRATION
                          (if (is-eq activity-type "community-building")
                            REWARD-COMMUNITY-BUILDING
                            (if (is-eq activity-type "emergency-response")
                              REWARD-EMERGENCY-RESPONSE
                              REWARD-LEADERSHIP-ROLE)))))))
    (multiplier (+ u100 (* community-benefit u10)))
  )
    (/ (* base-reward multiplier) u100)
  )
)

(define-private (validate-activity-type (activity-type (string-ascii 50)))
  (or 
    (is-eq activity-type "training-basic")
    (is-eq activity-type "training-advanced")
    (is-eq activity-type "volunteer-session")
    (is-eq activity-type "resource-registration")
    (is-eq activity-type "community-building")
    (is-eq activity-type "emergency-response")
    (is-eq activity-type "leadership-role")
  )
)

(define-private (update-user-balance (user principal) (reward-amount uint))
  (let (
    (current-balance (default-to 
                     { total-earned: u0, total-claimed: u0, current-balance: u0, 
                       activities-completed: u0, reputation-level: u1, 
                       last-activity: u0, consecutive-months: u1 }
                     (map-get? user-balances user)))
  )
    (map-set user-balances user
      (merge current-balance {
        total-earned: (+ (get total-earned current-balance) reward-amount),
        current-balance: (+ (get current-balance current-balance) reward-amount),
        activities-completed: (+ (get activities-completed current-balance) u1),
        last-activity: stacks-block-height,
        reputation-level: (if (< (get reputation-level current-balance) u10) (+ (get reputation-level current-balance) u1) u10)
      })
    )
  )
)

;; public functions
(define-public (register-activity
    (activity-type (string-ascii 50))
    (activity-name (string-ascii 100))
    (description (string-ascii 300))
    (completion-date uint)
    (evidence-hash (optional (string-ascii 64)))
    (community-benefit-score uint)
  )
  (let (
    (activity-id (var-get next-activity-id))
    (reward-amount (calculate-reward-amount activity-type community-benefit-score))
  )
    (asserts! (validate-activity-type activity-type) ERR-INVALID-INPUT)
    (asserts! (<= community-benefit-score u10) ERR-INVALID-INPUT)
    (asserts! (<= completion-date stacks-block-height) ERR-INVALID-INPUT)
    
    (map-set reward-activities activity-id
      {
        participant: tx-sender,
        activity-type: activity-type,
        activity-name: activity-name,
        description: description,
        completion-date: completion-date,
        verification-status: false,
        verifier: none,
        reward-amount: reward-amount,
        is-claimed: false,
        evidence-hash: evidence-hash,
        community-benefit-score: community-benefit-score,
        created-at: stacks-block-height
      }
    )
    
    (var-set next-activity-id (+ activity-id u1))
    (ok activity-id)
  )
)

(define-public (verify-activity (activity-id uint) (approved bool))
  (let (
    (activity (unwrap! (map-get? reward-activities activity-id) ERR-ACTIVITY-NOT-FOUND))
  )
    (asserts! (is-authorized-verifier tx-sender (get activity-type activity)) ERR-INVALID-VERIFIER)
    (asserts! (not (get verification-status activity)) ERR-INVALID-INPUT)
    
    (map-set reward-activities activity-id
      (merge activity {
        verification-status: approved,
        verifier: (some tx-sender)
      })
    )
    
    (if approved
      (try! (update-user-balance (get participant activity) (get reward-amount activity)))
      true
    )
    (ok approved)
  )
)

(define-public (claim-reward (activity-id uint))
  (let (
    (activity (unwrap! (map-get? reward-activities activity-id) ERR-ACTIVITY-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get participant activity)) ERR-NOT-AUTHORIZED)
    (asserts! (get verification-status activity) ERR-INVALID-INPUT)
    (asserts! (not (get is-claimed activity)) ERR-ALREADY-CLAIMED)
    (asserts! (>= (var-get reward-pool-balance) (get reward-amount activity)) ERR-INSUFFICIENT-BALANCE)
    
    (try! (ft-mint? resilience-token (get reward-amount activity) tx-sender))
    
    (map-set reward-activities activity-id
      (merge activity { is-claimed: true })
    )
    
    (let (
      (current-balance (unwrap! (map-get? user-balances tx-sender) ERR-INVALID-INPUT))
    )
      (map-set user-balances tx-sender
        (merge current-balance {
          total-claimed: (+ (get total-claimed current-balance) (get reward-amount activity)),
          current-balance: (- (get current-balance current-balance) (get reward-amount activity))
        })
      )
    )
    
    (var-set total-tokens-distributed (+ (var-get total-tokens-distributed) (get reward-amount activity)))
    (var-set reward-pool-balance (- (var-get reward-pool-balance) (get reward-amount activity)))
    (ok (get reward-amount activity))
  )
)

(define-public (record-training-certification
    (participant principal)
    (certification-type (string-ascii 50))
    (certification-level (string-ascii 20))
    (expiry-date (optional uint))
    (verification-hash (optional (string-ascii 64)))
  )
  (asserts! (is-authorized-verifier tx-sender "training-certification") ERR-INVALID-VERIFIER)
  
  (map-set training-certifications { participant: participant, certification-type: certification-type }
    {
      completion-date: stacks-block-height,
      certification-level: certification-level,
      instructor: (some tx-sender),
      expiry-date: expiry-date,
      renewal-required: (is-some expiry-date),
      verification-hash: verification-hash
    }
  )
  (ok true)
)

(define-public (record-volunteer-session
    (participant principal)
    (session-id uint)
    (session-type (string-ascii 50))
    (duration-hours uint)
    (location (string-ascii 200))
    (impact-rating uint)
  )
  (asserts! (is-authorized-verifier tx-sender "volunteer-supervision") ERR-INVALID-VERIFIER)
  (asserts! (<= impact-rating u10) ERR-INVALID-INPUT)
  
  (map-set volunteer-sessions { participant: participant, session-id: session-id }
    {
      session-type: session-type,
      duration-hours: duration-hours,
      location: location,
      supervisor: (some tx-sender),
      session-date: stacks-block-height,
      impact-rating: impact-rating,
      feedback: ""
    }
  )
  (ok true)
)

(define-public (authorize-verifier
    (verifier principal)
    (verifier-type (string-ascii 50))
    (verification-scope (list 10 (string-ascii 50)))
  )
  (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
  
  (map-set authorized-verifiers verifier
    {
      verifier-type: verifier-type,
      authorization-date: stacks-block-height,
      authorized-by: tx-sender,
      verification-scope: verification-scope,
      is-active: true
    }
  )
  (ok true)
)

(define-public (transfer-tokens (recipient principal) (amount uint))
  (ft-transfer? resilience-token amount tx-sender recipient)
)

;; read only functions
(define-read-only (get-activity (activity-id uint))
  (map-get? reward-activities activity-id)
)

(define-read-only (get-user-balance (user principal))
  (map-get? user-balances user)
)

(define-read-only (get-training-certification (participant principal) (certification-type (string-ascii 50)))
  (map-get? training-certifications { participant: participant, certification-type: certification-type })
)

(define-read-only (get-volunteer-session (participant principal) (session-id uint))
  (map-get? volunteer-sessions { participant: participant, session-id: session-id })
)

(define-read-only (get-verifier-info (verifier principal))
  (map-get? authorized-verifiers verifier)
)

(define-read-only (get-token-balance (user principal))
  (ft-get-balance resilience-token user)
)

(define-read-only (get-total-supply)
  (ft-get-supply resilience-token)
)

(define-read-only (get-contract-stats)
  {
    total-activities: (- (var-get next-activity-id) u1),
    total-distributed: (var-get total-tokens-distributed),
    reward-pool-remaining: (var-get reward-pool-balance)
  }
)

(define-read-only (get-activity-reward-estimate (activity-type (string-ascii 50)) (community-benefit uint))
  (calculate-reward-amount activity-type community-benefit)
)
