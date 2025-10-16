;; PayChain Employee Registry Contract
;; Manages employee registration, salary configuration, and status tracking
;; for the PayChain automated payroll system

;; ===========================================
;; CONSTANTS AND ERROR CODES
;; ===========================================

;; Error codes for different failure scenarios
(define-constant ERR-NOT-AUTHORIZED (err u1000))
(define-constant ERR-EMPLOYEE-NOT-FOUND (err u1001))
(define-constant ERR-EMPLOYEE-ALREADY-EXISTS (err u1002))
(define-constant ERR-INVALID-SALARY (err u1003))
(define-constant ERR-EMPLOYEE-NOT-ACTIVE (err u1004))
(define-constant ERR-INVALID-STATUS (err u1005))
(define-constant ERR-ZERO-ADDRESS (err u1006))
(define-constant ERR-SAME-ADDRESS (err u1007))
(define-constant ERR-INVALID-INPUT (err u1008))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-SALARY u1000000) ;; 1 STX minimum salary
(define-constant MAX-SALARY u100000000000) ;; 100,000 STX maximum salary
(define-constant EMPLOYEE-STATUS-ACTIVE u1)
(define-constant EMPLOYEE-STATUS-INACTIVE u2)
(define-constant EMPLOYEE-STATUS-SUSPENDED u3)

;; ===========================================
;; DATA VARIABLES
;; ===========================================

;; Track total number of employees registered
(define-data-var total-employees uint u0)

;; Track total active employees
(define-data-var active-employees uint u0)

;; Contract paused state for emergency situations
(define-data-var contract-paused bool false)

;; Next employee ID to assign
(define-data-var next-employee-id uint u1)

;; ===========================================
;; DATA MAPS
;; ===========================================

;; Main employee registry mapping employee address to their information
(define-map employees 
    principal
    {
        employee-id: uint,
        salary: uint,
        status: uint,
        registration-block: uint,
        last-updated-block: uint,
        total-payments-received: uint,
        department: (string-ascii 50),
        position: (string-ascii 50)
    }
)

;; Secondary mapping for employee ID to principal (for reverse lookup)
(define-map employee-id-to-principal 
    uint 
    principal
)

;; Department employee count tracking
(define-map department-stats
    (string-ascii 50)
    {
        total-employees: uint,
        active-employees: uint,
        total-salary-budget: uint
    }
)

;; Admin permissions mapping
(define-map admin-permissions 
    principal 
    bool
)

;; ===========================================
;; PRIVATE FUNCTIONS
;; ===========================================

;; Check if caller is authorized (contract owner or admin)
(define-private (is-authorized (caller principal))
    (or 
        (is-eq caller CONTRACT-OWNER)
        (default-to false (map-get? admin-permissions caller))
    )
)

;; Validate salary amount is within acceptable range
(define-private (is-valid-salary (amount uint))
    (and 
        (>= amount MIN-SALARY)
        (<= amount MAX-SALARY)
    )
)

;; Validate employee status value
(define-private (is-valid-status (status uint))
    (or 
        (is-eq status EMPLOYEE-STATUS-ACTIVE)
        (or 
            (is-eq status EMPLOYEE-STATUS-INACTIVE)
            (is-eq status EMPLOYEE-STATUS-SUSPENDED)
        )
    )
)

;; Update department statistics when employee data changes
(define-private (update-department-stats 
    (department (string-ascii 50))
    (salary-change int)
    (employee-count-change int)
    (active-count-change int)
)
    (let 
        (
            (current-stats (default-to 
                {total-employees: u0, active-employees: u0, total-salary-budget: u0}
                (map-get? department-stats department)
            ))
        )
        (map-set department-stats department
            {
                total-employees: (+ (get total-employees current-stats) (to-uint employee-count-change)),
                active-employees: (+ (get active-employees current-stats) (to-uint active-count-change)),
                total-salary-budget: (+ (get total-salary-budget current-stats) (to-uint salary-change))
            }
        )
    )
)

;; ===========================================
;; PUBLIC FUNCTIONS
;; ===========================================

;; Register a new employee in the system
(define-public (register-employee 
    (employee principal) 
    (salary uint)
    (department (string-ascii 50))
    (position (string-ascii 50))
)
    (let 
        (
            (employee-id (var-get next-employee-id))
            (caller tx-sender)
        )
        ;; Validation checks
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-authorized caller) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq employee 'SP000000000000000000002Q6VF78)) ERR-ZERO-ADDRESS)
        (asserts! (is-none (map-get? employees employee)) ERR-EMPLOYEE-ALREADY-EXISTS)
        (asserts! (is-valid-salary salary) ERR-INVALID-SALARY)
        (asserts! (> (len department) u0) ERR-INVALID-INPUT)
        (asserts! (> (len position) u0) ERR-INVALID-INPUT)
        
        ;; Register the employee
        (map-set employees employee
            {
                employee-id: employee-id,
                salary: salary,
                status: EMPLOYEE-STATUS-ACTIVE,
                registration-block: stacks-block-height,
                last-updated-block: stacks-block-height,
                total-payments-received: u0,
                department: department,
                position: position
            }
        )
        
        ;; Create reverse lookup mapping
        (map-set employee-id-to-principal employee-id employee)
        
        ;; Update counters
        (var-set total-employees (+ (var-get total-employees) u1))
        (var-set active-employees (+ (var-get active-employees) u1))
        (var-set next-employee-id (+ employee-id u1))
        
        ;; Update department statistics
        (update-department-stats department (to-int salary) 1 1)
        
        (ok employee-id)
    )
)

