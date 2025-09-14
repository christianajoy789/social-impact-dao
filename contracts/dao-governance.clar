;; DAO Governance Contract
;; Manages proposal lifecycle, voting, and execution for Social Impact DAO

;; Constants
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u404))
(define-constant ERR_ALREADY_VOTED (err u403))
(define-constant ERR_VOTING_ENDED (err u410))
(define-constant ERR_VOTING_NOT_ENDED (err u411))
(define-constant ERR_INSUFFICIENT_QUORUM (err u412))
(define-constant ERR_PROPOSAL_FAILED (err u413))
(define-constant ERR_INVALID_AMOUNT (err u400))

;; Data Variables
(define-data-var proposal-counter uint u0)
(define-data-var voting-period uint u144) ;; ~24 hours in blocks
(define-data-var quorum-percentage uint u20) ;; 20% quorum required
(define-data-var approval-threshold uint u50) ;; >50% approval needed
(define-data-var total-members uint u0)

;; Proposal Status
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_PASSED u2)
(define-constant STATUS_FAILED u3)
(define-constant STATUS_EXECUTED u4)

;; Maps
(define-map proposals
    { proposal-id: uint }
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        funding-amount: uint,
        recipient: principal,
        start-block: uint,
        end-block: uint,
        yes-votes: uint,
        no-votes: uint,
        status: uint
    }
)

(define-map votes
    { proposal-id: uint, voter: principal }
    { vote: bool, block-height: uint }
)

(define-map members
    { member: principal }
    { joined-block: uint, is-active: bool }
)

;; Register as a DAO member
(define-public (register-member)
    (begin
        (map-set members { member: tx-sender }
            { joined-block: block-height, is-active: true }
        )
        (var-set total-members (+ (var-get total-members) u1))
        (ok true)
    )
)

;; Create a new proposal
(define-public (create-proposal 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (funding-amount uint)
    (recipient principal)
)
    (let ((proposal-id (+ (var-get proposal-counter) u1))
          (end-block (+ block-height (var-get voting-period))))
        
        ;; Check if proposer is a member
        (asserts! (is-some (map-get? members { member: tx-sender })) ERR_UNAUTHORIZED)
        (asserts! (> funding-amount u0) ERR_INVALID_AMOUNT)
        
        ;; Create proposal
        (map-set proposals { proposal-id: proposal-id }
            {
                proposer: tx-sender,
                title: title,
                description: description,
                funding-amount: funding-amount,
                recipient: recipient,
                start-block: block-height,
                end-block: end-block,
                yes-votes: u0,
                no-votes: u0,
                status: STATUS_ACTIVE
            }
        )
        
        (var-set proposal-counter proposal-id)
        (ok proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote (proposal-id uint) (vote-yes bool))
    (let ((proposal-data (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
          (existing-vote (map-get? votes { proposal-id: proposal-id, voter: tx-sender })))
        
        ;; Check if voter is a member
        (asserts! (is-some (map-get? members { member: tx-sender })) ERR_UNAUTHORIZED)
        
        ;; Check if already voted
        (asserts! (is-none existing-vote) ERR_ALREADY_VOTED)
        
        ;; Check if voting is still active
        (asserts! (<= block-height (get end-block proposal-data)) ERR_VOTING_ENDED)
        (asserts! (is-eq (get status proposal-data) STATUS_ACTIVE) ERR_VOTING_ENDED)
        
        ;; Record vote
        (map-set votes { proposal-id: proposal-id, voter: tx-sender }
            { vote: vote-yes, block-height: block-height }
        )
        
        ;; Update vote counts
        (if vote-yes
            (map-set proposals { proposal-id: proposal-id }
                (merge proposal-data
                    { yes-votes: (+ (get yes-votes proposal-data) u1) }
                )
            )
            (map-set proposals { proposal-id: proposal-id }
                (merge proposal-data
                    { no-votes: (+ (get no-votes proposal-data) u1) }
                )
            )
        )
        
        (ok true)
    )
)

;; Finalize proposal (check if passed or failed)
(define-public (finalize-proposal (proposal-id uint))
    (let ((proposal-data (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
          (total-votes (+ (get yes-votes proposal-data) (get no-votes proposal-data)))
          (required-quorum (/ (* (var-get total-members) (var-get quorum-percentage)) u100))
          (approval-votes-needed (/ (* total-votes (var-get approval-threshold)) u100)))
        
        ;; Check if voting period has ended
        (asserts! (> block-height (get end-block proposal-data)) ERR_VOTING_NOT_ENDED)
        (asserts! (is-eq (get status proposal-data) STATUS_ACTIVE) ERR_VOTING_ENDED)
        
        ;; Check quorum
        (asserts! (>= total-votes required-quorum) ERR_INSUFFICIENT_QUORUM)
        
        ;; Determine if proposal passed
        (let ((new-status (if (> (get yes-votes proposal-data) approval-votes-needed)
                             STATUS_PASSED
                             STATUS_FAILED)))
            
            (map-set proposals { proposal-id: proposal-id }
                (merge proposal-data { status: new-status })
            )
            
            (ok (is-eq new-status STATUS_PASSED))
        )
    )
)

;; Execute approved proposal (stub - would interact with treasury)
(define-public (execute-proposal (proposal-id uint))
    (let ((proposal-data (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND)))
        
        ;; Check if proposal passed
        (asserts! (is-eq (get status proposal-data) STATUS_PASSED) ERR_PROPOSAL_FAILED)
        
        ;; Mark as executed
        (map-set proposals { proposal-id: proposal-id }
            (merge proposal-data { status: STATUS_EXECUTED })
        )
        
        ;; In a complete implementation, this would call treasury contract
        ;; (try! (contract-call? .treasury transfer-funds 
        ;;     (get funding-amount proposal-data) 
        ;;     (get recipient proposal-data)))
        
        (ok true)
    )
)

;; Read-only functions
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-member (member principal))
    (map-get? members { member: member })
)

(define-read-only (get-dao-stats)
    {
        total-proposals: (var-get proposal-counter),
        total-members: (var-get total-members),
        voting-period: (var-get voting-period),
        quorum-percentage: (var-get quorum-percentage),
        approval-threshold: (var-get approval-threshold)
    }
)

(define-read-only (is-proposal-active (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal (and 
            (is-eq (get status proposal) STATUS_ACTIVE)
            (<= block-height (get end-block proposal))
        )
        false
    )
)

(define-read-only (get-proposal-results (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal (some {
            yes-votes: (get yes-votes proposal),
            no-votes: (get no-votes proposal),
            total-votes: (+ (get yes-votes proposal) (get no-votes proposal)),
            status: (get status proposal),
            quorum-met: (>= (+ (get yes-votes proposal) (get no-votes proposal))
                           (/ (* (var-get total-members) (var-get quorum-percentage)) u100))
        })
        none
    )
)

;; Admin functions (for parameter updates)
(define-public (update-voting-period (new-period uint))
    (begin
        ;; In a real implementation, this would check for admin role
        (var-set voting-period new-period)
        (ok true)
    )
)

(define-public (update-quorum (new-quorum uint))
    (begin
        ;; In a real implementation, this would check for admin role
        (asserts! (<= new-quorum u100) ERR_INVALID_AMOUNT)
        (var-set quorum-percentage new-quorum)
        (ok true)
    )
)