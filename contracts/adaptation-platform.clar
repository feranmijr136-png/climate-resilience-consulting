;; Climate Resilience Adaptation Platform

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))

;; Data Variables
(define-data-var assessment-counter uint u0)
(define-data-var project-counter uint u0)

;; Data Maps
(define-map vulnerability-assessments
  { assessment-id: uint }
  {
    client: principal,
    location: (string-ascii 100),
    climate-risks: (string-ascii 200),
    vulnerability-score: uint,
    assessment-date: uint,
    consultant: principal,
    status: (string-ascii 20)
  }
)

(define-map adaptation-strategies
  { assessment-id: uint, strategy-id: uint }
  {
    strategy-type: (string-ascii 100),
    priority-level: uint,
    estimated-cost: uint,
    implementation-timeline: uint,
    expected-impact: (string-ascii 200)
  }
)

(define-map implementation-projects
  { project-id: uint }
  {
    assessment-id: uint,
    strategy-id: uint,
    project-lead: principal,
    start-date: uint,
    target-completion: uint,
    budget: uint,
    actual-cost: uint,
    status: (string-ascii 20)
  }
)

(define-map impact-measurements
  { project-id: uint, measurement-id: uint }
  {
    metric-type: (string-ascii 50),
    baseline-value: uint,
    current-value: uint,
    measurement-date: uint,
    notes: (string-ascii 200)
  }
)

(define-map authorized-consultants
  { consultant: principal }
  { authorized: bool }
)

;; Authorization Functions
(define-public (add-consultant (consultant principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-consultants { consultant: consultant } { authorized: true }))
  )
)

(define-public (remove-consultant (consultant principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-consultants { consultant: consultant } { authorized: false }))
  )
)

(define-read-only (is-consultant (principal-check principal))
  (default-to false (get authorized (map-get? authorized-consultants { consultant: principal-check })))
)

;; Vulnerability Assessment Functions
(define-public (create-assessment
  (client principal)
  (location (string-ascii 100))
  (climate-risks (string-ascii 200))
  (vulnerability-score uint))
  (let
    (
      (assessment-id (+ (var-get assessment-counter) u1))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-consultant tx-sender)) err-unauthorized)
    
    (map-set vulnerability-assessments
      { assessment-id: assessment-id }
      {
        client: client,
        location: location,
        climate-risks: climate-risks,
        vulnerability-score: vulnerability-score,
        assessment-date: burn-block-height,
        consultant: tx-sender,
        status: "in-progress"
      }
    )
    
    (var-set assessment-counter assessment-id)
    (ok assessment-id)
  )
)

(define-public (update-assessment-status (assessment-id uint) (new-status (string-ascii 20)))
  (let
    (
      (assessment (unwrap! (map-get? vulnerability-assessments { assessment-id: assessment-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get consultant assessment))) err-unauthorized)
    
    (ok (map-set vulnerability-assessments
      { assessment-id: assessment-id }
      (merge assessment { status: new-status })
    ))
  )
)

;; Strategy Development Functions
(define-public (add-adaptation-strategy
  (assessment-id uint)
  (strategy-id uint)
  (strategy-type (string-ascii 100))
  (priority-level uint)
  (estimated-cost uint)
  (implementation-timeline uint)
  (expected-impact (string-ascii 200)))
  (let
    (
      (assessment (unwrap! (map-get? vulnerability-assessments { assessment-id: assessment-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get consultant assessment)) (is-consultant tx-sender)) err-unauthorized)
    
    (ok (map-set adaptation-strategies
      { assessment-id: assessment-id, strategy-id: strategy-id }
      {
        strategy-type: strategy-type,
        priority-level: priority-level,
        estimated-cost: estimated-cost,
        implementation-timeline: implementation-timeline,
        expected-impact: expected-impact
      }
    ))
  )
)

;; Project Implementation Functions
(define-public (create-implementation-project
  (assessment-id uint)
  (strategy-id uint)
  (project-lead principal)
  (target-completion uint)
  (budget uint))
  (let
    (
      (project-id (+ (var-get project-counter) u1))
      (strategy (unwrap! (map-get? adaptation-strategies { assessment-id: assessment-id, strategy-id: strategy-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-consultant tx-sender)) err-unauthorized)
    
    (map-set implementation-projects
      { project-id: project-id }
      {
        assessment-id: assessment-id,
        strategy-id: strategy-id,
        project-lead: project-lead,
        start-date: burn-block-height,
        target-completion: target-completion,
        budget: budget,
        actual-cost: u0,
        status: "active"
      }
    )
    
    (var-set project-counter project-id)
    (ok project-id)
  )
)

(define-public (update-project-cost (project-id uint) (additional-cost uint))
  (let
    (
      (project (unwrap! (map-get? implementation-projects { project-id: project-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get project-lead project)) (is-consultant tx-sender)) err-unauthorized)
    
    (ok (map-set implementation-projects
      { project-id: project-id }
      (merge project { actual-cost: (+ (get actual-cost project) additional-cost) })
    ))
  )
)

(define-public (update-project-status (project-id uint) (new-status (string-ascii 20)))
  (let
    (
      (project (unwrap! (map-get? implementation-projects { project-id: project-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get project-lead project)) (is-consultant tx-sender)) err-unauthorized)
    
    (ok (map-set implementation-projects
      { project-id: project-id }
      (merge project { status: new-status })
    ))
  )
)

;; Impact Measurement Functions
(define-public (record-impact-measurement
  (project-id uint)
  (measurement-id uint)
  (metric-type (string-ascii 50))
  (baseline-value uint)
  (current-value uint)
  (notes (string-ascii 200)))
  (let
    (
      (project (unwrap! (map-get? implementation-projects { project-id: project-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get project-lead project)) (is-consultant tx-sender)) err-unauthorized)
    
    (ok (map-set impact-measurements
      { project-id: project-id, measurement-id: measurement-id }
      {
        metric-type: metric-type,
        baseline-value: baseline-value,
        current-value: current-value,
        measurement-date: burn-block-height,
        notes: notes
      }
    ))
  )
)

;; Read-Only Functions
(define-read-only (get-assessment (assessment-id uint))
  (ok (map-get? vulnerability-assessments { assessment-id: assessment-id }))
)

(define-read-only (get-strategy (assessment-id uint) (strategy-id uint))
  (ok (map-get? adaptation-strategies { assessment-id: assessment-id, strategy-id: strategy-id }))
)

(define-read-only (get-project (project-id uint))
  (ok (map-get? implementation-projects { project-id: project-id }))
)

(define-read-only (get-impact-measurement (project-id uint) (measurement-id uint))
  (ok (map-get? impact-measurements { project-id: project-id, measurement-id: measurement-id }))
)

(define-read-only (get-assessment-count)
  (ok (var-get assessment-counter))
)

(define-read-only (get-project-count)
  (ok (var-get project-counter))
)

