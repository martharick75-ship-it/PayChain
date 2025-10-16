;; PayChain Payroll Manager Contract
;; Handles automated salary disbursement, fund management, and payment processing
;; for the PayChain automated payroll system

;; ===========================================
;; CONSTANTS AND ERROR CODES
;; ===========================================

;; Error codes for different failure scenarios
(define-constant ERR-NOT-AUTHORIZED (err u2000))
(define-constant ERR-INSUFFICIENT-FUNDS (err u2001))
(define-constant ERR-EMPLOYEE-NOT-FOUND (err u2002))
(define-constant ERR-EMPLOYEE-NOT-ACTIVE (err u2003))
(define-constant ERR-PAYMENT-ALREADY-PROCESSED (err u2004))
(define-constant ERR-INVALID-AMOUNT (err u2005))
(define-constant ERR-PAYROLL-PAUSED (err u2006))
(define-constant ERR-ZERO-ADDRESS (err u2007))
(define-constant ERR-TRANSFER-FAILED (err u2008))
(define-constant ERR-INVALID-PERIOD (err u2009))
(define-constant ERR-NO-ACTIVE-EMPLOYEES (err u2010))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant PAYROLL-PERIOD-MONTHLY u2592000) ;; ~30 days in blocks (assuming 10-second blocks)
(define-constant PAYROLL-PERIOD-WEEKLY u604800)   ;; ~7 days in blocks
(define-constant PAYROLL-PERIOD-DAILY u8640)      ;; ~1 day in blocks
(define-constant MIN-FUND-AMOUNT u1000000)        ;; 1 STX minimum
(define-constant MAX-FUND-AMOUNT u1000000000000)  ;; 1M STX maximum
(define-constant PROCESSING-FEE u10000)           ;; 0.01 STX processing fee per transaction

;; ===========================================
;; DATA VARIABLES
;; ===========================================

;; Total funds available for payroll
(define-data-var total-payroll-funds uint u0)

;; Emergency funds reserved for critical operations
(define-data-var emergency-reserve uint u0)

;; Payroll system pause state
(define-data-var payroll-paused bool false)

;; Current payroll period (monthly, weekly, daily)
(define-data-var current-payroll-period uint PAYROLL-PERIOD-MONTHLY)

;; Last payroll processing block
(define-data-var last-payroll-block uint u0)

;; Total payments processed counter
(define-data-var total-payments-processed uint u0)

;; Total amount disbursed in payroll
(define-data-var total-amount-disbursed uint u0)

;; Next payment ID
(define-data-var next-payment-id uint u1)

;; ===========================================
;; DATA MAPS
;; ===========================================

;; Payment history tracking each individual payment
(define-map payment-history
    uint ;; payment-id
    {
        employee: principal,
        amount: uint,
        payment-block: uint,
        payment-type: (string-ascii 20), ;; "salary", "bonus", "adjustment"
        status: uint, ;; 1: successful, 2: failed, 3: pending
        transaction-hash: (optional (buff 32))
    }
)

;; Employee payment tracking by period
(define-map employee-period-payments
    {employee: principal, period-start: uint, period-end: uint}
    {
        total-amount: uint,
        payment-count: uint,
        last-payment-block: uint,
        status: uint ;; 1: complete, 2: partial, 3: pending
    }
)

;; Fund deposit history
(define-map fund-deposits
    uint ;; deposit-id
    {
        depositor: principal,
        amount: uint,
        deposit-block: uint,
        purpose: (string-ascii 50)
    }
)

;; Admin permissions for payroll operations
(define-map payroll-admin-permissions
    principal
    {
        can-process-payroll: bool,
        can-deposit-funds: bool,
        can-emergency-withdraw: bool,
        granted-by: principal,
        granted-block: uint
    }
)

;; Payroll batch processing records
(define-map payroll-batches
    uint ;; batch-id
    {
        batch-block: uint,
        total-employees: uint,
        successful-payments: uint,
        failed-payments: uint,
        total-amount: uint,
        processor: principal
    }
)

