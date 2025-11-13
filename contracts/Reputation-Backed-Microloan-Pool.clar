(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-funds (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-loan-exists (err u104))
(define-constant err-insufficient-reputation (err u105))
(define-constant err-loan-not-active (err u106))
(define-constant err-already-guaranteed (err u107))

(define-data-var pool-balance uint u0)
(define-data-var next-loan-id uint u1)
(define-data-var min-reputation-score uint u50)

(define-map user-reputation principal uint)
(define-map user-loans-count principal uint)
(define-map user-defaults-count principal uint)

(define-map loans
  uint
  {
    borrower: principal,
    amount: uint,
    repaid-amount: uint,
    interest-rate: uint,
    duration-blocks: uint,
    start-block: uint,
    status: (string-ascii 10),
    guarantors: (list 5 principal),
    guarantor-count: uint
  }
)

(define-map guarantees
  {loan-id: uint, guarantor: principal}
  {amount: uint, reputation-stake: uint}
)

(define-private (get-reputation (user principal))
  (default-to u0 (map-get? user-reputation user))
)

(define-private (get-loans-count (user principal))
  (default-to u0 (map-get? user-loans-count user))
)

(define-private (get-defaults-count (user principal))
  (default-to u0 (map-get? user-defaults-count user))
)

(define-private (calculate-reputation-score (user principal))
  (let ((loan-count (get-loans-count user))
        (defaults (get-defaults-count user)))
    (if (is-eq loan-count u0)
      u50
      (- u100 (* defaults (/ u100 loan-count)))
    )
  )
)

(define-private (update-reputation (user principal))
  (let ((new-score (calculate-reputation-score user)))
    (map-set user-reputation user new-score)
    new-score
  )
)

(define-public (contribute-to-pool (amount uint))
  (let ((contribution-result (stx-transfer? amount tx-sender (as-contract tx-sender))))
    (match contribution-result
      success (begin
        (var-set pool-balance (+ (var-get pool-balance) amount))
        (let ((current-rep (get-reputation tx-sender)))
          (map-set user-reputation tx-sender (+ current-rep (/ amount u1000)))
          (ok amount)
        )
      )
      error err-insufficient-funds
    )
  )
)

(define-public (request-loan (amount uint) (duration-blocks uint) (interest-rate uint))
  (let ((borrower-reputation (get-reputation tx-sender))
        (loan-id (var-get next-loan-id)))
    (asserts! (>= borrower-reputation (var-get min-reputation-score)) err-insufficient-reputation)
    (asserts! (<= amount (var-get pool-balance)) err-insufficient-funds)
    (asserts! (is-none (map-get? loans loan-id)) err-loan-exists)
    
    (map-set loans loan-id {
      borrower: tx-sender,
      amount: amount,
      repaid-amount: u0,
      interest-rate: interest-rate,
      duration-blocks: duration-blocks,
      start-block: stacks-block-height,
      status: "pending",
      guarantors: (list),
      guarantor-count: u0
    })
    
    (var-set next-loan-id (+ loan-id u1))
    (ok loan-id)
  )
)

(define-public (guarantee-loan (loan-id uint) (reputation-stake uint))
  (let ((loan (unwrap! (map-get? loans loan-id) err-not-found))
        (guarantor-reputation (get-reputation tx-sender)))
    (asserts! (is-eq (get status loan) "pending") err-loan-not-active)
    (asserts! (>= guarantor-reputation reputation-stake) err-insufficient-reputation)
    (asserts! (< (get guarantor-count loan) u5) err-already-guaranteed)
    (asserts! (is-none (map-get? guarantees {loan-id: loan-id, guarantor: tx-sender})) err-already-guaranteed)
    
    (map-set guarantees {loan-id: loan-id, guarantor: tx-sender} {
      amount: (get amount loan),
      reputation-stake: reputation-stake
    })
    
    (let ((updated-guarantors (unwrap-panic (as-max-len? (append (get guarantors loan) tx-sender) u5))))
      (map-set loans loan-id (merge loan {
        guarantors: updated-guarantors,
        guarantor-count: (+ (get guarantor-count loan) u1)
      }))
    )
    
    (ok true)
  )
)

(define-public (approve-loan (loan-id uint))
  (let ((loan (unwrap! (map-get? loans loan-id) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status loan) "pending") err-loan-not-active)
    (asserts! (>= (get guarantor-count loan) u2) err-insufficient-reputation)
    
    (let ((transfer-result (as-contract (stx-transfer? (get amount loan) tx-sender (get borrower loan)))))
      (match transfer-result
        success (begin
          (var-set pool-balance (- (var-get pool-balance) (get amount loan)))
          (map-set loans loan-id (merge loan {status: "active"}))
          (ok true)
        )
        error err-insufficient-funds
      )
    )
  )
)

(define-public (repay-loan (loan-id uint) (amount uint))
  (let ((loan (unwrap! (map-get? loans loan-id) err-not-found)))
    (asserts! (is-eq tx-sender (get borrower loan)) err-unauthorized)
    (asserts! (is-eq (get status loan) "active") err-loan-not-active)
    
    (let ((transfer-result (stx-transfer? amount tx-sender (as-contract tx-sender)))
          (new-repaid-amount (+ (get repaid-amount loan) amount))
          (total-due (+ (get amount loan) (/ (* (get amount loan) (get interest-rate loan)) u100))))
      
      (match transfer-result
        success (begin
          (var-set pool-balance (+ (var-get pool-balance) amount))
          (map-set loans loan-id (merge loan {repaid-amount: new-repaid-amount}))
          
          (if (>= new-repaid-amount total-due)
            (begin
              (map-set loans loan-id (merge loan {status: "completed"}))
              (map-set user-loans-count tx-sender (+ (get-loans-count tx-sender) u1))
              (update-reputation tx-sender)
              (ok true)
            )
            (ok true)
          )
        )
        error err-insufficient-funds
      )
    )
  )
)

(define-public (default-loan (loan-id uint))
  (let ((loan (unwrap! (map-get? loans loan-id) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status loan) "active") err-loan-not-active)
    (asserts! (> stacks-block-height (+ (get start-block loan) (get duration-blocks loan))) err-unauthorized)
    
    (map-set loans loan-id (merge loan {status: "defaulted"}))
    (map-set user-defaults-count (get borrower loan) (+ (get-defaults-count (get borrower loan)) u1))
    (update-reputation (get borrower loan))
    
    (ok true)
  )
)

(define-read-only (get-pool-balance)
  (var-get pool-balance)
)

(define-read-only (get-user-reputation (user principal))
  (get-reputation user)
)

(define-read-only (get-loan (loan-id uint))
  (map-get? loans loan-id)
)

(define-read-only (get-guarantee (loan-id uint) (guarantor principal))
  (map-get? guarantees {loan-id: loan-id, guarantor: guarantor})
)

(define-read-only (get-user-stats (user principal))
  {
    reputation: (get-reputation user),
    loans-count: (get-loans-count user),
    defaults-count: (get-defaults-count user)
  }
)


(define-map reputation-delegations
  {delegator: principal, delegatee: principal}
  {delegated-amount: uint, timestamp: uint}
)

(define-map total-delegated-out principal uint)
(define-map total-delegated-in principal uint)

(define-constant err-insufficient-delegation (err u108))
(define-constant err-delegation-exists (err u109))
(define-constant err-max-delegation-reached (err u110))

(define-private (get-total-delegated-out (user principal))
  (default-to u0 (map-get? total-delegated-out user))
)

(define-private (get-total-delegated-in (user principal))
  (default-to u0 (map-get? total-delegated-in user))
)

(define-read-only (get-effective-reputation (user principal))
  (+ (get-reputation user) (get-total-delegated-in user))
)

(define-read-only (get-available-delegation (user principal))
  (let ((base-rep (get-reputation user))
        (delegated-out (get-total-delegated-out user)))
    (if (> base-rep delegated-out)
      (- base-rep delegated-out)
      u0
    )
  )
)

(define-public (delegate-reputation (delegatee principal) (amount uint))
  (let ((available (get-available-delegation tx-sender)))
    (asserts! (not (is-eq tx-sender delegatee)) err-unauthorized)
    (asserts! (>= available amount) err-insufficient-reputation)
    (asserts! (is-none (map-get? reputation-delegations {delegator: tx-sender, delegatee: delegatee})) err-delegation-exists)
    (asserts! (<= (get-total-delegated-in delegatee) u200) err-max-delegation-reached)
    
    (map-set reputation-delegations {delegator: tx-sender, delegatee: delegatee}
      {delegated-amount: amount, timestamp: stacks-block-height})
    (map-set total-delegated-out tx-sender (+ (get-total-delegated-out tx-sender) amount))
    (map-set total-delegated-in delegatee (+ (get-total-delegated-in delegatee) amount))
    (ok true)
  )
)

(define-public (revoke-delegation (delegatee principal))
  (let ((delegation (unwrap! (map-get? reputation-delegations {delegator: tx-sender, delegatee: delegatee}) err-not-found))
        (delegated-amt (get delegated-amount delegation)))
    
    (map-delete reputation-delegations {delegator: tx-sender, delegatee: delegatee})
    (map-set total-delegated-out tx-sender (- (get-total-delegated-out tx-sender) delegated-amt))
    (map-set total-delegated-in delegatee (- (get-total-delegated-in delegatee) delegated-amt))
    (ok delegated-amt)
  )
)

(define-read-only (get-delegation (delegator principal) (delegatee principal))
  (map-get? reputation-delegations {delegator: delegator, delegatee: delegatee})
)


(define-map loan-installment-plans
  uint
  {
    total-installments: uint,
    installment-amount: uint,
    interval-blocks: uint,
    paid-installments: uint,
    last-payment-block: uint,
    next-due-block: uint
  }
)

(define-map installment-payments
  {loan-id: uint, installment-number: uint}
  {amount: uint, paid-at-block: uint}
)

(define-constant err-installment-exists (err u111))
(define-constant err-invalid-installment (err u112))
(define-constant err-installment-not-found (err u113))
(define-constant err-wrong-installment-amount (err u114))

(define-read-only (get-installment-plan (loan-id uint))
  (map-get? loan-installment-plans loan-id)
)

(define-read-only (get-installment-payment (loan-id uint) (installment-number uint))
  (map-get? installment-payments {loan-id: loan-id, installment-number: installment-number})
)

(define-read-only (get-next-installment-due (loan-id uint))
  (let ((plan (map-get? loan-installment-plans loan-id)))
    (match plan
      plan-data (some {
        installment-number: (+ (get paid-installments plan-data) u1),
        amount: (get installment-amount plan-data),
        due-block: (get next-due-block plan-data)
      })
      none
    )
  )
)

(define-public (setup-installment-plan (loan-id uint) (total-installments uint) (interval-blocks uint))
  (let ((loan (unwrap! (map-get? loans loan-id) err-not-found)))
    (asserts! (is-eq tx-sender (get borrower loan)) err-unauthorized)
    (asserts! (is-eq (get status loan) "active") err-loan-not-active)
    (asserts! (is-none (map-get? loan-installment-plans loan-id)) err-installment-exists)
    (asserts! (> total-installments u0) err-invalid-installment)
    
    (let ((total-due (+ (get amount loan) (/ (* (get amount loan) (get interest-rate loan)) u100)))
          (installment-amt (/ total-due total-installments)))
      
      (map-set loan-installment-plans loan-id {
        total-installments: total-installments,
        installment-amount: installment-amt,
        interval-blocks: interval-blocks,
        paid-installments: u0,
        last-payment-block: u0,
        next-due-block: (+ stacks-block-height interval-blocks)
      })
      (ok installment-amt)
    )
  )
)

(define-public (pay-installment (loan-id uint))
  (let ((loan (unwrap! (map-get? loans loan-id) err-not-found))
        (plan (unwrap! (map-get? loan-installment-plans loan-id) err-installment-not-found)))
    
    (asserts! (is-eq tx-sender (get borrower loan)) err-unauthorized)
    (asserts! (is-eq (get status loan) "active") err-loan-not-active)
    (asserts! (< (get paid-installments plan) (get total-installments plan)) err-invalid-installment)
    
    (let ((payment-amount (get installment-amount plan))
          (next-installment-num (+ (get paid-installments plan) u1)))
      
      (try! (stx-transfer? payment-amount tx-sender (as-contract tx-sender)))
      (var-set pool-balance (+ (var-get pool-balance) payment-amount))
      
      (map-set installment-payments 
        {loan-id: loan-id, installment-number: next-installment-num}
        {amount: payment-amount, paid-at-block: stacks-block-height})
      
      (map-set loan-installment-plans loan-id (merge plan {
        paid-installments: next-installment-num,
        last-payment-block: stacks-block-height,
        next-due-block: (+ stacks-block-height (get interval-blocks plan))
      }))
      
      (if (is-eq next-installment-num (get total-installments plan))
        (begin
          (map-set loans loan-id (merge loan {status: "completed"}))
          (map-set user-loans-count tx-sender (+ (get-loans-count tx-sender) u1))
          (update-reputation tx-sender)
          (ok {completed: true, installment: next-installment-num})
        )
        (ok {completed: false, installment: next-installment-num})
      )
    )
  )
)