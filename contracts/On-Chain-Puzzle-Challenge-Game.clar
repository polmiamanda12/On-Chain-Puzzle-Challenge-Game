(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u1))
(define-constant ERR_PUZZLE_NOT_FOUND (err u2))
(define-constant ERR_INVALID_SOLUTION (err u3))
(define-constant ERR_STAGE_LOCKED (err u4))
(define-constant ERR_ALREADY_SOLVED (err u5))
(define-constant ERR_INSUFFICIENT_FUNDS (err u6))
(define-constant ERR_NO_REWARDS (err u7))

(define-constant SPEED_BONUS_MULTIPLIER u2)
(define-constant ERR_PUZZLE_NOT_STARTED (err u8))

(define-constant ERR_HINT_NOT_FOUND (err u9))
(define-constant ERR_HINT_ALREADY_PURCHASED (err u10))
(define-constant ERR_HINT_NOT_PURCHASED (err u11))
(define-constant ERR_HINT_INSUFFICIENT_PAYMENT (err u12))


(define-constant ERR_BADGE_ALREADY_EARNED (err u13))
(define-constant ERR_INVALID_BADGE_TIER (err u14))

(define-constant ERR_STREAK_BROKEN (err u15))
(define-constant BLOCKS_PER_DAY u144)

(define-data-var hint-revenue uint u0)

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

(define-map puzzle-time-thresholds
  uint
  {
    fast-time: uint,
    medium-time: uint,
    bonus-percentage: uint
  }
)

(define-map player-puzzle-start-times
  {player: principal, stage: uint}
  {started-at: uint}
)

(define-private (get-speed-bonus (stage uint) (completion-time uint))
  (let (
    (thresholds (map-get? puzzle-time-thresholds stage))
  )
    (match thresholds
      threshold-data (let (
        (fast-time (get fast-time threshold-data))
        (medium-time (get medium-time threshold-data))
        (bonus-pct (get bonus-percentage threshold-data))
      )
        (if (<= completion-time fast-time)
          (* bonus-pct u3)
          (if (<= completion-time medium-time)
            (* bonus-pct u2)
            bonus-pct
          )
        )
      )
      u0
    )
  )
)

(define-public (start-puzzle-timer (stage uint))
  (let (
    (player tx-sender)
  )
    (asserts! (can-access-stage player stage) ERR_STAGE_LOCKED)
    (asserts! (not (has-solved-stage player stage)) ERR_ALREADY_SOLVED)
    (map-set player-puzzle-start-times
      {player: player, stage: stage}
      {started-at: stacks-block-height}
    )
    (ok true)
  )
)

(define-public (solve-puzzle-with-time-bonus (stage uint) (solution (buff 32)))
  (let (
    (player tx-sender)
    (puzzle (unwrap! (map-get? puzzles stage) ERR_PUZZLE_NOT_FOUND))
    (player-data (unwrap! (map-get? player-progress player) ERR_NOT_AUTHORIZED))
    (start-time-data (unwrap! (map-get? player-puzzle-start-times {player: player, stage: stage}) ERR_PUZZLE_NOT_STARTED))
    (completion-time (- stacks-block-height (get started-at start-time-data)))
    (base-reward (get reward puzzle))
    (speed-bonus-pct (get-speed-bonus stage completion-time))
    (speed-bonus (/ (* base-reward speed-bonus-pct) u100))
    (total-reward (+ base-reward speed-bonus))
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
      total-rewards: (+ (get total-rewards player-data) total-reward),
      completed-stages: (add-to-completed-stages (get completed-stages player-data) stage)
    })
    
    (try! (as-contract (stx-transfer? total-reward tx-sender player)))
    (ok {stage: stage, time: completion-time, bonus: speed-bonus})
  )
)

(define-public (set-puzzle-time-threshold (stage uint) (fast-time uint) (medium-time uint) (bonus-pct uint))
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (map-set puzzle-time-thresholds stage {
      fast-time: fast-time,
      medium-time: medium-time,
      bonus-percentage: bonus-pct
    })
    (ok true)
  )
)


(define-map puzzle-hints
  uint
  {
    encrypted-hint: (string-ascii 200),
    hint-cost: uint,
    max-purchases: uint,
    current-purchases: uint
  }
)

