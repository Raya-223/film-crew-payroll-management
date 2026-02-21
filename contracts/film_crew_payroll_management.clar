;; title: film_crew_payroll_management
;; version: 1.0.0
;; summary: Smart contract for Film Crew Payroll Management

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u403)
(define-constant ERR-INVALID-AMOUNT u400)
(define-constant ERR-INSUFFICIENT-BALANCE u401)
(define-constant ERR-ALREADY-PAID u409)

(define-data-var contract-owner principal tx-sender)
(define-data-var total-payroll uint u0)

(define-map crew-members
  { crew-id: uint }
  {
    name: (string-ascii 100),
    role: (string-ascii 50),
    daily-rate: uint,
    active: bool,
    created-at: uint
  }
)

(define-map payroll-records
  { crew-id: uint, pay-period: uint }
  {
    amount: uint,
    paid: bool,
    paid-at: uint,
    tx-hash: (string-ascii 66)
  }
)

(define-map crew-balance
  { crew-id: uint }
  { balance: uint }
)

(define-read-only (get-crew-member (crew-id uint))
  (map-get? crew-members { crew-id: crew-id })
)

(define-read-only (get-payroll-record (crew-id uint) (pay-period uint))
  (map-get? payroll-records { crew-id: crew-id, pay-period: pay-period })
)

(define-read-only (get-crew-balance (crew-id uint))
  (default-to { balance: u0 } (map-get? crew-balance { crew-id: crew-id }))
)

(define-public (register-crew-member (crew-id uint) (name (string-ascii 100)) (role (string-ascii 50)) (daily-rate uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (asserts! (> daily-rate u0) (err ERR-INVALID-AMOUNT))
    (map-set crew-members
      { crew-id: crew-id }
      {
        name: name,
        role: role,
        daily-rate: daily-rate,
        active: true,
        created-at: burn-block-height
      }
    )
    (ok true)
  )
)

(define-public (process-payment (crew-id uint) (pay-period uint) (days-worked uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (let ((crew-member (unwrap! (map-get? crew-members { crew-id: crew-id }) (err ERR-NOT-FOUND)))
          (payment-amount (/ (* (get daily-rate crew-member) days-worked) u1)))
      (asserts! (is-none (map-get? payroll-records { crew-id: crew-id, pay-period: pay-period })) (err ERR-ALREADY-PAID))
      (map-set payroll-records
        { crew-id: crew-id, pay-period: pay-period }
        {
          amount: payment-amount,
          paid: true,
          paid-at: burn-block-height,
          tx-hash: ""
        }
      )
      (map-set crew-balance
        { crew-id: crew-id }
        { balance: (+ (get balance (get-crew-balance crew-id)) payment-amount) }
      )
      (var-set total-payroll (+ (var-get total-payroll) payment-amount))
      (ok payment-amount)
    )
  )
)

(define-public (deactivate-crew-member (crew-id uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) (err ERR-UNAUTHORIZED))
    (let ((crew-member (unwrap! (map-get? crew-members { crew-id: crew-id }) (err ERR-NOT-FOUND))))
      (map-set crew-members
        { crew-id: crew-id }
        (merge crew-member { active: false })
      )
      (ok true)
    )
  )
)

(define-public (withdraw-payment (crew-id uint) (amount uint))
  (begin
    (let ((current-balance (get balance (get-crew-balance crew-id))))
      (asserts! (>= current-balance amount) (err ERR-INSUFFICIENT-BALANCE))
      (map-set crew-balance
        { crew-id: crew-id }
        { balance: (- current-balance amount) }
      )
      (ok amount)
    )
  )
)
