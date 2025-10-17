;; title: resilience-asset-registry
;; Maps community resources, emergency supplies, skilled volunteers, and safe spaces
;; with accessibility during disasters

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ASSET-NOT-FOUND (err u101))
(define-constant ERR-INVALID-INPUT (err u102))
(define-constant ERR-ASSET-EXISTS (err u103))

;; data vars
(define-data-var next-asset-id uint u1)

;; data maps
(define-map community-assets
  uint
  {
    owner: principal,
    asset-type: (string-ascii 50),
    name: (string-ascii 100),
    description: (string-ascii 500),
    quantity: uint,
    location: (string-ascii 200),
    availability-status: bool,
    contact-info: (string-ascii 100),
    skills-offered: (optional (string-ascii 200)),
    accessibility-features: (optional (string-ascii 300)),
    emergency-priority: uint,
    last-updated: uint
  }
)

(define-map user-assets principal (list 50 uint))

(define-map asset-categories
  (string-ascii 50)
  {
    description: (string-ascii 200),
    priority-level: uint,
    required-skills: (optional (string-ascii 100))
  }
)

(define-map volunteer-skills
  principal
  {
    medical-skills: bool,
    construction-skills: bool,
    logistics-skills: bool,
    communication-skills: bool,
    technical-skills: bool,
    verification-status: bool,
    skill-level: uint,
    availability-hours: (string-ascii 100)
  }
)

;; private functions
(define-private (is-asset-owner (asset-id uint) (user principal))
  (match (map-get? community-assets asset-id)
    asset (is-eq (get owner asset) user)
    false
  )
)

(define-private (validate-asset-type (asset-type (string-ascii 50)))
  (or 
    (is-eq asset-type "emergency-supplies")
    (is-eq asset-type "safe-space")
    (is-eq asset-type "equipment")
    (is-eq asset-type "volunteer-service")
    (is-eq asset-type "transportation")
    (is-eq asset-type "communication")
  )
)

(define-private (add-asset-to-user-list (user principal) (asset-id uint))
  (let (
    (current-assets (default-to (list) (map-get? user-assets user)))
  )
    (map-set user-assets user (unwrap! (as-max-len? (append current-assets asset-id) u50) ERR-INVALID-INPUT))
    (ok true)
  )
)

;; public functions
(define-public (register-asset 
    (asset-type (string-ascii 50))
    (name (string-ascii 100))
    (description (string-ascii 500))
    (quantity uint)
    (location (string-ascii 200))
    (contact-info (string-ascii 100))
    (skills-offered (optional (string-ascii 200)))
    (accessibility-features (optional (string-ascii 300)))
    (emergency-priority uint)
  )
  (let (
    (asset-id (var-get next-asset-id))
  )
    (asserts! (validate-asset-type asset-type) ERR-INVALID-INPUT)
    (asserts! (> quantity u0) ERR-INVALID-INPUT)
    (asserts! (<= emergency-priority u10) ERR-INVALID-INPUT)
    
    (map-set community-assets asset-id
      {
        owner: tx-sender,
        asset-type: asset-type,
        name: name,
        description: description,
        quantity: quantity,
        location: location,
        availability-status: true,
        contact-info: contact-info,
        skills-offered: skills-offered,
        accessibility-features: accessibility-features,
        emergency-priority: emergency-priority,
        last-updated: stacks-block-height
      }
    )
    
    (try! (add-asset-to-user-list tx-sender asset-id))
    (var-set next-asset-id (+ asset-id u1))
    (ok asset-id)
  )
)

(define-public (update-asset-availability (asset-id uint) (available bool))
  (let (
    (asset (unwrap! (map-get? community-assets asset-id) ERR-ASSET-NOT-FOUND))
  )
    (asserts! (is-asset-owner asset-id tx-sender) ERR-NOT-AUTHORIZED)
    
    (map-set community-assets asset-id
      (merge asset { availability-status: available, last-updated: stacks-block-height })
    )
    (ok true)
  )
)

(define-public (update-asset-quantity (asset-id uint) (new-quantity uint))
  (let (
    (asset (unwrap! (map-get? community-assets asset-id) ERR-ASSET-NOT-FOUND))
  )
    (asserts! (is-asset-owner asset-id tx-sender) ERR-NOT-AUTHORIZED)
    
    (map-set community-assets asset-id
      (merge asset { quantity: new-quantity, last-updated: stacks-block-height })
    )
    (ok true)
  )
)

(define-public (register-volunteer-skills
    (medical bool)
    (construction bool)
    (logistics bool)
    (communication bool)
    (technical bool)
    (skill-level uint)
    (availability-hours (string-ascii 100))
  )
  (asserts! (<= skill-level u10) ERR-INVALID-INPUT)
  
  (map-set volunteer-skills tx-sender
    {
      medical-skills: medical,
      construction-skills: construction,
      logistics-skills: logistics,
      communication-skills: communication,
      technical-skills: technical,
      verification-status: false,
      skill-level: skill-level,
      availability-hours: availability-hours
    }
  )
  (ok true)
)

;; read only functions
(define-read-only (get-asset (asset-id uint))
  (map-get? community-assets asset-id)
)

(define-read-only (get-user-assets (user principal))
  (map-get? user-assets user)
)

(define-read-only (get-volunteer-skills (volunteer principal))
  (map-get? volunteer-skills volunteer)
)

(define-read-only (get-available-assets-count)
  (- (var-get next-asset-id) u1)
)

(define-read-only (get-asset-by-type-and-location (asset-type (string-ascii 50)) (location-filter (string-ascii 200)))
  (map-get? community-assets u1)
)