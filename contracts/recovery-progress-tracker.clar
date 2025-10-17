;; title: recovery-progress-tracker
;; Monitors post-disaster rebuilding efforts, tracks business reopening status,
;; documents infrastructure repair progress, and records community healing initiatives

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-MILESTONE-NOT-FOUND (err u301))
(define-constant ERR-INVALID-INPUT (err u302))
(define-constant ERR-BUSINESS-NOT-FOUND (err u303))
(define-constant ERR-INFRASTRUCTURE-NOT-FOUND (err u304))
(define-constant ERR-ALREADY-VERIFIED (err u305))

;; data vars
(define-data-var next-milestone-id uint u1)
(define-data-var next-business-id uint u1)
(define-data-var next-infrastructure-id uint u1)
(define-data-var next-initiative-id uint u1)

;; data maps
(define-map recovery-milestones
  uint
  {
    reporter: principal,
    milestone-type: (string-ascii 50),
    title: (string-ascii 100),
    description: (string-ascii 500),
    location: (string-ascii 200),
    completion-percentage: uint,
    priority-level: uint,
    estimated-completion: uint,
    actual-completion: (optional uint),
    verification-status: bool,
    verifier: (optional principal),
    evidence-hash: (optional (string-ascii 64)),
    funding-needed: uint,
    funding-secured: uint,
    created-at: uint,
    last-updated: uint
  }
)

(define-map business-recovery-status
  uint
  {
    owner: principal,
    business-name: (string-ascii 100),
    business-type: (string-ascii 50),
    location: (string-ascii 200),
    operational-status: (string-ascii 20),
    damage-assessment: uint,
    recovery-stage: (string-ascii 50),
    reopening-date: (optional uint),
    employee-count-before: uint,
    employee-count-current: uint,
    support-needed: (string-ascii 300),
    support-received: (string-ascii 300),
    last-updated: uint
  }
)

(define-map infrastructure-repairs
  uint
  {
    reporter: principal,
    infrastructure-type: (string-ascii 50),
    location: (string-ascii 200),
    damage-description: (string-ascii 500),
    repair-status: (string-ascii 30),
    priority-level: uint,
    estimated-cost: uint,
    actual-cost: (optional uint),
    responsible-entity: (string-ascii 100),
    start-date: (optional uint),
    completion-date: (optional uint),
    verification-required: bool,
    public-safety-impact: bool,
    created-at: uint
  }
)

(define-map community-healing-initiatives
  uint
  {
    organizer: principal,
    initiative-name: (string-ascii 100),
    initiative-type: (string-ascii 50),
    description: (string-ascii 500),
    location: (string-ascii 200),
    target-demographic: (string-ascii 100),
    participants-expected: uint,
    participants-actual: uint,
    schedule: (string-ascii 200),
    resources-needed: (string-ascii 300),
    success-metrics: (string-ascii 300),
    is-active: bool,
    created-at: uint
  }
)

(define-map disaster-impact-assessments
  (string-ascii 200)
  {
    assessor: principal,
    total-damage-estimate: uint,
    buildings-affected: uint,
    businesses-impacted: uint,
    infrastructure-damaged: uint,
    population-displaced: uint,
    assessment-date: uint,
    recovery-timeline-estimate: uint,
    priority-areas: (list 10 (string-ascii 100))
  }
)

;; private functions
(define-private (is-milestone-reporter (milestone-id uint) (user principal))
  (match (map-get? recovery-milestones milestone-id)
    milestone (is-eq (get reporter milestone) user)
    false
  )
)

(define-private (validate-milestone-type (milestone-type (string-ascii 50)))
  (or 
    (is-eq milestone-type "building-repair")
    (is-eq milestone-type "infrastructure-fix")
    (is-eq milestone-type "business-reopening")
    (is-eq milestone-type "community-service")
    (is-eq milestone-type "cleanup-effort")
    (is-eq milestone-type "utility-restoration")
  )
)

(define-private (validate-business-status (status (string-ascii 20)))
  (or 
    (is-eq status "closed")
    (is-eq status "limited")
    (is-eq status "full")
    (is-eq status "relocated")
    (is-eq status "permanent-closure")
  )
)

