;; title: offset-insurance
;; version: 1.0.0
;; summary: Insurance coverage for carbon credit delivery and project performance risks
;; description: This contract provides insurance policies for carbon credit projects,
;;              covering delivery risks and project performance failures.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-premium (err u103))
(define-constant err-policy-expired (err u104))
(define-constant err-policy-not-active (err u105))
(define-constant err-claim-too-high (err u106))
(define-constant err-unauthorized (err u107))
(define-constant err-invalid-amount (err u108))
(define-constant err-claim-already-filed (err u109))
(define-constant err-claim-not-pending (err u110))

;; Policy status constants
(define-constant status-active u1)
(define-constant status-expired u2)
(define-constant status-claimed u3)
(define-constant status-cancelled u4)

;; Claim status constants
(define-constant claim-pending u1)
(define-constant claim-approved u2)
(define-constant claim-rejected u3)

;; data vars
;;
(define-data-var policy-counter uint u0)
(define-data-var claim-counter uint u0)
(define-data-var total-premium-collected uint u0)
(define-data-var total-claims-paid uint u0)

;; data maps
;;

;; Policy information map
(define-map policies
    { policy-id: uint }
    {
        insured: principal,
        project-name: (string-ascii 100),
        coverage-amount: uint,
        premium-paid: uint,
        start-block: uint,
        end-block: uint,
        carbon-credits-expected: uint,
        status: uint
    }
)

;; Claims map
(define-map claims
    { claim-id: uint }
    {
        policy-id: uint,
        claimant: principal,
        claim-amount: uint,
        reason: (string-ascii 200),
        filed-at-block: uint,
        status: uint,
        approved-amount: uint
    }
)

;; Map to track if a policy has an active claim
(define-map policy-claims
    { policy-id: uint }
    { claim-id: uint }
)

;; public functions
;;

;; Create a new insurance policy
(define-public (create-policy
    (project-name (string-ascii 100))
    (coverage-amount uint)
    (duration-blocks uint)
    (carbon-credits-expected uint))
    (let
        (
            (policy-id (+ (var-get policy-counter) u1))
            (premium (calculate-premium coverage-amount duration-blocks))
        )
        ;; Validate inputs
        (asserts! (> coverage-amount u0) err-invalid-amount)
        (asserts! (> duration-blocks u0) err-invalid-amount)
        (asserts! (> carbon-credits-expected u0) err-invalid-amount)

        ;; Transfer premium from sender to contract
        (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))

        ;; Create the policy
        (map-set policies
            { policy-id: policy-id }
            {
                insured: tx-sender,
                project-name: project-name,
                coverage-amount: coverage-amount,
                premium-paid: premium,
                start-block: stacks-block-height,
                end-block: (+ stacks-block-height duration-blocks),
                carbon-credits-expected: carbon-credits-expected,
                status: status-active
            }
        )

        ;; Update counters
        (var-set policy-counter policy-id)
        (var-set total-premium-collected (+ (var-get total-premium-collected) premium))

        (ok policy-id)
    )
)

;; File a claim on a policy
(define-public (file-claim
    (policy-id uint)
    (claim-amount uint)
    (reason (string-ascii 200)))
    (let
        (
            (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
            (claim-id (+ (var-get claim-counter) u1))
        )
        ;; Validate claim
        (asserts! (is-eq (get insured policy) tx-sender) err-unauthorized)
        (asserts! (is-eq (get status policy) status-active) err-policy-not-active)
        (asserts! (<= claim-amount (get coverage-amount policy)) err-claim-too-high)
        (asserts! (is-none (map-get? policy-claims { policy-id: policy-id })) err-claim-already-filed)
        (asserts! (> claim-amount u0) err-invalid-amount)

        ;; Create the claim
        (map-set claims
            { claim-id: claim-id }
            {
                policy-id: policy-id,
                claimant: tx-sender,
                claim-amount: claim-amount,
                reason: reason,
                filed-at-block: stacks-block-height,
                status: claim-pending,
                approved-amount: u0
            }
        )

        ;; Link claim to policy
        (map-set policy-claims { policy-id: policy-id } { claim-id: claim-id })

        ;; Update claim counter
        (var-set claim-counter claim-id)

        (ok claim-id)
    )
)

;; Approve a claim (owner only)
(define-public (approve-claim (claim-id uint) (approved-amount uint))
    (let
        (
            (claim (unwrap! (map-get? claims { claim-id: claim-id }) err-not-found))
            (policy-id (get policy-id claim))
            (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
        )
        ;; Only contract owner can approve claims
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status claim) claim-pending) err-claim-not-pending)
        (asserts! (<= approved-amount (get claim-amount claim)) err-claim-too-high)
        (asserts! (<= approved-amount (get coverage-amount policy)) err-claim-too-high)

        ;; Update claim status
        (map-set claims
            { claim-id: claim-id }
            (merge claim {
                status: claim-approved,
                approved-amount: approved-amount
            })
        )

        ;; Update policy status
        (map-set policies
            { policy-id: policy-id }
            (merge policy { status: status-claimed })
        )

        ;; Transfer approved amount to claimant
        (if (> approved-amount u0)
            (begin
                (try! (as-contract (stx-transfer? approved-amount tx-sender (get claimant claim))))
                (var-set total-claims-paid (+ (var-get total-claims-paid) approved-amount))
            )
            true
        )

        (ok true)
    )
)

