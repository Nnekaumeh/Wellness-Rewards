;; Decentralized Wellness Rewards Smart Contract
;; This contract manages wellness goals, tracks achievements, and distributes rewards

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u1000))
(define-constant ERR-GOAL-NOT-FOUND (err u1001))
(define-constant ERR-ALREADY-EXISTS (err u1002))
(define-constant ERR-INVALID-AMOUNT (err u1003))
(define-constant ERR-INSUFFICIENT-FUNDS (err u1004))
(define-constant ERR-GOAL-EXPIRED (err u1005))
(define-constant ERR-GOAL-NOT-ACTIVE (err u1006))
(define-constant ERR-ALREADY-VERIFIED (err u1007))
(define-constant ERR-INVALID-PARAMETER (err u1008))
(define-constant ERR-USER-NOT-FOUND (err u1009))
(define-constant ERR-REWARD-ALREADY-CLAIMED (err u1010))

;; Validation constants
(define-constant MIN-GOAL-DURATION u1)
(define-constant MAX-GOAL-DURATION u365)
(define-constant MIN-REWARD-AMOUNT u1)
(define-constant MAX-REWARD-AMOUNT u1000000)

;; Goal types
(define-constant GOAL-TYPE-STEPS u1)
(define-constant GOAL-TYPE-WEIGHT-LOSS u2)
(define-constant GOAL-TYPE-EXERCISE-MINUTES u3)
(define-constant GOAL-TYPE-MEDITATION u4)
(define-constant GOAL-TYPE-SLEEP-HOURS u5)

;; Goal status
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-COMPLETED u2)
(define-constant STATUS-EXPIRED u3)

;; User data map - stores user profile information
(define-map users
  principal
  {
    username: (string-ascii 50),
    total-rewards: uint,
    goals-completed: uint,
    registration-block: uint
  }
)

;; Goals map - stores individual wellness goals
(define-map goals
  uint
  {
    creator: principal,
    goal-type: uint,
    target-value: uint,
    current-progress: uint,
    reward-amount: uint,
    start-block: uint,
    end-block: uint,
    status: uint,
    verified: bool,
    verifier: (optional principal)
  }
)

;; Achievement map - tracks user achievements for goals
(define-map achievements
  {user: principal, goal-id: uint}
  {
    completed-block: uint,
    reward-claimed: bool,
    progress-snapshots: (list 10 uint)
  }
)

;; Oracle verifiers - trusted addresses that can verify goal completions
(define-map oracle-verifiers
  principal
  bool
)

;; Global variables
(define-data-var next-goal-id uint u1)
(define-data-var total-rewards-distributed uint u0)
(define-data-var contract-balance uint u0)