(define-map player-hint-purchases
  {player: principal, stage: uint}
  {purchased-at: uint, revealed: bool}
)

(define-private (has-purchased-hint (player principal) (stage uint))
  (is-some (map-get? player-hint-purchases {player: player, stage: stage}))
)

(define-public (setup-puzzle-hint (stage uint) (encrypted-hint (string-ascii 200)) (cost uint) (max-purchases uint))
  (begin
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (map-set puzzle-hints stage {
      encrypted-hint: encrypted-hint,
      hint-cost: cost,
      max-purchases: max-purchases,
      current-purchases: u0
    })
    (ok true)
  )
)

(define-public (purchase-hint (stage uint))
  (let (
    (player tx-sender)
    (hint-data (unwrap! (map-get? puzzle-hints stage) ERR_HINT_NOT_FOUND))
    (hint-cost (get hint-cost hint-data))
    (current-purchases (get current-purchases hint-data))
    (max-purchases (get max-purchases hint-data))
  )
    (asserts! (not (has-purchased-hint player stage)) ERR_HINT_ALREADY_PURCHASED)
    (asserts! (< current-purchases max-purchases) ERR_INSUFFICIENT_FUNDS)
    (asserts! (can-access-stage player stage) ERR_STAGE_LOCKED)
    (asserts! (not (has-solved-stage player stage)) ERR_ALREADY_SOLVED)
    
    (try! (stx-transfer? hint-cost player (as-contract tx-sender)))
    (var-set hint-revenue (+ (var-get hint-revenue) hint-cost))
    
    (map-set player-hint-purchases 
      {player: player, stage: stage}
      {purchased-at: stacks-block-height, revealed: false}
    )
    
    (map-set puzzle-hints stage {
      encrypted-hint: (get encrypted-hint hint-data),
      hint-cost: hint-cost,
      max-purchases: max-purchases,
      current-purchases: (+ current-purchases u1)
    })
    
    (ok true)
  )
)

(define-public (reveal-hint (stage uint))
  (let (
    (player tx-sender)
    (hint-data (unwrap! (map-get? puzzle-hints stage) ERR_HINT_NOT_FOUND))
    (purchase-data (unwrap! (map-get? player-hint-purchases {player: player, stage: stage}) ERR_HINT_NOT_PURCHASED))
  )
    (map-set player-hint-purchases 
      {player: player, stage: stage}
      {purchased-at: (get purchased-at purchase-data), revealed: true}
    )
    (ok (get encrypted-hint hint-data))
  )
)

(define-read-only (get-hint-info (stage uint))
  (map-get? puzzle-hints stage)
)

(define-read-only (get-player-hint-status (player principal) (stage uint))
  (map-get? player-hint-purchases {player: player, stage: stage})
)

(define-read-only (get-hint-revenue)
  (var-get hint-revenue)
)

(define-map player-badges
  {player: principal, badge-name: (string-ascii 50)}
  {earned-at: uint, tier: uint}
)

(define-map player-badge-count
  principal
  {total-badges: uint, score: uint}
)

(define-map badge-definitions
  (string-ascii 50)
  {tier: uint, score-value: uint, max-awards: uint, current-awards: uint}
)

(define-private (has-earned-badge (player principal) (badge-name (string-ascii 50)))
  (is-some (map-get? player-badges {player: player, badge-name: badge-name}))
)

(define-private (calculate-badge-score (tier uint))
  (if (is-eq tier u1)
    u10
    (if (is-eq tier u2)
      u25
      (if (is-eq tier u3)
        u50
        u100
      )
    )
  )
)

(define-public (setup-badge (badge-name (string-ascii 50)) (tier uint) (max-awards uint))
  (let (
    (score-value (calculate-badge-score tier))
  )
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (asserts! (<= tier u4) ERR_INVALID_BADGE_TIER)
    (map-set badge-definitions badge-name {
      tier: tier,
      score-value: score-value,
      max-awards: max-awards,
      current-awards: u0
    })
    (ok true)
  )
)