;; Reject a claim (owner only)
(define-public (reject-claim (claim-id uint))
    (let
        (
            (claim (unwrap! (map-get? claims { claim-id: claim-id }) err-not-found))
        )
        ;; Only contract owner can reject claims
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status claim) claim-pending) err-claim-not-pending)

        ;; Update claim status
        (map-set claims
            { claim-id: claim-id }
            (merge claim { status: claim-rejected })
        )

        (ok true)
    )
)

;; Cancel a policy (insured only, before expiration)
(define-public (cancel-policy (policy-id uint))
    (let
        (
            (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
        )
        ;; Only insured can cancel
        (asserts! (is-eq tx-sender (get insured policy)) err-unauthorized)
        (asserts! (is-eq (get status policy) status-active) err-policy-not-active)
        (asserts! (< stacks-block-height (get end-block policy)) err-policy-expired)

        ;; Update policy status
        (map-set policies
            { policy-id: policy-id }
            (merge policy { status: status-cancelled })
        )

        (ok true)
    )
)

;; Mark expired policies (can be called by anyone)
(define-public (mark-policy-expired (policy-id uint))
    (let
        (
            (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-not-found))
        )
        ;; Check if policy is expired
        (asserts! (is-eq (get status policy) status-active) err-policy-not-active)
        (asserts! (>= stacks-block-height (get end-block policy)) err-policy-not-active)

        ;; Update policy status
        (map-set policies
            { policy-id: policy-id }
            (merge policy { status: status-expired })
        )

        (ok true)
    )
)

;; read only functions
;;

;; Calculate premium based on coverage amount and duration
(define-read-only (calculate-premium (coverage-amount uint) (duration-blocks uint))
    ;; Simple premium calculation: 5% of coverage amount + 0.001% per block
    (+
        (/ (* coverage-amount u5) u100)
        (/ (* coverage-amount duration-blocks) u100000)
    )
)

;; Get policy details
(define-read-only (get-policy (policy-id uint))
    (map-get? policies { policy-id: policy-id })
)

;; Get claim details
(define-read-only (get-claim (claim-id uint))
    (map-get? claims { claim-id: claim-id })
)

;; Get claim for a specific policy
(define-read-only (get-policy-claim (policy-id uint))
    (match (map-get? policy-claims { policy-id: policy-id })
        claim-info (map-get? claims { claim-id: (get claim-id claim-info) })
        none
    )
)

;; Get total policies created
(define-read-only (get-total-policies)
    (ok (var-get policy-counter))
)

;; Get total claims filed
(define-read-only (get-total-claims)
    (ok (var-get claim-counter))
)

;; Get total premium collected
(define-read-only (get-total-premium-collected)
    (ok (var-get total-premium-collected))
)

;; Get total claims paid
(define-read-only (get-total-claims-paid)
    (ok (var-get total-claims-paid))
)

;; Check if policy is active
(define-read-only (is-policy-active (policy-id uint))
    (match (map-get? policies { policy-id: policy-id })
        policy (ok (and
            (is-eq (get status policy) status-active)
            (< stacks-block-height (get end-block policy))
        ))
        err-not-found
    )
)

;; Get contract balance
(define-read-only (get-contract-balance)
    (ok (stx-get-balance (as-contract tx-sender)))
)

;; private functions
;;
