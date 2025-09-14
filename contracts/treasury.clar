;; Treasury Contract for Social Impact DAO
;; Manages funds and executes approved transfers based on governance decisions

;; Constants
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_INSUFFICIENT_FUNDS (err u402))
(define-constant ERR_INVALID_AMOUNT (err u400))
(define-constant ERR_TRANSFER_FAILED (err u500))

;; Data Variables
(define-data-var treasury-admin principal tx-sender)
(define-data-var governance-contract (optional principal) none)
(define-data-var total-received uint u0)
(define-data-var total-disbursed uint u0)

;; Maps to track fund flows
(define-map deposits
    { deposit-id: uint }
    {
        depositor: principal,
        amount: uint,
        timestamp: uint,
        purpose: (string-ascii 100)
    }
)

(define-map disbursements
    { disbursement-id: uint }
    {
        recipient: principal,
        amount: uint,
        timestamp: uint,
        purpose: (string-ascii 100),
        proposal-id: (optional uint)
    }
)

(define-data-var deposit-counter uint u0)
(define-data-var disbursement-counter uint u0)

;; Set governance contract (admin only)
(define-public (set-governance-contract (contract principal))
    (begin
        (asserts! (is-eq tx-sender (var-get treasury-admin)) ERR_UNAUTHORIZED)
        (var-set governance-contract (some contract))
        (ok true)
    )
)

;; Receive STX deposits
(define-public (deposit-stx (amount uint) (purpose (string-ascii 100)))
    (let ((deposit-id (+ (var-get deposit-counter) u1)))
        
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        
        ;; Transfer STX to treasury
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Record deposit
        (map-set deposits { deposit-id: deposit-id }
            {
                depositor: tx-sender,
                amount: amount,
                timestamp: block-height,
                purpose: purpose
            }
        )
        
        ;; Update counters
        (var-set deposit-counter deposit-id)
        (var-set total-received (+ (var-get total-received) amount))
        
        (ok deposit-id)
    )
)

;; Transfer funds (governance only)
(define-public (transfer-funds (recipient principal) (amount uint) (purpose (string-ascii 100)) (proposal-id (optional uint)))
    (let ((disbursement-id (+ (var-get disbursement-counter) u1))
          (current-balance (stx-get-balance (as-contract tx-sender))))
        
        ;; Check authorization - only governance contract can call this
        (asserts! (is-some (var-get governance-contract)) ERR_UNAUTHORIZED)
        (asserts! (is-eq tx-sender (unwrap-panic (var-get governance-contract))) ERR_UNAUTHORIZED)
        
        ;; Validate amount
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (>= current-balance amount) ERR_INSUFFICIENT_FUNDS)
        
        ;; Transfer funds
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        
        ;; Record disbursement
        (map-set disbursements { disbursement-id: disbursement-id }
            {
                recipient: recipient,
                amount: amount,
                timestamp: block-height,
                purpose: purpose,
                proposal-id: proposal-id
            }
        )
        
        ;; Update counters
        (var-set disbursement-counter disbursement-id)
        (var-set total-disbursed (+ (var-get total-disbursed) amount))
        
        (ok disbursement-id)
    )
)

;; Emergency withdrawal (admin only)
(define-public (emergency-withdraw (recipient principal) (amount uint))
    (let ((current-balance (stx-get-balance (as-contract tx-sender))))
        
        (asserts! (is-eq tx-sender (var-get treasury-admin)) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (>= current-balance amount) ERR_INSUFFICIENT_FUNDS)
        
        ;; Transfer funds
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        
        ;; Record as special disbursement
        (let ((disbursement-id (+ (var-get disbursement-counter) u1)))
            (map-set disbursements { disbursement-id: disbursement-id }
                {
                    recipient: recipient,
                    amount: amount,
                    timestamp: block-height,
                    purpose: "EMERGENCY_WITHDRAWAL",
                    proposal-id: none
                }
            )
            
            (var-set disbursement-counter disbursement-id)
            (var-set total-disbursed (+ (var-get total-disbursed) amount))
        )
        
        (ok true)
    )
)

;; Transfer admin role
(define-public (transfer-admin (new-admin principal))
    (begin
        (asserts! (is-eq tx-sender (var-get treasury-admin)) ERR_UNAUTHORIZED)
        (var-set treasury-admin new-admin)
        (ok true)
    )
)

;; Read-only functions
(define-read-only (get-balance)
    (stx-get-balance (as-contract tx-sender))
)

(define-read-only (get-treasury-stats)
    {
        current-balance: (stx-get-balance (as-contract tx-sender)),
        total-received: (var-get total-received),
        total-disbursed: (var-get total-disbursed),
        total-deposits: (var-get deposit-counter),
        total-disbursements: (var-get disbursement-counter)
    }
)

(define-read-only (get-deposit (deposit-id uint))
    (map-get? deposits { deposit-id: deposit-id })
)

(define-read-only (get-disbursement (disbursement-id uint))
    (map-get? disbursements { disbursement-id: disbursement-id })
)

(define-read-only (get-admin)
    (var-get treasury-admin)
)

(define-read-only (get-governance-contract)
    (var-get governance-contract)
)

;; Check if sufficient funds for proposal
(define-read-only (can-fund-proposal (amount uint))
    (>= (stx-get-balance (as-contract tx-sender)) amount)
)

;; Get recent deposits (last 10)
(define-read-only (get-recent-activity)
    {
        last-deposit-id: (var-get deposit-counter),
        last-disbursement-id: (var-get disbursement-counter),
        current-balance: (stx-get-balance (as-contract tx-sender))
    }
)