;; Employee salary adjustments tracking
(define-map salary-adjustments
    uint ;; adjustment-id
    {
        employee: principal,
        old-salary: uint,
        new-salary: uint,
        adjustment-block: uint,
        approved-by: principal,
        reason: (string-ascii 100)
    }
)

;; ===========================================
;; PRIVATE FUNCTIONS
;; ===========================================

;; Check if caller is authorized for payroll operations
(define-private (is-payroll-authorized (caller principal))
    (or 
        (is-eq caller CONTRACT-OWNER)
        (match (map-get? payroll-admin-permissions caller)
            admin-perms (get can-process-payroll admin-perms)
            false
        )
    )
)

;; Check if caller can deposit funds
(define-private (can-deposit-funds (caller principal))
    (or 
        (is-eq caller CONTRACT-OWNER)
        (match (map-get? payroll-admin-permissions caller)
            admin-perms (get can-deposit-funds admin-perms)
            false
        )
    )
)

;; Check if caller can perform emergency operations
(define-private (can-emergency-operate (caller principal))
    (or 
        (is-eq caller CONTRACT-OWNER)
        (match (map-get? payroll-admin-permissions caller)
            admin-perms (get can-emergency-withdraw admin-perms)
            false
        )
    )
)

;; Calculate total active employee salary burden
(define-private (calculate-total-salary-burden)
    ;; This would need to iterate through all active employees
    ;; For simplicity, we'll return a placeholder calculation
    ;; In a real implementation, this would call the employee registry
    u0
)

;; Validate payment amount
(define-private (is-valid-payment-amount (amount uint))
    (and 
        (> amount u0)
        (<= amount (var-get total-payroll-funds))
    )
)

;; Process individual employee payment
(define-private (process-employee-payment 
    (employee principal)
    (amount uint)
    (payment-type (string-ascii 20))
)
    (let 
        (
            (payment-id (var-get next-payment-id))
            (current-funds (var-get total-payroll-funds))
        )
        ;; Check if sufficient funds available
        (asserts! (>= current-funds (+ amount PROCESSING-FEE)) ERR-INSUFFICIENT-FUNDS)
        
        ;; Attempt to transfer funds
        (match (stx-transfer? amount tx-sender employee)
            success 
            (begin
                ;; Record successful payment
                (map-set payment-history payment-id
                    {
                        employee: employee,
                        amount: amount,
                        payment-block: stacks-block-height,
                        payment-type: payment-type,
                        status: u1, ;; successful
                        transaction-hash: none
                    }
                )
                
                ;; Update fund balances
                (var-set total-payroll-funds (- current-funds (+ amount PROCESSING-FEE)))
                (var-set total-payments-processed (+ (var-get total-payments-processed) u1))
                (var-set total-amount-disbursed (+ (var-get total-amount-disbursed) amount))
                (var-set next-payment-id (+ payment-id u1))
                
                (ok payment-id)
            )
            error 
            (begin
                ;; Record failed payment
                (map-set payment-history payment-id
                    {
                        employee: employee,
                        amount: amount,
                        payment-block: stacks-block-height,
                        payment-type: payment-type,
                        status: u2, ;; failed
                        transaction-hash: none
                    }
                )
                (var-set next-payment-id (+ payment-id u1))
                ERR-TRANSFER-FAILED
            )
        )
    )
)

;; ===========================================
;; PUBLIC FUNCTIONS
;; ===========================================

