(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-invalid-material (err u105))
(define-constant err-minimum-threshold (err u106))
(define-constant err-milestone-not-found (err u107))
(define-constant err-milestone-already-achieved (err u108))
(define-constant err-goal-not-found (err u2000))
(define-constant err-goal-invalid (err u2001))
(define-constant err-goal-already-reached (err u2002))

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

(define-map milestone-thresholds
    uint
    {
        name: (string-ascii 30),
        recycling-amount: uint,
        reward-multiplier: uint,
        bonus-points: uint,
    }
)

(define-map user-achievements
    {
        user: principal,
        milestone-id: uint,
    }
    {
        achieved-at: uint,
        points-earned: uint,
    }
)

(define-map user-milestone-progress
    principal
    {
        highest-achieved: uint,
        total-milestones: uint,
        multiplier-active: bool,
    }
)

(define-map user-goals
    principal
    {
        target-total: uint,
        start-total: uint,
        created-at: uint,
        reached: bool,
        reached-at: uint,
    }
)

(define-data-var next-session-id uint u1)
(define-data-var next-milestone-id uint u1)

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

(define-private (calculate-reward-with-multiplier
        (material (string-ascii 20))
        (amount uint)
        (user principal)
    )
    (let (
            (base-reward (calculate-reward-points material amount))
            (multiplier (get-active-multiplier user))
        )
        (/ (* base-reward multiplier) u100)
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

(define-private (get-user-milestone-progress (user principal))
    (default-to {
        highest-achieved: u0,
        total-milestones: u0,
        multiplier-active: false,
    }
        (map-get? user-milestone-progress user)
    )
)

(define-private (has-achieved-milestone
        (user principal)
        (milestone-id uint)
    )
    (is-some (map-get? user-achievements {
        user: user,
        milestone-id: milestone-id,
    }))
)

(define-private (get-active-multiplier (user principal))
    (let ((progress (get-user-milestone-progress user)))
        (if (get multiplier-active progress)
            (match (map-get? milestone-thresholds (get highest-achieved progress))
                milestone-data (get reward-multiplier milestone-data)
                u100
            )
            u100
        )
    )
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
        (try! (set-milestone "Eco Starter" u100 u110 u50))
        (try! (set-milestone "Green Warrior" u500 u125 u200))
        (try! (set-milestone "Recycling Champion" u1000 u150 u500))
        (try! (set-milestone "Earth Guardian" u2500 u200 u1500))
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

(define-public (set-milestone
        (name (string-ascii 30))
        (recycling-amount uint)
        (reward-multiplier uint)
        (bonus-points uint)
    )
    (let ((milestone-id (var-get next-milestone-id)))
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (> recycling-amount u0) err-invalid-amount)
        (asserts! (> reward-multiplier u0) err-invalid-amount)
        (map-set milestone-thresholds milestone-id {
            name: name,
            recycling-amount: recycling-amount,
            reward-multiplier: reward-multiplier,
            bonus-points: bonus-points,
        })
        (var-set next-milestone-id (+ milestone-id u1))
        (ok milestone-id)
    )
)

(define-public (check-user-milestones)
    (begin
        (asserts! (var-get contract-active) err-owner-only)
        (ok true)
    )
)

(define-private (check-milestone-achievements
        (user principal)
        (recycling-total uint)
        (timestamp uint)
    )
    (let (
            (progress (get-user-milestone-progress user))
            (current-balance (get-user-balance user))
        )
        (check-single-milestone user u1 recycling-total timestamp current-balance)
        (check-single-milestone user u2 recycling-total timestamp current-balance)
        (check-single-milestone user u3 recycling-total timestamp current-balance)
        (check-single-milestone user u4 recycling-total timestamp current-balance)
        (ok true)
    )
)

(define-private (check-single-milestone
        (user principal)
        (milestone-id uint)
        (recycling-total uint)
        (timestamp uint)
        (current-balance uint)
    )
    (match (map-get? milestone-thresholds milestone-id)
        milestone-data (if (and
                (>= recycling-total (get recycling-amount milestone-data))
                (not (has-achieved-milestone user milestone-id))
            )
            (let (
                    (bonus-points (get bonus-points milestone-data))
                    (progress (get-user-milestone-progress user))
                )
                (map-set user-achievements {
                    user: user,
                    milestone-id: milestone-id,
                } {
                    achieved-at: timestamp,
                    points-earned: bonus-points,
                })
                (map-set user-balances user (+ current-balance bonus-points))
                (map-set user-milestone-progress user {
                    highest-achieved: (if (> milestone-id (get highest-achieved progress))
                        milestone-id
                        (get highest-achieved progress)
                    ),
                    total-milestones: (+ (get total-milestones progress) u1),
                    multiplier-active: true,
                })
                (var-set total-rewards-issued
                    (+ (var-get total-rewards-issued) bonus-points)
                )
                true
            )
            true
        )
        true
    )
)

(define-public (submit-recycling-session
        (material (string-ascii 20))
        (amount uint)
    )
    (let (
            (session-id (var-get next-session-id))
            (user-session-count (get-user-session-count tx-sender))
            (reward-points (calculate-reward-with-multiplier material amount tx-sender))
            (current-balance (get-user-balance tx-sender))
            (current-total (get-user-total-recycled tx-sender))
            (new-total (+ current-total amount))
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
        (map-set user-total-recycled tx-sender new-total)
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

(define-read-only (get-milestone-details (milestone-id uint))
    (ok (map-get? milestone-thresholds milestone-id))
)

(define-read-only (get-user-achievement
        (user principal)
        (milestone-id uint)
    )
    (ok (map-get? user-achievements {
        user: user,
        milestone-id: milestone-id,
    }))
)

(define-read-only (get-user-milestone-status (user principal))
    (let (
            (progress (get-user-milestone-progress user))
            (user-stats (unwrap-panic (get-user-stats user)))
            (user-recycled-total (get total-recycled user-stats))
        )
        (ok {
            progress: progress,
            current-multiplier: (get-active-multiplier user),
            next-milestone: (get-next-milestone-target user user-recycled-total),
            achievements-unlocked: (list
                (has-achieved-milestone user u1)
                (has-achieved-milestone user u2)
                (has-achieved-milestone user u3)
                (has-achieved-milestone user u4)
            ),
        })
    )
)

(define-private (get-next-milestone-target
        (user principal)
        (current-total uint)
    )
    (if (< current-total u100)
        (some {
            id: u1,
            target: u100,
            name: "Eco Starter",
        })
        (if (< current-total u500)
            (some {
                id: u2,
                target: u500,
                name: "Green Warrior",
            })
            (if (< current-total u1000)
                (some {
                    id: u3,
                    target: u1000,
                    name: "Recycling Champion",
                })
                (if (< current-total u2500)
                    (some {
                        id: u4,
                        target: u2500,
                        name: "Earth Guardian",
                    })
                    none
                )
            )
        )
    )
)

(define-public (set-recycling-goal (target-total uint))
    (let (
            (current-total (get-user-total-recycled tx-sender))
            (timestamp (unwrap! (get-stacks-block-info? time (- stacks-block-height u1))
                err-not-found
            ))
        )
        (asserts! (var-get contract-active) err-owner-only)
        (asserts! (> target-total current-total) err-goal-invalid)
        (map-set user-goals tx-sender {
            target-total: target-total,
            start-total: current-total,
            created-at: timestamp,
            reached: false,
            reached-at: u0,
        })
        (ok true)
    )
)

(define-public (evaluate-recycling-goal)
    (match (map-get? user-goals tx-sender)
        goal (let (
                (target (get target-total goal))
                (start-total (get start-total goal))
                (created-at (get created-at goal))
                (current-total (get-user-total-recycled tx-sender))
                (reached-flag (get reached goal))
                (stored-reached-at (get reached-at goal))
                (is-reached (>= current-total target))
                (timestamp (unwrap! (get-stacks-block-info? time (- stacks-block-height u1))
                    err-not-found
                ))
            )
            (if (and is-reached (not reached-flag))
                (begin
                    (map-set user-goals tx-sender {
                        target-total: target,
                        start-total: start-total,
                        created-at: created-at,
                        reached: true,
                        reached-at: timestamp,
                    })
                    (ok {
                        target-total: target,
                        current-total: current-total,
                        reached: true,
                        reached-at: timestamp,
                    })
                )
                (ok {
                    target-total: target,
                    current-total: current-total,
                    reached: reached-flag,
                    reached-at: stored-reached-at,
                })
            )
        )
        err-goal-not-found
    )
)

(define-read-only (get-recycling-goal (user principal))
    (ok (map-get? user-goals user))
)

(define-read-only (get-recycling-goal-progress (user principal))
    (match (map-get? user-goals user)
        goal (let (
                (target (get target-total goal))
                (current-total (get-user-total-recycled user))
                (remaining (if (> target current-total)
                    (- target current-total)
                    u0
                ))
            )
            (ok (some {
                target-total: target,
                current-total: current-total,
                remaining: remaining,
            }))
        )
        (ok none)
    )
)

;; --------------------------------
;; Streaks/Consistency Reward Module (Clarity v3)
;; --------------------------------

(define-constant BLOCKS-PER-DAY u10)
(define-constant ERR-STREAK-ALREADY-RECORDED (err u4001))
(define-constant ERR-STREAK-ALREADY-CLAIMED (err u4002))
(define-constant ERR-STREAK-NON-ELIGIBLE (err u4003))

(define-map user-streaks
    principal
    {
        last-day: uint,
        current-streak: uint,
        best-streak: uint,
        total-days: uint,
    }
)

(define-map streak-claims
    principal
    { last-claimed-day: uint }
)

(define-read-only (current-day-index)
    (if (> stacks-block-height u0)
        (/ (- stacks-block-height u1) BLOCKS-PER-DAY)
        u0
    )
)

(define-read-only (get-streak (user principal))
    (map-get? user-streaks user)
)

(define-read-only (compute-streak-bonus (streak uint))
    (if (<= streak u2)
        u1
        (if (<= streak u6)
            u3
            (if (<= streak u13)
                u7
                (if (<= streak u29)
                    u15
                    u50
                )
            )
        )
    )
)

(define-public (record-streak)
    (let ((today (current-day-index)))
        (asserts! (var-get contract-active) err-owner-only)
        (match (map-get? user-streaks tx-sender)
            streak (let (
                    (last (get last-day streak))
                    (cur (get current-streak streak))
                    (best (get best-streak streak))
                    (total (get total-days streak))
                    (delta (- today last))
                )
                (asserts! (not (is-eq delta u0)) ERR-STREAK-ALREADY-RECORDED)
                (let (
                        (new-cur (if (is-eq delta u1)
                            (+ cur u1)
                            u1
                        ))
                        (new-best (if (> new-cur best)
                            new-cur
                            best
                        ))
                        (new-total (+ total u1))
                    )
                    (map-set user-streaks tx-sender {
                        last-day: today,
                        current-streak: new-cur,
                        best-streak: new-best,
                        total-days: new-total,
                    })
                    (ok {
                        day: today,
                        current-streak: new-cur,
                        best-streak: new-best,
                        total-days: new-total,
                    })
                )
            )
            (begin
                (map-set user-streaks tx-sender {
                    last-day: today,
                    current-streak: u1,
                    best-streak: u1,
                    total-days: u1,
                })
                (ok {
                    day: today,
                    current-streak: u1,
                    best-streak: u1,
                    total-days: u1,
                })
            )
        )
    )
)

(define-public (claim-streak-bonus)
    (let ((today (current-day-index)))
        (asserts! (var-get contract-active) err-owner-only)
        (match (map-get? user-streaks tx-sender)
            streak (let (
                    (claim-data (map-get? streak-claims tx-sender))
                    (last-claimed (match claim-data
                        data (get last-claimed-day data)
                        u4294967295
                    ))
                    (streak-len (get current-streak streak))
                    (current-balance (get-user-balance tx-sender))
                )
                (asserts! (not (is-eq last-claimed today))
                    ERR-STREAK-ALREADY-CLAIMED
                )
                (let ((amount (compute-streak-bonus streak-len)))
                    (asserts! (> amount u0) ERR-STREAK-NON-ELIGIBLE)
                    (map-set user-balances tx-sender (+ current-balance amount))
                    (map-set streak-claims tx-sender { last-claimed-day: today })
                    (var-set total-rewards-issued
                        (+ (var-get total-rewards-issued) amount)
                    )
                    (ok amount)
                )
            )
            ERR-STREAK-NON-ELIGIBLE
        )
    )
)

(define-read-only (get-streak-stats (user principal))
    (let (
            (streak-data (get-streak user))
            (claim-data (map-get? streak-claims user))
        )
        (ok {
            streak: streak-data,
            last-claimed-day: (match claim-data
                data (get last-claimed-day data)
                u0
            ),
            current-day: (current-day-index),
            potential-bonus: (match streak-data
                data (compute-streak-bonus (get current-streak data))
                u0
            ),
        })
    )
)

(define-constant err-item-not-found (err u3001))
(define-constant err-insufficient-inventory (err u3002))
(define-constant err-invalid-quantity (err u3003))

(define-data-var next-reward-item-id uint u1)
(define-data-var next-redemption-id uint u1)

(define-map reward-items
    uint
    {
        name: (string-ascii 40),
        cost: uint,
        inventory: uint,
    }
)

(define-map user-redemptions
    {
        user: principal,
        redemption-id: uint,
    }
    {
        item-id: uint,
        quantity: uint,
        total-cost: uint,
        timestamp: uint,
    }
)

(define-public (create-reward-item
        (name (string-ascii 40))
        (cost uint)
        (inventory uint)
    )
    (let ((id (var-get next-reward-item-id)))
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (> cost u0) err-invalid-amount)
        (map-set reward-items id {
            name: name,
            cost: cost,
            inventory: inventory,
        })
        (var-set next-reward-item-id (+ id u1))
        (ok id)
    )
)

(define-public (update-reward-item
        (item-id uint)
        (cost uint)
        (inventory uint)
    )
    (begin
        (asserts! (is-contract-owner) err-owner-only)
        (asserts! (> cost u0) err-invalid-amount)
        (match (map-get? reward-items item-id)
            item (begin
                (map-set reward-items item-id {
                    name: (get name item),
                    cost: cost,
                    inventory: inventory,
                })
                (ok true)
            )
            err-item-not-found
        )
    )
)

(define-public (redeem-reward-item
        (item-id uint)
        (quantity uint)
    )
    (let ((q quantity))
        (asserts! (var-get contract-active) err-owner-only)
        (asserts! (> q u0) err-invalid-quantity)
        (match (map-get? reward-items item-id)
            item (let (
                    (cost (get cost item))
                    (stock (get inventory item))
                    (total (* cost q))
                    (balance (get-user-balance tx-sender))
                    (rid (var-get next-redemption-id))
                    (timestamp (unwrap!
                        (get-stacks-block-info? time (- stacks-block-height u1))
                        err-not-found
                    ))
                )
                (asserts! (>= stock q) err-insufficient-inventory)
                (asserts! (>= balance total) err-insufficient-balance)
                (map-set reward-items item-id {
                    name: (get name item),
                    cost: cost,
                    inventory: (- stock q),
                })
                (map-set user-balances tx-sender (- balance total))
                (map-set user-redemptions {
                    user: tx-sender,
                    redemption-id: rid,
                } {
                    item-id: item-id,
                    quantity: q,
                    total-cost: total,
                    timestamp: timestamp,
                })
                (var-set next-redemption-id (+ rid u1))
                (ok rid)
            )
            err-item-not-found
        )
    )
)

(define-read-only (get-reward-item (item-id uint))
    (ok (map-get? reward-items item-id))
)

(define-read-only (get-redemption-details
        (user principal)
        (redemption-id uint)
    )
    (ok (map-get? user-redemptions {
        user: user,
        redemption-id: redemption-id,
    }))
)

(define-read-only (get-catalog-stats)
    (ok {
        next-item-id: (var-get next-reward-item-id),
        next-redemption-id: (var-get next-redemption-id),
    })
)
