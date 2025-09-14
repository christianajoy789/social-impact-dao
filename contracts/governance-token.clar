;; Governance Token for Social Impact DAO
;; A simple fungible token that represents voting power and participation rewards

(define-fungible-token governance-token)

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_INSUFFICIENT_FUNDS (err u402))
(define-constant ERR_INVALID_AMOUNT (err u400))

;; Data Variables
(define-data-var token-name (string-ascii 32) "SocialDAO")
(define-data-var token-symbol (string-ascii 10) "SDAO")
(define-data-var token-decimals uint u6)
(define-data-var total-supply uint u0)
(define-data-var contract-admin principal CONTRACT_OWNER)

;; Token Metadata (SIP-010)
(define-read-only (get-name)
    (ok (var-get token-name))
)

(define-read-only (get-symbol)
    (ok (var-get token-symbol))
)

(define-read-only (get-decimals)
    (ok (var-get token-decimals))
)

(define-read-only (get-balance (account principal))
    (ok (ft-get-balance governance-token account))
)

(define-read-only (get-total-supply)
    (ok (ft-get-supply governance-token))
)

(define-read-only (get-token-uri)
    (ok none)
)

;; Transfer function
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
    (begin
        (asserts! (is-eq tx-sender sender) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        
        (try! (ft-transfer? governance-token amount sender recipient))
        
        (match memo to-print (print to-print) 0x)
        (ok true)
    )
)

;; Mint tokens (admin only)
(define-public (mint (amount uint) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        
        (try! (ft-mint? governance-token amount recipient))
        (var-set total-supply (+ (var-get total-supply) amount))
        
        (ok true)
    )
)

;; Burn tokens
(define-public (burn (amount uint))
    (begin
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (>= (ft-get-balance governance-token tx-sender) amount) ERR_INSUFFICIENT_FUNDS)
        
        (try! (ft-burn? governance-token amount tx-sender))
        (var-set total-supply (- (var-get total-supply) amount))
        
        (ok true)
    )
)

;; Set new admin (current admin only)
(define-public (set-admin (new-admin principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
        (var-set contract-admin new-admin)
        (ok true)
    )
)

;; Get admin
(define-read-only (get-admin)
    (var-get contract-admin)
)

;; Initial token distribution (one-time setup)
(define-public (initialize-distribution (initial-recipients (list 10 principal)) (amounts (list 10 uint)))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (len initial-recipients) (len amounts)) ERR_INVALID_AMOUNT)
        
        ;; This would require implementing a fold function in a real deployment
        ;; For simplicity, we'll provide a single mint function
        (ok true)
    )
)

;; Community rewards pool minting
(define-public (mint-community-rewards (amount uint))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        
        ;; Mint to contract for community distribution
        (try! (ft-mint? governance-token amount (as-contract tx-sender)))
        (var-set total-supply (+ (var-get total-supply) amount))
        
        (ok true)
    )
)

;; Distribute community rewards (called by DAO governance)
(define-public (distribute-reward (recipient principal) (amount uint))
    (begin
        ;; In v2, this would check if tx-sender is the DAO governance contract
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (>= (ft-get-balance governance-token (as-contract tx-sender)) amount) ERR_INSUFFICIENT_FUNDS)
        
        (try! (as-contract (ft-transfer? governance-token amount tx-sender recipient)))
        
        (ok true)
    )
)