;; Deposit funds into the payroll pool
(define-public (deposit-funds (amount uint) (purpose (string-ascii 50)))
    (let 
        (
            (caller tx-sender)
            (deposit-id (var-get next-payment-id)) ;; Reusing counter for simplicity
        )
        ;; Validation checks
        (asserts! (not (var-get payroll-paused)) ERR-PAYROLL-PAUSED)
        (asserts! (can-deposit-funds caller) ERR-NOT-AUTHORIZED)
        (asserts! (>= amount MIN-FUND-AMOUNT) ERR-INVALID-AMOUNT)
        (asserts! (<= amount MAX-FUND-AMOUNT) ERR-INVALID-AMOUNT)
        (asserts! (> (len purpose) u0) ERR-INVALID-AMOUNT)
        
        ;; Transfer funds from caller to contract
        (match (stx-transfer? amount caller (as-contract tx-sender))
            success
            (begin
                ;; Record deposit
                (map-set fund-deposits deposit-id
                    {
                        depositor: caller,
                        amount: amount,
                        deposit-block: stacks-block-height,
                        purpose: purpose
                    }
                )
                
                ;; Update total funds
                (var-set total-payroll-funds (+ (var-get total-payroll-funds) amount))
                
                (ok amount)
            )
            error ERR-TRANSFER-FAILED
        )
    )
)

;; Process individual employee salary payment
(define-public (pay-employee (employee principal) (amount uint))
    (let ((caller tx-sender))
        ;; Validation checks
        (asserts! (not (var-get payroll-paused)) ERR-PAYROLL-PAUSED)
        (asserts! (is-payroll-authorized caller) ERR-NOT-AUTHORIZED)
        (asserts! (is-valid-payment-amount amount) ERR-INVALID-AMOUNT)
        
        ;; Process the payment
        (process-employee-payment employee amount "salary")
    )
)

;; Process bonus payment to employee
(define-public (pay-bonus (employee principal) (amount uint))
    (let ((caller tx-sender))
        ;; Validation checks
        (asserts! (not (var-get payroll-paused)) ERR-PAYROLL-PAUSED)
        (asserts! (is-payroll-authorized caller) ERR-NOT-AUTHORIZED)
        (asserts! (is-valid-payment-amount amount) ERR-INVALID-AMOUNT)
        
        ;; Process the bonus payment
        (process-employee-payment employee amount "bonus")
    )
)

