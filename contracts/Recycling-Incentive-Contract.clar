(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-invalid-material (err u105))
(define-constant err-minimum-threshold (err u106))

(define-data-var contract-active bool true)
(define-data-var total-recycled uint u0)
(define-data-var total-rewards-issued uint u0)
(define-data-var minimum-recycling-amount uint u10)

(define-map user-balances
    principal
    uint
)
(define-map user-total-recycled
    principal
    uint
)
(define-map recycling-sessions
    {
        user: principal,
        session-id: uint,
    }
    {
        material-type: (string-ascii 20),
        amount: uint,
        reward-points: uint,
        timestamp: uint,
        verified: bool,
    }
)

(define-map material-rates
    (string-ascii 20)
    uint
)
(define-map user-session-counter
    principal
    uint
)
(define-map verified-recyclers
    principal
    bool
)

(define-data-var next-session-id uint u1)

(define-private (is-contract-owner)
    (is-eq tx-sender contract-owner)
)

(define-private (get-material-rate (material (string-ascii 20)))
    (default-to u0 (map-get? material-rates material))
)

(define-private (calculate-reward-points
        (material (string-ascii 20))
        (amount uint)
    )
    (let ((rate (get-material-rate material)))
        (* amount rate)
    )
)

(define-private (get-user-balance (user principal))
    (default-to u0 (map-get? user-balances user))
)

(define-private (get-user-total-recycled (user principal))
    (default-to u0 (map-get? user-total-recycled user))
)

(define-private (get-user-session-count (user principal))
    (default-to u0 (map-get? user-session-counter user))
)

(define-private (is-verified-recycler (user principal))
    (default-to false (map-get? verified-recyclers user))
)

(define-public (initialize-contract)
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (try! (set-material-rate "plastic" u5))
        (try! (set-material-rate "glass" u8))
        (try! (set-material-rate "metal" u12))
        (try! (set-material-rate "paper" u3))
        (try! (set-material-rate "electronics" u20))
        (try! (set-material-rate "organic" u2))
        (ok true)
    )
)

(define-public (set-material-rate
        (material (string-ascii 20))
        (rate uint)
    )
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (> rate u0) err-invalid-amount)
        (ok (map-set material-rates material rate))
    )
)

(define-public (set-minimum-recycling-amount (amount uint))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (> amount u0) err-invalid-amount)
        (ok (var-set minimum-recycling-amount amount))
    )
)

(define-public (toggle-contract-status)
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (ok (var-set contract-active (not (var-get contract-active))))
    )
)

(define-public (verify-recycler (user principal))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (ok (map-set verified-recyclers user true))
    )
)

(define-public (submit-recycling-session
        (material (string-ascii 20))
        (amount uint)
    )
    (let (
            (session-id (var-get next-session-id))
            (user-session-count (get-user-session-count tx-sender))
            (reward-points (calculate-reward-points material amount))
            (current-balance (get-user-balance tx-sender))
            (current-total (get-user-total-recycled tx-sender))
            (current-timestamp (unwrap! (get-stacks-block-info? time (- stacks-block-height u1))
                err-not-found
            ))
        )
        (asserts! (var-get contract-active) err-owner-only)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (>= amount (var-get minimum-recycling-amount))
            err-minimum-threshold
        )
        (asserts! (> (get-material-rate material) u0) err-invalid-material)

        (map-set recycling-sessions {
            user: tx-sender,
            session-id: session-id,
        } {
            material-type: material,
            amount: amount,
            reward-points: reward-points,
            timestamp: current-timestamp,
            verified: false,
        })

        (map-set user-balances tx-sender (+ current-balance reward-points))
        (map-set user-total-recycled tx-sender (+ current-total amount))
        (map-set user-session-counter tx-sender (+ user-session-count u1))

        (var-set next-session-id (+ session-id u1))
        (var-set total-recycled (+ (var-get total-recycled) amount))
        (var-set total-rewards-issued
            (+ (var-get total-rewards-issued) reward-points)
        )

        (ok session-id)
    )
)