(define-private (validate-repair-status (status (string-ascii 30)))
  (or 
    (is-eq status "not-started")
    (is-eq status "planned")
    (is-eq status "in-progress")
    (is-eq status "completed")
    (is-eq status "on-hold")
  )
)

(define-private (calculate-overall-recovery-percentage (location (string-ascii 200)))
  u50
)

;; public functions
(define-public (create-recovery-milestone
    (milestone-type (string-ascii 50))
    (title (string-ascii 100))
    (description (string-ascii 500))
    (location (string-ascii 200))
    (completion-percentage uint)
    (priority-level uint)
    (estimated-completion uint)
    (funding-needed uint)
  )
  (let (
    (milestone-id (var-get next-milestone-id))
  )
    (asserts! (validate-milestone-type milestone-type) ERR-INVALID-INPUT)
    (asserts! (<= completion-percentage u100) ERR-INVALID-INPUT)
    (asserts! (<= priority-level u10) ERR-INVALID-INPUT)
    (asserts! (> estimated-completion u0) ERR-INVALID-INPUT)
    
    (map-set recovery-milestones milestone-id
      {
        reporter: tx-sender,
        milestone-type: milestone-type,
        title: title,
        description: description,
        location: location,
        completion-percentage: completion-percentage,
        priority-level: priority-level,
        estimated-completion: estimated-completion,
        actual-completion: none,
        verification-status: false,
        verifier: none,
        evidence-hash: none,
        funding-needed: funding-needed,
        funding-secured: u0,
        created-at: stacks-block-height,
        last-updated: stacks-block-height
      }
    )
    
    (var-set next-milestone-id (+ milestone-id u1))
    (ok milestone-id)
  )
)