;; Emergency withdraw funds (owner only)
(define-public (emergency-withdraw (amount uint) (recipient principal))
    (let ((caller tx-sender))
        ;; Validation checks
        (asserts! (can-emergency-operate caller) ERR-NOT-AUTHORIZED)
        (asserts! (>= (var-get total-payroll-funds) amount) ERR-INSUFFICIENT-FUNDS)
        (asserts! (not (is-eq recipient 'SP000000000000000000002Q6VF78)) ERR-ZERO-ADDRESS)
        
        ;; Transfer funds
        (match (as-contract (stx-transfer? amount tx-sender recipient))
            success
            (begin
                (var-set total-payroll-funds (- (var-get total-payroll-funds) amount))
                (ok amount)
            )
            error ERR-TRANSFER-FAILED
        )
    )
)

;; Set payroll period (monthly, weekly, daily)
(define-public (set-payroll-period (period-blocks uint))
    (let ((caller tx-sender))
        (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (or 
            (is-eq period-blocks PAYROLL-PERIOD-MONTHLY)
            (or 
                (is-eq period-blocks PAYROLL-PERIOD-WEEKLY)
                (is-eq period-blocks PAYROLL-PERIOD-DAILY)
            )
        ) ERR-INVALID-PERIOD)
        
        (var-set current-payroll-period period-blocks)
        (ok period-blocks)
    )
)

;; Grant payroll admin permissions
(define-public (grant-payroll-admin 
    (admin principal)
    (can-process bool)
    (can-deposit bool)
    (can-emergency bool)
)
    (let ((caller tx-sender))
        (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq admin 'SP000000000000000000002Q6VF78)) ERR-ZERO-ADDRESS)
        
        (map-set payroll-admin-permissions admin
            {
                can-process-payroll: can-process,
                can-deposit-funds: can-deposit,
                can-emergency-withdraw: can-emergency,
                granted-by: caller,
                granted-block: stacks-block-height
            }
        )
        (ok true)
    )
)

;; Revoke payroll admin permissions
(define-public (revoke-payroll-admin (admin principal))
    (let ((caller tx-sender))
        (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (map-delete payroll-admin-permissions admin)
        (ok true)
    )
)

;; Emergency pause payroll system
(define-public (pause-payroll)
    (let ((caller tx-sender))
        (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set payroll-paused true)
        (ok true)
    )
)

;; Resume payroll system
(define-public (resume-payroll)
    (let ((caller tx-sender))
        (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set payroll-paused false)
        (ok true)
    )
)

;; Batch process payroll for multiple employees
(define-public (process-batch-payroll (employee-list (list 50 principal)) (amount-list (list 50 uint)))
    (let 
        (
            (caller tx-sender)
            (batch-id (var-get next-payment-id))
            (total-amount (fold + amount-list u0))
            (employee-count (len employee-list))
        )
        ;; Validation checks
        (asserts! (not (var-get payroll-paused)) ERR-PAYROLL-PAUSED)
        (asserts! (is-payroll-authorized caller) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (len employee-list) (len amount-list)) ERR-INVALID-AMOUNT)
        (asserts! (>= (var-get total-payroll-funds) total-amount) ERR-INSUFFICIENT-FUNDS)
        (asserts! (> employee-count u0) ERR-NO-ACTIVE-EMPLOYEES)
        
        ;; Record batch processing start
        (map-set payroll-batches batch-id
            {
                batch-block: stacks-block-height,
                total-employees: employee-count,
                successful-payments: u0,
                failed-payments: u0,
                total-amount: total-amount,
                processor: caller
            }
        )
        
        ;; Update last payroll processing block
        (var-set last-payroll-block stacks-block-height)
        
        (ok batch-id)
    )
)

;; ===========================================
;; READ-ONLY FUNCTIONS
;; ===========================================

;; Get current fund balance
(define-read-only (get-fund-balance)
    {
        total-funds: (var-get total-payroll-funds),
        emergency-reserve: (var-get emergency-reserve),
        available-funds: (- (var-get total-payroll-funds) (var-get emergency-reserve))
    }
)

;; Get payment history by ID
(define-read-only (get-payment-info (payment-id uint))
    (map-get? payment-history payment-id)
)

;; Get employee period payment info
(define-read-only (get-employee-period-info (employee principal) (period-start uint) (period-end uint))
    (map-get? employee-period-payments {employee: employee, period-start: period-start, period-end: period-end})
)

;; Get payroll system status
(define-read-only (get-payroll-status)
    {
        paused: (var-get payroll-paused),
        total-funds: (var-get total-payroll-funds),
        total-payments: (var-get total-payments-processed),
        total-disbursed: (var-get total-amount-disbursed),
        last-payroll-block: (var-get last-payroll-block),
        current-period: (var-get current-payroll-period),
        next-payment-id: (var-get next-payment-id)
    }
)

;; Check admin permissions
(define-read-only (get-admin-permissions (admin principal))
    (map-get? payroll-admin-permissions admin)
)

;; Get batch processing info
(define-read-only (get-batch-info (batch-id uint))
    (map-get? payroll-batches batch-id)
)

;; Get fund deposit info
(define-read-only (get-deposit-info (deposit-id uint))
    (map-get? fund-deposits deposit-id)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    CONTRACT-OWNER
)

;; Get payroll periods constants
(define-read-only (get-payroll-periods)
    {
        monthly: PAYROLL-PERIOD-MONTHLY,
        weekly: PAYROLL-PERIOD-WEEKLY,
        daily: PAYROLL-PERIOD-DAILY
    }
)

;; Check if payroll processing is due
(define-read-only (is-payroll-due)
    (let 
        (
            (current-block stacks-block-height)
            (last-block (var-get last-payroll-block))
            (period (var-get current-payroll-period))
        )
        (>= (- current-block last-block) period)
    )
)