;; Helper function to validate principal
(define-private (is-valid-principal (addr principal))
  (not (is-eq addr 'SP000000000000000000002Q6VF78))
)

;; Register a new user in the wellness system
(define-public (register-user (username (string-ascii 50)))
  (let ((user tx-sender))
    (asserts! (is-none (map-get? users user)) ERR-ALREADY-EXISTS)
    (asserts! (> (len username) u0) ERR-INVALID-PARAMETER)
    (map-set users user {
      username: username,
      total-rewards: u0,
      goals-completed: u0,
      registration-block: block-height
    })
    (ok true)
  )
)

;; Create a new wellness goal
(define-public (create-goal 
  (goal-type uint) 
  (target-value uint) 
  (reward-amount uint) 
  (duration-blocks uint))
  (let (
    (goal-id (var-get next-goal-id))
    (end-block (+ block-height duration-blocks))
  )
    ;; Validate inputs
    (asserts! (and 
      (>= goal-type GOAL-TYPE-STEPS) 
      (<= goal-type GOAL-TYPE-SLEEP-HOURS)) ERR-INVALID-PARAMETER)
    (asserts! (> target-value u0) ERR-INVALID-PARAMETER)
    (asserts! (and 
      (>= reward-amount MIN-REWARD-AMOUNT) 
      (<= reward-amount MAX-REWARD-AMOUNT)) ERR-INVALID-AMOUNT)
    (asserts! (and 
      (>= duration-blocks MIN-GOAL-DURATION) 
      (<= duration-blocks MAX-GOAL-DURATION)) ERR-INVALID-PARAMETER)
    
    ;; Ensure user is registered
    (asserts! (is-some (map-get? users tx-sender)) ERR-USER-NOT-FOUND)
    
    ;; Transfer reward amount to contract (escrow)
    (try! (stx-transfer? reward-amount tx-sender (as-contract tx-sender)))
    
    ;; Create the goal
    (map-set goals goal-id {
      creator: tx-sender,
      goal-type: goal-type,
      target-value: target-value,
      current-progress: u0,
      reward-amount: reward-amount,
      start-block: block-height,
      end-block: end-block,
      status: STATUS-ACTIVE,
      verified: false,
      verifier: none
    })
    
    ;; Update contract balance
    (var-set contract-balance (+ (var-get contract-balance) reward-amount))
    
    ;; Increment goal ID counter
    (var-set next-goal-id (+ goal-id u1))
    
    (ok goal-id)
  )
)

;; Update progress on a goal
(define-public (update-progress (goal-id uint) (progress uint))
  (let (
    (goal (unwrap! (map-get? goals goal-id) ERR-GOAL-NOT-FOUND))
    (user tx-sender)
  )
    ;; Validate goal exists and is active
    (asserts! (is-eq (get creator goal) user) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get status goal) STATUS-ACTIVE) ERR-GOAL-NOT-ACTIVE)
    (asserts! (<= block-height (get end-block goal)) ERR-GOAL-EXPIRED)
    
    ;; Update goal progress
    (let (
      (new-progress (if (> progress (get current-progress goal)) progress (get current-progress goal)))
      (is-completed (>= new-progress (get target-value goal)))
      (new-status (if is-completed STATUS-COMPLETED STATUS-ACTIVE))
    )
      ;; Update goal
      (map-set goals goal-id (merge goal {
        current-progress: new-progress,
        status: new-status
      }))
      
      ;; If goal is completed, create achievement record
      (if is-completed
        (begin
          (map-set achievements {user: user, goal-id: goal-id} {
            completed-block: block-height,
            reward-claimed: false,
            progress-snapshots: (list progress)
          })
          ;; Update user stats
          (let ((user-data (unwrap-panic (map-get? users user))))
            (map-set users user (merge user-data {
              goals-completed: (+ (get goals-completed user-data) u1)
            }))
          )
        )
        true
      )
      
      (ok new-progress)
    )
  )
)

;; Oracle function to verify goal completion
(define-public (verify-goal-completion (goal-id uint) (user principal))
  (let (
    (goal (unwrap! (map-get? goals goal-id) ERR-GOAL-NOT-FOUND))
    (achievement-key {user: user, goal-id: goal-id})
    (achievement (unwrap! (map-get? achievements achievement-key) ERR-GOAL-NOT-FOUND))
  )
    ;; Only authorized verifiers can verify
    (asserts! (default-to false (map-get? oracle-verifiers tx-sender)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (get verified goal)) ERR-ALREADY-VERIFIED)
    (asserts! (is-eq (get status goal) STATUS-COMPLETED) ERR-GOAL-NOT-ACTIVE)
    
    ;; Mark goal as verified
    (map-set goals goal-id (merge goal {
      verified: true,
      verifier: (some tx-sender)
    }))
    
    (ok true)
  )
)