(define-public (verify-session
        (user principal)
        (session-id uint)
    )
    (let (
            (session-data (unwrap!
                (map-get? recycling-sessions {
                    user: user,
                    session-id: session-id,
                })
                err-not-found
            ))
            (bonus-points (if (is-verified-recycler user)
                (/ (get reward-points session-data) u10)
                u0
            ))
            (current-balance (get-user-balance user))
        )
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (not (get verified session-data)) err-already-exists)

        (map-set recycling-sessions {
            user: user,
            session-id: session-id,
        }
            (merge session-data { verified: true })
        )

        (if (> bonus-points u0)
            (begin
                (map-set user-balances user (+ current-balance bonus-points))
                (var-set total-rewards-issued
                    (+ (var-get total-rewards-issued) bonus-points)
                )
            )
            false
        )

        (ok true)
    )
)

(define-public (redeem-points (amount uint))
    (let ((current-balance (get-user-balance tx-sender)))
        (asserts! (var-get contract-active) err-owner-only)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (>= current-balance amount) err-insufficient-balance)

        (map-set user-balances tx-sender (- current-balance amount))
        (ok true)
    )
)

(define-public (transfer-points
        (recipient principal)
        (amount uint)
    )
    (let ((sender-balance (get-user-balance tx-sender)))
        (asserts! (var-get contract-active) err-owner-only)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (>= sender-balance amount) err-insufficient-balance)

        (map-set user-balances tx-sender (- sender-balance amount))
        (map-set user-balances recipient (+ (get-user-balance recipient) amount))
        (ok true)
    )
)

(define-public (bulk-verify-sessions (sessions (list 50 {
    user: principal,
    session-id: uint,
})))
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (ok (map verify-single-session sessions))
    )
)

(define-private (verify-single-session (session {
    user: principal,
    session-id: uint,
}))
    (match (verify-session (get user session) (get session-id session))
        success
        true
        error
        false
    )
)

(define-read-only (get-user-stats (user principal))
    (ok {
        balance: (get-user-balance user),
        total-recycled: (get-user-total-recycled user),
        session-count: (get-user-session-count user),
        verified-recycler: (is-verified-recycler user),
    })
)

(define-read-only (get-session-details
        (user principal)
        (session-id uint)
    )
    (ok (map-get? recycling-sessions {
        user: user,
        session-id: session-id,
    }))
)

(define-read-only (get-contract-stats)
    (ok {
        total-recycled: (var-get total-recycled),
        total-rewards-issued: (var-get total-rewards-issued),
        contract-active: (var-get contract-active),
        minimum-amount: (var-get minimum-recycling-amount),
        next-session-id: (var-get next-session-id),
    })
)

(define-read-only (get-material-reward-rate (material (string-ascii 20)))
    (ok (get-material-rate material))
)

(define-read-only (calculate-potential-reward
        (material (string-ascii 20))
        (amount uint)
    )
    (let (
            (base-reward (calculate-reward-points material amount))
            (bonus-reward (if (is-verified-recycler tx-sender)
                (/ base-reward u10)
                u0
            ))
        )
        (ok (+ base-reward bonus-reward))
    )
)

(define-read-only (get-top-recyclers-data)
    (ok {
        total-active-sessions: (var-get next-session-id),
        global-recycling-rate: (var-get total-recycled),
        reward-distribution: (var-get total-rewards-issued),
    })
)

(define-read-only (is-session-verified
        (user principal)
        (session-id uint)
    )
    (match (map-get? recycling-sessions {
        user: user,
        session-id: session-id,
    })
        session-data (ok (get verified session-data))
        (err err-not-found)
    )
)

(define-read-only (get-recycling-leaderboard-info (user principal))
    (let (
            (user-stats (unwrap-panic (get-user-stats user)))
            (global-stats (unwrap-panic (get-contract-stats)))
        )
        (ok {
            user-contribution: (/ (* (get total-recycled user-stats) u10000)
                (get total-recycled global-stats)
            ),
            user-rank-score: (+ (get balance user-stats) (* (get total-recycled user-stats) u2)),
            efficiency-ratio: (if (> (get session-count user-stats) u0)
                (/ (get total-recycled user-stats) (get session-count user-stats))
                u0
            ),
        })
    )
)
