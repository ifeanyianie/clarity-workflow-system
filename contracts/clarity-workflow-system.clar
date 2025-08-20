;; Clarity WorkFlow System 
;; A decentralized solution for tracking professional objectives and responsibilities

;; ==========================================
;; CORE RESPONSE STATUS CODES
;; ==========================================
;; Well-defined response codes for various operational situations
(define-constant NOT-FOUND-ERROR (err u404))
(define-constant CONFLICT-ERROR (err u409))
(define-constant INVALID-INPUT-ERROR (err u400))

;; ==========================================
;; WORKFLOW STATE STORAGE
;; ==========================================

;; Primary data storage for workflow item details
;; Maps blockchain identities to their item core information
(define-map workflow-items-catalog
    principal
    {
        item-description: (string-ascii 100),
        item-status-complete: bool
    }
)

;; Priority classification repository
;; Enables organization and filtering of items by priority level
(define-map workflow-item-priorities
    principal
    {
        priority-level: uint
    }
)

;; Timeline constraints repository
;; Manages completion deadlines and reminder systems
(define-map workflow-deadlines
    principal
    {
        deadline-block: uint,
        reminder-sent: bool
    }
)

;; ==========================================
;; CORE WORKFLOW ITEM OPERATIONS
;; ==========================================

;; Public function enabling users to create a new workflow item
(define-public (register-workflow-item 
    (item-description (string-ascii 100)))
    (let
        (
            (user-id tx-sender)
            (existing-record (map-get? workflow-items-catalog user-id))
        )
        (if (is-none existing-record)
            (begin
                (if (is-eq item-description "")
                    (err INVALID-INPUT-ERROR)
                    (begin
                        (map-set workflow-items-catalog user-id
                            {
                                item-description: item-description,
                                item-status-complete: false
                            }
                        )
                        (ok "Workflow item successfully registered in system.")
                    )
                )
            )
            (err CONFLICT-ERROR)
        )
    )
)

;; Public function allowing users to update their existing workflow item
(define-public (modify-workflow-item
    (item-description (string-ascii 100))
    (item-status-complete bool))
    (let
        (
            (user-id tx-sender)
            (existing-record (map-get? workflow-items-catalog user-id))
        )
        (if (is-some existing-record)
            (begin
                (if (is-eq item-description "")
                    (err INVALID-INPUT-ERROR)
                    (begin
                        (if (or (is-eq item-status-complete true) (is-eq item-status-complete false))
                            (begin
                                (map-set workflow-items-catalog user-id
                                    {
                                        item-description: item-description,
                                        item-status-complete: item-status-complete
                                    }
                                )
                                (ok "Workflow item successfully modified in system.")
                            )
                            (err INVALID-INPUT-ERROR)
                        )
                    )
                )
            )
            (err NOT-FOUND-ERROR)
        )
    )
)

;; Public function enabling users to remove their workflow item
(define-public (archive-workflow-item)
    (let
        (
            (user-id tx-sender)
            (existing-record (map-get? workflow-items-catalog user-id))
        )
        (if (is-some existing-record)
            (begin
                (map-delete workflow-items-catalog user-id)
                (ok "Workflow item successfully archived from system.")
            )
            (err NOT-FOUND-ERROR)
        )
    )
)

;; ==========================================
;; VERIFICATION AND QUERY OPERATIONS
;; ==========================================

;; Public function for validation before operations
;; Allows clients to verify item existence without modifying state
(define-public (validate-workflow-item)
    (let
        (
            (user-id tx-sender)
            (existing-record (map-get? workflow-items-catalog user-id))
        )
        (if (is-some existing-record)
            (let
                (
                    (current-record (unwrap! existing-record NOT-FOUND-ERROR))
                    (description-text (get item-description current-record))
                    (completion-status (get item-status-complete current-record))
                )
                (ok {
                    exists: true,
                    description-length: (len description-text),
                    is-complete: completion-status
                })
            )
            (ok {
                exists: false,
                description-length: u0,
                is-complete: false
            })
        )
    )
)

;; Read-only function to retrieve comprehensive item information
(define-read-only (get-workflow-item-details (user-id principal))
    (match (map-get? workflow-items-catalog user-id)
        entry (ok {
            item-description: (get item-description entry),
            item-status-complete: (get item-status-complete entry)
        })
        NOT-FOUND-ERROR
    )
)

;; Specialized function to check only completion status
(define-read-only (check-workflow-item-status (user-id principal))
    (match (map-get? workflow-items-catalog user-id)
        entry (ok (get item-status-complete entry))
        NOT-FOUND-ERROR
    )
)



;; ==========================================
;; WORKFLOW ENHANCEMENT FEATURES
;; ==========================================

;; Public function to establish workflow item deadlines
;; Sets a specific blockchain height target for completion
(define-public (configure-workflow-deadline (blocks-until-due uint))
    (let
        (
            (user-id tx-sender)
            (existing-record (map-get? workflow-items-catalog user-id))
            (target-deadline (+ block-height blocks-until-due))
        )
        (if (is-some existing-record)
            (if (> blocks-until-due u0)
                (begin
                    (map-set workflow-deadlines user-id
                        {
                            deadline-block: target-deadline,
                            reminder-sent: false
                        }
                    )
                    (ok "Workflow deadline successfully configured.")
                )
                (err INVALID-INPUT-ERROR)
            )
            (err NOT-FOUND-ERROR)
        )
    )
)

;; Public function to classify workflow item priority
;; Supports three-tier priority system (1=low, 2=medium, 3=high)
(define-public (assign-workflow-priority (priority-rating uint))
    (let
        (
            (user-id tx-sender)
            (existing-record (map-get? workflow-items-catalog user-id))
        )
        (if (is-some existing-record)
            (if (and (>= priority-rating u1) (<= priority-rating u3))
                (begin
                    (map-set workflow-item-priorities user-id
                        {
                            priority-level: priority-rating
                        }
                    )
                    (ok "Workflow item priority successfully assigned.")
                )
                (err INVALID-INPUT-ERROR)
            )
            (err NOT-FOUND-ERROR)
        )
    )
)

;; ==========================================
;; TEAM COLLABORATION FEATURES
;; ==========================================

;; Public function enabling workflow delegation to team members
;; Allows authorized users to create workflow items for others
(define-public (delegate-workflow-item
    (target-user principal)
    (item-description (string-ascii 100)))
    (let
        (
            (existing-record (map-get? workflow-items-catalog target-user))
        )
        (if (is-none existing-record)
            (begin
                (if (is-eq item-description "")
                    (err INVALID-INPUT-ERROR)
                    (begin
                        (map-set workflow-items-catalog target-user
                            {
                                item-description: item-description,
                                item-status-complete: false
                            }
                        )
                        (ok "Workflow item successfully delegated to team member.")
                    )
                )
            )
            (err CONFLICT-ERROR)
        )
    )
)