(define-public (award-badge (player principal) (badge-name (string-ascii 50)) (tier uint))
  (let (
    (badge-data (unwrap! (map-get? badge-definitions badge-name) ERR_HINT_NOT_FOUND))
    (current-count (default-to {total-badges: u0, score: u0} (map-get? player-badge-count player)))
    (score-value (get score-value badge-data))
  )
    (asserts! (is-contract-owner) ERR_NOT_AUTHORIZED)
    (asserts! (not (has-earned-badge player badge-name)) ERR_BADGE_ALREADY_EARNED)
    (map-set player-badges {player: player, badge-name: badge-name} {earned-at: stacks-block-height, tier: tier})
    (map-set player-badge-count player {total-badges: (+ (get total-badges current-count) u1), score: (+ (get score current-count) score-value)})
    (ok true)
  )
)

(define-read-only (get-player-badges (player principal))
  (ok (map-get? player-badge-count player))
)

(define-read-only (get-player-score (player principal))
  (ok (default-to u0 (get score (map-get? player-badge-count player))))
)

(define-read-only (get-badge-info (badge-name (string-ascii 50)))
  (map-get? badge-definitions badge-name)
)

(define-map player-streaks
  principal
  {
    current-streak: uint,
    longest-streak: uint,
    last-solve-block: uint,
    total-streak-rewards: uint
  }
)

(define-private (get-streak-multiplier (streak-days uint))
  (if (>= streak-days u30)
    u50
    (if (>= streak-days u14)
      u30
      (if (>= streak-days u7)
        u20
        (if (>= streak-days u3)
          u10
          u0
        )
      )
    )
  )
)

(define-private (is-streak-active (last-block uint) (current-block uint))
  (let (
    (block-diff (- current-block last-block))
  )
    (<= block-diff (* BLOCKS_PER_DAY u2))
  )
)

(define-private (calculate-streak-bonus (base-reward uint) (streak uint))
  (let (
    (multiplier (get-streak-multiplier streak))
  )
    (/ (* base-reward multiplier) u100)
  )
)

(define-public (solve-with-streak (stage uint) (solution (buff 32)))
  (let (
    (player tx-sender)
    (puzzle (unwrap! (map-get? puzzles stage) ERR_PUZZLE_NOT_FOUND))
    (player-data (unwrap! (map-get? player-progress player) ERR_NOT_AUTHORIZED))
    (streak-data (default-to 
      {current-streak: u0, longest-streak: u0, last-solve-block: u0, total-streak-rewards: u0}
      (map-get? player-streaks player)))
    (base-reward (get reward puzzle))
    (last-block (get last-solve-block streak-data))
    (current-streak (get current-streak streak-data))
    (new-streak (if (or (is-eq last-block u0) (is-streak-active last-block stacks-block-height))
      (+ current-streak u1)
      u1))
    (longest (if (> new-streak (get longest-streak streak-data)) new-streak (get longest-streak streak-data)))
    (streak-bonus (calculate-streak-bonus base-reward new-streak))
    (total-reward (+ base-reward streak-bonus))
  )
    (asserts! (is-stage-unlocked stage) ERR_STAGE_LOCKED)
    (asserts! (can-access-stage player stage) ERR_STAGE_LOCKED)
    (asserts! (not (has-solved-stage player stage)) ERR_ALREADY_SOLVED)
    (asserts! (verify-solution stage solution) ERR_INVALID_SOLUTION)
    
    (map-set stage-solutions 
      {player: player, stage: stage}
      {solved-at: stacks-block-height, solution: solution})
    
    (map-set player-progress player {
      current-stage: (+ stage u1),
      total-rewards: (+ (get total-rewards player-data) total-reward),
      completed-stages: (add-to-completed-stages (get completed-stages player-data) stage)})
    
    (map-set player-streaks player {
      current-streak: new-streak,
      longest-streak: longest,
      last-solve-block: stacks-block-height,
      total-streak-rewards: (+ (get total-streak-rewards streak-data) streak-bonus)})
    
    (try! (as-contract (stx-transfer? total-reward tx-sender player)))
    (ok {stage: stage, streak: new-streak, bonus: streak-bonus})
  )
)

(define-read-only (get-player-streak (player principal))
  (map-get? player-streaks player)
)