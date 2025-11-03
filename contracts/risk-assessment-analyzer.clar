;; Risk Assessment Analyzer
;; Evaluates contractual risks and assigns severity scores
;; Identifies unfavorable terms, checks compliance, and generates recommendations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-unauthorized (err u204))

;; Risk severity levels
(define-constant severity-low u1)
(define-constant severity-medium u2)
(define-constant severity-high u3)
(define-constant severity-critical u4)

;; Risk categories
(define-constant risk-financial u1)
(define-constant risk-legal u2)
(define-constant risk-operational u3)
(define-constant risk-compliance u4)
(define-constant risk-reputational u5)
(define-constant risk-strategic u6)

;; Data Variables
(define-data-var assessment-counter uint u0)
(define-data-var risk-counter uint u0)
(define-data-var recommendation-counter uint u0)
(define-data-var regulation-counter uint u0)

;; Data Maps
(define-map assessments
  { assessment-id: uint }
  {
    contract-id: uint,
    assessor: principal,
    overall-risk-score: uint,
    total-risks: uint,
    critical-risks: uint,
    assessed-at: uint,
    status: (string-ascii 20)
  }
)

(define-map risks
  { risk-id: uint }
  {
    assessment-id: uint,
    risk-category: uint,
    severity: uint,
    risk-description: (string-utf8 500),
    affected-clause-id: uint,
    is-one-sided: bool,
    is-ambiguous: bool,
    detected-at: uint
  }
)

(define-map recommendations
  { recommendation-id: uint }
  {
    risk-id: uint,
    recommendation-text: (string-utf8 500),
    priority: uint,
    implementation-effort: uint,
    potential-impact: uint,
    created-at: uint
  }
)

(define-map regulations
  { regulation-id: uint }
  {
    regulation-name: (string-ascii 100),
    jurisdiction: (string-ascii 50),
    compliance-requirement: (string-utf8 500),
    penalty-severity: uint,
    active: bool
  }
)

(define-map compliance-checks
  { assessment-id: uint, regulation-id: uint }
  {
    is-compliant: bool,
    compliance-score: uint,
    gaps: (string-utf8 500)
  }
)

(define-map executive-summaries
  { assessment-id: uint }
  {
    summary: (string-utf8 1000),
    key-findings: (string-utf8 500),
    action-items: (string-utf8 500),
    recommendation-count: uint
  }
)

;; Private Functions
(define-private (is-assessment-owner (assessment-id uint) (caller principal))
  (match (map-get? assessments { assessment-id: assessment-id })
    assessment-data (is-eq (get assessor assessment-data) caller)
    false
  )
)

(define-private (validate-severity (severity uint))
  (and (>= severity u1) (<= severity u4))
)

(define-private (validate-risk-category (category uint))
  (and (>= category u1) (<= category u6))
)

(define-private (calculate-overall-risk
    (total-risks uint)
    (critical-count uint)
    (high-count uint)
  )
  (let (
    (critical-weight (* critical-count u100))
    (high-weight (* high-count u70))
    (base-score (+ critical-weight high-weight))
  )
    (if (> base-score u100)
      u100
      base-score
    )
  )
)

;; Public Functions

;; Create a new risk assessment
(define-public (create-assessment (contract-id uint))
  (let (
    (new-assessment-id (+ (var-get assessment-counter) u1))
  )
    (map-set assessments
      { assessment-id: new-assessment-id }
      {
        contract-id: contract-id,
        assessor: tx-sender,
        overall-risk-score: u0,
        total-risks: u0,
        critical-risks: u0,
        assessed-at: stacks-block-height,
        status: "in-progress"
      }
    )
    (var-set assessment-counter new-assessment-id)
    (ok new-assessment-id)
  )
)

;; Identify and record a risk
(define-public (identify-risk
    (assessment-id uint)
    (risk-category uint)
    (severity uint)
    (risk-description (string-utf8 500))
    (affected-clause-id uint)
    (is-one-sided bool)
    (is-ambiguous bool)
  )
  (let (
    (new-risk-id (+ (var-get risk-counter) u1))
    (assessment-data (unwrap! (map-get? assessments { assessment-id: assessment-id }) err-not-found))
  )
    (asserts! (is-assessment-owner assessment-id tx-sender) err-unauthorized)
    (asserts! (validate-severity severity) err-invalid-input)
    (asserts! (validate-risk-category risk-category) err-invalid-input)
    
    (map-set risks
      { risk-id: new-risk-id }
      {
        assessment-id: assessment-id,
        risk-category: risk-category,
        severity: severity,
        risk-description: risk-description,
        affected-clause-id: affected-clause-id,
        is-one-sided: is-one-sided,
        is-ambiguous: is-ambiguous,
        detected-at: stacks-block-height
      }
    )
    
    ;; Update assessment counters
    (map-set assessments
      { assessment-id: assessment-id }
      (merge assessment-data {
        total-risks: (+ (get total-risks assessment-data) u1),
        critical-risks: (if (is-eq severity severity-critical)
          (+ (get critical-risks assessment-data) u1)
          (get critical-risks assessment-data)
        )
      })
    )
    
    (var-set risk-counter new-risk-id)
    (ok new-risk-id)
  )
)