;; Claim reward for completed and verified goal
(define-public (claim-reward (goal-id uint))
  (let (
    (goal (unwrap! (map-get? goals goal-id) ERR-GOAL-NOT-FOUND))
    (user tx-sender)
    (achievement-key {user: user, goal-id: goal-id})
    (achievement (unwrap! (map-get? achievements achievement-key) ERR-GOAL-NOT-FOUND))
  )
    ;; Validate conditions for claiming reward
    (asserts! (is-eq (get creator goal) user) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq (get status goal) STATUS-COMPLETED) ERR-GOAL-NOT-ACTIVE)
    (asserts! (get verified goal) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (get reward-claimed achievement)) ERR-REWARD-ALREADY-CLAIMED)
    
    (let ((reward-amount (get reward-amount goal)))
      ;; Transfer reward to user
      (try! (as-contract (stx-transfer? reward-amount tx-sender user)))
      
      ;; Mark reward as claimed
      (map-set achievements achievement-key (merge achievement {
        reward-claimed: true
      }))
      
      ;; Update user total rewards
      (let ((user-data (unwrap-panic (map-get? users user))))
        (map-set users user (merge user-data {
          total-rewards: (+ (get total-rewards user-data) reward-amount)
        }))
      )
      
      ;; Update global stats
      (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) reward-amount))
      (var-set contract-balance (- (var-get contract-balance) reward-amount))
      
      (ok reward-amount)
    )
  )
)

;; Admin function to add oracle verifier
(define-public (add-oracle-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-principal verifier) ERR-INVALID-PARAMETER)
    (asserts! (not (is-eq verifier CONTRACT-OWNER)) ERR-INVALID-PARAMETER)
    (ok (map-set oracle-verifiers verifier true))
  )
)

;; Admin function to remove oracle verifier
(define-public (remove-oracle-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-principal verifier) ERR-INVALID-PARAMETER)
    (asserts! (is-some (map-get? oracle-verifiers verifier)) ERR-GOAL-NOT-FOUND)
    (map-delete oracle-verifiers verifier)
    (ok true)
  )
)

;; Emergency function to expire goal if needed
(define-public (expire-goal (goal-id uint))
  (let (
    (goal (unwrap! (map-get? goals goal-id) ERR-GOAL-NOT-FOUND))
    (user tx-sender)
  )
    (asserts! (or 
      (is-eq (get creator goal) user)
      (is-eq tx-sender CONTRACT-OWNER)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (> block-height (get end-block goal)) ERR-INVALID-PARAMETER)
    (asserts! (is-eq (get status goal) STATUS-ACTIVE) ERR-GOAL-NOT-ACTIVE)
    
    ;; Mark goal as expired and refund if not completed
    (map-set goals goal-id (merge goal {
      status: STATUS-EXPIRED
    }))
    
    ;; Refund reward amount to creator
    (let ((reward-amount (get reward-amount goal)))
      (try! (as-contract (stx-transfer? reward-amount tx-sender (get creator goal))))
      (var-set contract-balance (- (var-get contract-balance) reward-amount))
    )
    
    (ok true)
  )
)

;; Read-only function to get user information
(define-read-only (get-user-info (user principal))
  (map-get? users user)
)

;; Read-only function to get goal information
(define-read-only (get-goal-info (goal-id uint))
  (map-get? goals goal-id)
)

;; Read-only function to get achievement information
(define-read-only (get-achievement-info (user principal) (goal-id uint))
  (map-get? achievements {user: user, goal-id: goal-id})
)

;; Read-only function to check if address is oracle verifier
(define-read-only (is-oracle-verifier (verifier principal))
  (default-to false (map-get? oracle-verifiers verifier))
)

;; Read-only function to get contract statistics
(define-read-only (get-contract-stats)
  {
    next-goal-id: (var-get next-goal-id),
    total-rewards-distributed: (var-get total-rewards-distributed),
    contract-balance: (var-get contract-balance)
  }
)

;; Read-only function to calculate goal progress percentage
(define-read-only (get-goal-progress-percentage (goal-id uint))
  (match (map-get? goals goal-id)
    goal-data 
      (let (
        (progress (get current-progress goal-data))
        (target (get target-value goal-data))
      )
        (if (> target u0)
          (ok (if (> (* progress u100) (* target u100)) u100 (/ (* progress u100) target)))
          ERR-INVALID-PARAMETER
        )
      )
    ERR-GOAL-NOT-FOUND
  )
)

;; Read-only function to get user's active goals count
(define-read-only (get-user-active-goals-count (user principal))
  (let (
    (user-data (map-get? users user))
  )
    (match user-data
      data (ok u0) ;; This would need to be implemented with a counter in practice
      ERR-USER-NOT-FOUND
    )
  )
)