(define-public (update-milestone-progress
    (milestone-id uint)
    (completion-percentage uint)
    (evidence-hash (optional (string-ascii 64)))
  )
  (let (
    (milestone (unwrap! (map-get? recovery-milestones milestone-id) ERR-MILESTONE-NOT-FOUND))
  )
    (asserts! (is-milestone-reporter milestone-id tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (<= completion-percentage u100) ERR-INVALID-INPUT)
    
    (map-set recovery-milestones milestone-id
      (merge milestone {
        completion-percentage: completion-percentage,
        evidence-hash: evidence-hash,
        actual-completion: (if (>= completion-percentage u100) (some stacks-block-height) none),
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (register-business-status
    (business-name (string-ascii 100))
    (business-type (string-ascii 50))
    (location (string-ascii 200))
    (operational-status (string-ascii 20))
    (damage-assessment uint)
    (employee-count-before uint)
    (employee-count-current uint)
    (support-needed (string-ascii 300))
  )
  (let (
    (business-id (var-get next-business-id))
  )
    (asserts! (validate-business-status operational-status) ERR-INVALID-INPUT)
    (asserts! (<= damage-assessment u10) ERR-INVALID-INPUT)
    
    (map-set business-recovery-status business-id
      {
        owner: tx-sender,
        business-name: business-name,
        business-type: business-type,
        location: location,
        operational-status: operational-status,
        damage-assessment: damage-assessment,
        recovery-stage: "assessment",
        reopening-date: none,
        employee-count-before: employee-count-before,
        employee-count-current: employee-count-current,
        support-needed: support-needed,
        support-received: "",
        last-updated: stacks-block-height
      }
    )
    
    (var-set next-business-id (+ business-id u1))
    (ok business-id)
  )
)

(define-public (update-business-status
    (business-id uint)
    (operational-status (string-ascii 20))
    (recovery-stage (string-ascii 50))
    (employee-count-current uint)
    (reopening-date (optional uint))
  )
  (let (
    (business (unwrap! (map-get? business-recovery-status business-id) ERR-BUSINESS-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get owner business)) ERR-NOT-AUTHORIZED)
    (asserts! (validate-business-status operational-status) ERR-INVALID-INPUT)
    
    (map-set business-recovery-status business-id
      (merge business {
        operational-status: operational-status,
        recovery-stage: recovery-stage,
        employee-count-current: employee-count-current,
        reopening-date: reopening-date,
        last-updated: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (report-infrastructure-damage
    (infrastructure-type (string-ascii 50))
    (location (string-ascii 200))
    (damage-description (string-ascii 500))
    (priority-level uint)
    (estimated-cost uint)
    (responsible-entity (string-ascii 100))
    (public-safety-impact bool)
  )
  (let (
    (infrastructure-id (var-get next-infrastructure-id))
  )
    (asserts! (<= priority-level u10) ERR-INVALID-INPUT)
    
    (map-set infrastructure-repairs infrastructure-id
      {
        reporter: tx-sender,
        infrastructure-type: infrastructure-type,
        location: location,
        damage-description: damage-description,
        repair-status: "not-started",
        priority-level: priority-level,
        estimated-cost: estimated-cost,
        actual-cost: none,
        responsible-entity: responsible-entity,
        start-date: none,
        completion-date: none,
        verification-required: public-safety-impact,
        public-safety-impact: public-safety-impact,
        created-at: stacks-block-height
      }
    )
    
    (var-set next-infrastructure-id (+ infrastructure-id u1))
    (ok infrastructure-id)
  )
)

(define-public (update-repair-status
    (infrastructure-id uint)
    (repair-status (string-ascii 30))
    (actual-cost (optional uint))
    (start-date (optional uint))
    (completion-date (optional uint))
  )
  (let (
    (infrastructure (unwrap! (map-get? infrastructure-repairs infrastructure-id) ERR-INFRASTRUCTURE-NOT-FOUND))
  )
    (asserts! (validate-repair-status repair-status) ERR-INVALID-INPUT)
    
    (map-set infrastructure-repairs infrastructure-id
      (merge infrastructure {
        repair-status: repair-status,
        actual-cost: actual-cost,
        start-date: start-date,
        completion-date: completion-date
      })
    )
    (ok true)
  )
)

(define-public (create-healing-initiative
    (initiative-name (string-ascii 100))
    (initiative-type (string-ascii 50))
    (description (string-ascii 500))
    (location (string-ascii 200))
    (target-demographic (string-ascii 100))
    (participants-expected uint)
    (schedule (string-ascii 200))
    (resources-needed (string-ascii 300))
  )
  (let (
    (initiative-id (var-get next-initiative-id))
  )
    (map-set community-healing-initiatives initiative-id
      {
        organizer: tx-sender,
        initiative-name: initiative-name,
        initiative-type: initiative-type,
        description: description,
        location: location,
        target-demographic: target-demographic,
        participants-expected: participants-expected,
        participants-actual: u0,
        schedule: schedule,
        resources-needed: resources-needed,
        success-metrics: "",
        is-active: true,
        created-at: stacks-block-height
      }
    )
    
    (var-set next-initiative-id (+ initiative-id u1))
    (ok initiative-id)
  )
)

;; read only functions
(define-read-only (get-milestone (milestone-id uint))
  (map-get? recovery-milestones milestone-id)
)

(define-read-only (get-business-status (business-id uint))
  (map-get? business-recovery-status business-id)
)

(define-read-only (get-infrastructure-repair (infrastructure-id uint))
  (map-get? infrastructure-repairs infrastructure-id)
)

(define-read-only (get-healing-initiative (initiative-id uint))
  (map-get? community-healing-initiatives initiative-id)
)

(define-read-only (get-location-impact-assessment (location (string-ascii 200)))
  (map-get? disaster-impact-assessments location)
)

(define-read-only (get-total-milestones)
  (- (var-get next-milestone-id) u1)
)

(define-read-only (get-recovery-statistics)
  {
    total-milestones: (- (var-get next-milestone-id) u1),
    total-businesses: (- (var-get next-business-id) u1),
    total-infrastructure-reports: (- (var-get next-infrastructure-id) u1),
    total-healing-initiatives: (- (var-get next-initiative-id) u1)
  }
)