;; Add a recommendation for a risk
(define-public (add-recommendation
    (risk-id uint)
    (recommendation-text (string-utf8 500))
    (priority uint)
    (implementation-effort uint)
    (potential-impact uint)
  )
  (let (
    (new-recommendation-id (+ (var-get recommendation-counter) u1))
    (risk-data (unwrap! (map-get? risks { risk-id: risk-id }) err-not-found))
    (assessment-id (get assessment-id risk-data))
  )
    (asserts! (is-assessment-owner assessment-id tx-sender) err-unauthorized)
    (asserts! (<= priority u10) err-invalid-input)
    (asserts! (<= implementation-effort u10) err-invalid-input)
    (asserts! (<= potential-impact u100) err-invalid-input)
    
    (map-set recommendations
      { recommendation-id: new-recommendation-id }
      {
        risk-id: risk-id,
        recommendation-text: recommendation-text,
        priority: priority,
        implementation-effort: implementation-effort,
        potential-impact: potential-impact,
        created-at: stacks-block-height
      }
    )
    
    (var-set recommendation-counter new-recommendation-id)
    (ok new-recommendation-id)
  )
)

;; Register a regulation for compliance checking
(define-public (register-regulation
    (regulation-name (string-ascii 100))
    (jurisdiction (string-ascii 50))
    (compliance-requirement (string-utf8 500))
    (penalty-severity uint)
  )
  (let (
    (new-regulation-id (+ (var-get regulation-counter) u1))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (validate-severity penalty-severity) err-invalid-input)
    
    (map-set regulations
      { regulation-id: new-regulation-id }
      {
        regulation-name: regulation-name,
        jurisdiction: jurisdiction,
        compliance-requirement: compliance-requirement,
        penalty-severity: penalty-severity,
        active: true
      }
    )
    
    (var-set regulation-counter new-regulation-id)
    (ok new-regulation-id)
  )
)

;; Record compliance check result
(define-public (record-compliance-check
    (assessment-id uint)
    (regulation-id uint)
    (is-compliant bool)
    (compliance-score uint)
    (gaps (string-utf8 500))
  )
  (let (
    (assessment-data (unwrap! (map-get? assessments { assessment-id: assessment-id }) err-not-found))
    (regulation-data (unwrap! (map-get? regulations { regulation-id: regulation-id }) err-not-found))
  )
    (asserts! (is-assessment-owner assessment-id tx-sender) err-unauthorized)
    (asserts! (<= compliance-score u100) err-invalid-input)
    
    (map-set compliance-checks
      { assessment-id: assessment-id, regulation-id: regulation-id }
      {
        is-compliant: is-compliant,
        compliance-score: compliance-score,
        gaps: gaps
      }
    )
    (ok true)
  )
)

;; Generate executive summary
(define-public (generate-summary
    (assessment-id uint)
    (summary (string-utf8 1000))
    (key-findings (string-utf8 500))
    (action-items (string-utf8 500))
    (recommendation-count uint)
  )
  (let (
    (assessment-data (unwrap! (map-get? assessments { assessment-id: assessment-id }) err-not-found))
  )
    (asserts! (is-assessment-owner assessment-id tx-sender) err-unauthorized)
    
    (map-set executive-summaries
      { assessment-id: assessment-id }
      {
        summary: summary,
        key-findings: key-findings,
        action-items: action-items,
        recommendation-count: recommendation-count
      }
    )
    (ok true)
  )
)

;; Update overall risk score
(define-public (update-risk-score
    (assessment-id uint)
    (new-score uint)
  )
  (let (
    (assessment-data (unwrap! (map-get? assessments { assessment-id: assessment-id }) err-not-found))
  )
    (asserts! (is-assessment-owner assessment-id tx-sender) err-unauthorized)
    (asserts! (<= new-score u100) err-invalid-input)
    
    (map-set assessments
      { assessment-id: assessment-id }
      (merge assessment-data { overall-risk-score: new-score })
    )
    (ok true)
  )
)

;; Finalize assessment
(define-public (finalize-assessment (assessment-id uint))
  (let (
    (assessment-data (unwrap! (map-get? assessments { assessment-id: assessment-id }) err-not-found))
  )
    (asserts! (is-assessment-owner assessment-id tx-sender) err-unauthorized)
    (map-set assessments
      { assessment-id: assessment-id }
      (merge assessment-data { status: "completed" })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get assessment details
(define-read-only (get-assessment (assessment-id uint))
  (ok (map-get? assessments { assessment-id: assessment-id }))
)

;; Get risk details
(define-read-only (get-risk (risk-id uint))
  (ok (map-get? risks { risk-id: risk-id }))
)

;; Get recommendation
(define-read-only (get-recommendation (recommendation-id uint))
  (ok (map-get? recommendations { recommendation-id: recommendation-id }))
)

;; Get regulation
(define-read-only (get-regulation (regulation-id uint))
  (ok (map-get? regulations { regulation-id: regulation-id }))
)

;; Get compliance check
(define-read-only (get-compliance-check (assessment-id uint) (regulation-id uint))
  (ok (map-get? compliance-checks { assessment-id: assessment-id, regulation-id: regulation-id }))
)

;; Get executive summary
(define-read-only (get-executive-summary (assessment-id uint))
  (ok (map-get? executive-summaries { assessment-id: assessment-id }))
)

;; Get total assessments
(define-read-only (get-total-assessments)
  (ok (var-get assessment-counter))
)

;; Get total risks
(define-read-only (get-total-risks)
  (ok (var-get risk-counter))
)

;; Get total recommendations
(define-read-only (get-total-recommendations)
  (ok (var-get recommendation-counter))
)


;; title: risk-assessment-analyzer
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