;; Update an employee's salary
(define-public (update-salary (employee principal) (new-salary uint))
    (let 
        (
            (caller tx-sender)
            (employee-data (unwrap! (map-get? employees employee) ERR-EMPLOYEE-NOT-FOUND))
            (old-salary (get salary employee-data))
            (department (get department employee-data))
        )
        ;; Validation checks
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-authorized caller) ERR-NOT-AUTHORIZED)
        (asserts! (is-valid-salary new-salary) ERR-INVALID-SALARY)
        
        ;; Update employee salary
        (map-set employees employee
            (merge employee-data {
                salary: new-salary,
                last-updated-block: stacks-block-height
            })
        )
        
        ;; Update department statistics
        (update-department-stats 
            department 
            (- (to-int new-salary) (to-int old-salary))
            0 
            0
        )
        
        (ok true)
    )
)

;; Set employee status (active, inactive, suspended)
(define-public (set-employee-status (employee principal) (new-status uint))
    (let 
        (
            (caller tx-sender)
            (employee-data (unwrap! (map-get? employees employee) ERR-EMPLOYEE-NOT-FOUND))
            (old-status (get status employee-data))
            (department (get department employee-data))
            (was-active (is-eq old-status EMPLOYEE-STATUS-ACTIVE))
            (will-be-active (is-eq new-status EMPLOYEE-STATUS-ACTIVE))
        )
        ;; Validation checks
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-authorized caller) ERR-NOT-AUTHORIZED)
        (asserts! (is-valid-status new-status) ERR-INVALID-STATUS)
        
        ;; Update employee status
        (map-set employees employee
            (merge employee-data {
                status: new-status,
                last-updated-block: stacks-block-height
            })
        )
        
        ;; Update active employee counter
        (if (and was-active (not will-be-active))
            (var-set active-employees (- (var-get active-employees) u1))
            (if (and (not was-active) will-be-active)
                (var-set active-employees (+ (var-get active-employees) u1))
                false
            )
        )
        
        ;; Update department statistics
        (if (and was-active (not will-be-active))
            (update-department-stats department 0 0 -1)
            (if (and (not was-active) will-be-active)
                (update-department-stats department 0 0 1)
                false
            )
        )
        
        (ok true)
    )
)

;; Remove an employee from the system
(define-public (remove-employee (employee principal))
    (let 
        (
            (caller tx-sender)
            (employee-data (unwrap! (map-get? employees employee) ERR-EMPLOYEE-NOT-FOUND))
            (employee-id (get employee-id employee-data))
            (department (get department employee-data))
            (salary (get salary employee-data))
            (is-active (is-eq (get status employee-data) EMPLOYEE-STATUS-ACTIVE))
        )
        ;; Validation checks
        (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-authorized caller) ERR-NOT-AUTHORIZED)
        
        ;; Remove employee mappings
        (map-delete employees employee)
        (map-delete employee-id-to-principal employee-id)
        
        ;; Update counters
        (var-set total-employees (- (var-get total-employees) u1))
        (if is-active
            (var-set active-employees (- (var-get active-employees) u1))
            false
        )
        
        ;; Update department statistics
        (update-department-stats 
            department 
            (- (to-int salary))
            -1
            (if is-active -1 0)
        )
        
        (ok true)
    )
)

;; Grant admin permissions to a user
(define-public (grant-admin-permission (admin principal))
    (let ((caller tx-sender))
        (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (not (is-eq admin 'SP000000000000000000002Q6VF78)) ERR-ZERO-ADDRESS)
        (map-set admin-permissions admin true)
        (ok true)
    )
)

;; Revoke admin permissions from a user
(define-public (revoke-admin-permission (admin principal))
    (let ((caller tx-sender))
        (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (map-delete admin-permissions admin)
        (ok true)
    )
)

;; Emergency pause function
(define-public (pause-contract)
    (let ((caller tx-sender))
        (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set contract-paused true)
        (ok true)
    )
)

;; Resume contract operations
(define-public (resume-contract)
    (let ((caller tx-sender))
        (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set contract-paused false)
        (ok true)
    )
)

;; ===========================================
;; READ-ONLY FUNCTIONS
;; ===========================================

;; Get employee information by address
(define-read-only (get-employee-info (employee principal))
    (map-get? employees employee)
)

;; Get employee information by ID
(define-read-only (get-employee-by-id (employee-id uint))
    (match (map-get? employee-id-to-principal employee-id)
        employee-principal (map-get? employees employee-principal)
        none
    )
)

;; Check if employee exists and is active
(define-read-only (is-employee-active (employee principal))
    (match (map-get? employees employee)
        employee-data (is-eq (get status employee-data) EMPLOYEE-STATUS-ACTIVE)
        false
    )
)

;; Get total number of employees
(define-read-only (get-total-employees)
    (var-get total-employees)
)

;; Get total number of active employees
(define-read-only (get-active-employees)
    (var-get active-employees)
)

;; Get department statistics
(define-read-only (get-department-stats (department (string-ascii 50)))
    (map-get? department-stats department)
)

;; Check if address has admin permissions
(define-read-only (is-admin (user principal))
    (or 
        (is-eq user CONTRACT-OWNER)
        (default-to false (map-get? admin-permissions user))
    )
)

;; Get contract pause status
(define-read-only (get-contract-status)
    {
        paused: (var-get contract-paused),
        total-employees: (var-get total-employees),
        active-employees: (var-get active-employees),
        next-employee-id: (var-get next-employee-id)
    }
)

;; Get contract owner
(define-read-only (get-contract-owner)
    CONTRACT-OWNER
)

;; Get salary limits
(define-read-only (get-salary-limits)
    {
        min-salary: MIN-SALARY,
        max-salary: MAX-SALARY
    }
)
