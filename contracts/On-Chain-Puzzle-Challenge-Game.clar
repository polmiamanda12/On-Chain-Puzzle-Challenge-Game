(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u1))
(define-constant ERR_PUZZLE_NOT_FOUND (err u2))
(define-constant ERR_INVALID_SOLUTION (err u3))
(define-constant ERR_STAGE_LOCKED (err u4))
(define-constant ERR_ALREADY_SOLVED (err u5))
(define-constant ERR_INSUFFICIENT_FUNDS (err u6))
(define-constant ERR_NO_REWARDS (err u7))

(define-data-var total-stages uint u5)
(define-data-var entry-fee uint u1000000)
(define-data-var reward-pool uint u0)

(define-map puzzles 
  uint 
  {
    solution-hash: (buff 32),
    reward: uint,
    unlocked: bool
  }
)

(define-map player-progress 
  principal 
  {
    current-stage: uint,
    total-rewards: uint,
    completed-stages: (list 10 uint)
  }
)

(define-map stage-solutions
  {player: principal, stage: uint}
  {solved-at: uint, solution: (buff 32)}
)

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (get-puzzle-hash (stage uint))
  (get solution-hash (map-get? puzzles stage))
)

(define-private (is-stage-unlocked (stage uint))
  (default-to false (get unlocked (map-get? puzzles stage)))
)

(define-private (has-solved-stage (player principal) (stage uint))
  (is-some (map-get? stage-solutions {player: player, stage: stage}))
)

(define-private (can-access-stage (player principal) (stage uint))
  (if (is-eq stage u1)
    true
    (has-solved-stage player (- stage u1))
  )
)

(define-private (verify-solution (stage uint) (solution (buff 32)))
  (let (
    (expected-hash (unwrap! (get-puzzle-hash stage) false))
  )
    (is-eq (sha256 solution) expected-hash)
  )
)

(define-private (add-to-completed-stages (current-list (list 10 uint)) (new-stage uint))
  (unwrap-panic (as-max-len? (append current-list new-stage) u10))
)

(define-public (initialize-puzzles)
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (map-set puzzles u1 {
      solution-hash: 0x2cf24dba4f21d4288094c68d2c6d2d99b2c2f9d8f8c1c1e5e8f8c1e5e8f8c1e5,
      reward: u5000000,
      unlocked: true
    })
    (map-set puzzles u2 {
      solution-hash: 0x3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c,
      reward: u10000000,
      unlocked: true
    })
    (map-set puzzles u3 {
      solution-hash: 0x4f53cda18c2baa0c0354bb5f9a3ecbe5ed12ab4d8e11ba873c2f11161202b945,
      reward: u15000000,
      unlocked: true
    })
    (map-set puzzles u4 {
      solution-hash: 0x6b1a1b7e9f1b7e9f1b7e9f1b7e9f1b7e9f1b7e9f1b7e9f1b7e9f1b7e9f1b7e9f,
      reward: u25000000,
      unlocked: true
    })
    (map-set puzzles u5 {
      solution-hash: 0x8d5e1b7e9f1b7e9f1b7e9f1b7e9f1b7e9f1b7e9f1b7e9f1b7e9f1b7e9f1b7e9f,
      reward: u50000000,
      unlocked: true
    })
    (ok true)
  )
)

(define-public (register-player)
  (let (
    (fee (var-get entry-fee))
  )
    (try! (stx-transfer? fee tx-sender (as-contract tx-sender)))
    (var-set reward-pool (+ (var-get reward-pool) fee))
    (map-set player-progress tx-sender {
      current-stage: u1,
      total-rewards: u0,
      completed-stages: (list)
    })
    (ok true)
  )
)

(define-public (solve-puzzle (stage uint) (solution (buff 32)))
  (let (
    (player tx-sender)
    (puzzle (unwrap! (map-get? puzzles stage) ERR_PUZZLE_NOT_FOUND))
    (player-data (unwrap! (map-get? player-progress player) ERR_NOT_AUTHORIZED))
  )
    (asserts! (is-stage-unlocked stage) ERR_STAGE_LOCKED)
    (asserts! (can-access-stage player stage) ERR_STAGE_LOCKED)
    (asserts! (not (has-solved-stage player stage)) ERR_ALREADY_SOLVED)
    (asserts! (verify-solution stage solution) ERR_INVALID_SOLUTION)
    
    (map-set stage-solutions 
      {player: player, stage: stage}
      {solved-at: stacks-block-height, solution: solution}
    )
    
    (map-set player-progress player {
      current-stage: (+ stage u1),
      total-rewards: (+ (get total-rewards player-data) (get reward puzzle)),
      completed-stages: (add-to-completed-stages (get completed-stages player-data) stage)
    })
    
    (try! (as-contract (stx-transfer? (get reward puzzle) tx-sender player)))
    (ok stage)
  )
)

(define-public (claim-final-reward)
  (let (
    (player tx-sender)
    (player-data (unwrap! (map-get? player-progress player) ERR_NOT_AUTHORIZED))
    (completed-count (len (get completed-stages player-data)))
    (total-stages-count (var-get total-stages))
  )
    (asserts! (is-eq completed-count total-stages-count) ERR_NO_REWARDS)
    (let (
      (final-bonus (/ (var-get reward-pool) u2))
    )
      (asserts! (> final-bonus u0) ERR_INSUFFICIENT_FUNDS)
      (try! (as-contract (stx-transfer? final-bonus tx-sender player)))
      (var-set reward-pool (- (var-get reward-pool) final-bonus))
      (ok final-bonus)
    )
  )
)

(define-read-only (get-puzzle-info (stage uint))
  (map-get? puzzles stage)
)

(define-read-only (get-player-progress (player principal))
  (map-get? player-progress player)
)

(define-read-only (get-stage-solution (player principal) (stage uint))
  (map-get? stage-solutions {player: player, stage: stage})
)

(define-read-only (get-contract-stats)
  {
    total-stages: (var-get total-stages),
    entry-fee: (var-get entry-fee),
    reward-pool: (var-get reward-pool),
    current-block: stacks-block-height
  }
)

(define-read-only (get-leaderboard)
  (ok "Leaderboard functionality would require additional indexing")
)

(define-public (update-entry-fee (new-fee uint))
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (var-set entry-fee new-fee)
    (ok true)
  )
)

(define-public (emergency-withdraw)
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (let (
      (balance (var-get reward-pool))
    )
      (var-set reward-pool u0)
      (try! (as-contract (stx-transfer? balance tx-sender CONTRACT_OWNER)))
      (ok balance)
    )
  )
)
