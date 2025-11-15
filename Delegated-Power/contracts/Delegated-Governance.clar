;; Governance Token with Delegation and Historical Snapshots
;; SIP-010 compliant fungible token supporting vote delegation and point-in-time balance queries
;; Enables decentralized governance through voting power aggregation and snapshot-based proposals

;; Error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INSUFFICIENT-BALANCE (err u101))
(define-constant ERR-INVALID-TRANSFER-AMOUNT (err u102))
(define-constant ERR-INVALID-RECIPIENT (err u103))
(define-constant ERR-CANNOT-DELEGATE-TO-SELF (err u104))
(define-constant ERR-SNAPSHOT-DOES-NOT-EXIST (err u105))
(define-constant ERR-INVALID-SNAPSHOT-ID (err u106))
(define-constant ERR-NOT-AUTHORIZED (err u107))

;; Token configuration
(define-constant contract-owner tx-sender)
(define-constant token-name "VetoVault Governance Token")
(define-constant token-symbol "VVT")
(define-constant token-decimals u6)
(define-constant token-metadata-uri u"https://vetovault.com/token-metadata.json")

;; Token definition
(define-fungible-token governance-token)

;; State management
(define-data-var snapshot-id-counter uint u0)

;; Storage maps
(define-map account-token-balances principal uint)
(define-map vote-delegates principal principal)
(define-map accumulated-delegated-votes principal uint)
(define-map historical-total-supply uint uint)
(define-map historical-account-balance {snapshot-id: uint, owner: principal} uint)
(define-map historical-delegated-votes {snapshot-id: uint, delegate: principal} uint)
(define-map snapshot-block-height uint uint)

;; Read-only functions - SIP-010 standard interface

(define-read-only (get-name)
    (ok token-name))

(define-read-only (get-symbol)
    (ok token-symbol))

(define-read-only (get-decimals)
    (ok token-decimals))

(define-read-only (get-balance (owner principal))
    (ok (ft-get-balance governance-token owner)))

(define-read-only (get-total-supply)
    (ok (ft-get-supply governance-token)))

(define-read-only (get-token-uri)
    (ok (some token-metadata-uri)))

;; Read-only functions - Governance queries

(define-read-only (get-current-voting-power (account principal))
    (let ((account-balance (ft-get-balance governance-token account))
          (delegated-to-account (retrieve-delegated-votes account)))
        (ok (+ account-balance delegated-to-account))))

(define-read-only (get-historical-voting-power (snapshot-id uint) (account principal))
    (let ((account-balance (unwrap-panic (query-balance-at-snapshot snapshot-id account)))
          (delegated-to-account (unwrap-panic (query-delegated-votes-at-snapshot snapshot-id account))))
        (ok (+ account-balance delegated-to-account))))

(define-read-only (query-balance-at-snapshot (snapshot-id uint) (account principal))
    (match (map-get? historical-account-balance {snapshot-id: snapshot-id, owner: account})
        balance-value (ok balance-value)
        (if (> snapshot-id (var-get snapshot-id-counter))
            ERR-INVALID-SNAPSHOT-ID
            (ok u0))))

(define-read-only (query-total-supply-at-snapshot (snapshot-id uint))
    (match (map-get? historical-total-supply snapshot-id)
        supply-value (ok supply-value)
        ERR-SNAPSHOT-DOES-NOT-EXIST))

(define-read-only (query-delegated-votes-at-snapshot (snapshot-id uint) (delegate principal))
    (match (map-get? historical-delegated-votes {snapshot-id: snapshot-id, delegate: delegate})
        vote-value (ok vote-value)
        (if (> snapshot-id (var-get snapshot-id-counter))
            ERR-INVALID-SNAPSHOT-ID
            (ok u0))))

(define-read-only (get-active-delegate (delegator principal))
    (map-get? vote-delegates delegator))

(define-read-only (retrieve-delegated-votes (delegate principal))
    (default-to u0 (map-get? accumulated-delegated-votes delegate)))

(define-read-only (get-latest-snapshot-id)
    (ok (var-get snapshot-id-counter)))

(define-read-only (get-snapshot-recorded-block (snapshot-id uint))
    (map-get? snapshot-block-height snapshot-id))

;; Public functions - SIP-010 transfer

(define-public (transfer (transfer-amount uint) (sender principal) (recipient principal) (transfer-memo (optional (buff 34))))
    (begin
        (asserts! (or (is-eq sender tx-sender) (is-eq sender contract-caller)) ERR-NOT-AUTHORIZED)
        (asserts! (> transfer-amount u0) ERR-INVALID-TRANSFER-AMOUNT)
        (asserts! (not (is-eq recipient sender)) ERR-INVALID-RECIPIENT)
        (asserts! (>= (ft-get-balance governance-token sender) transfer-amount) ERR-INSUFFICIENT-BALANCE)
        
        (try! (ft-transfer? governance-token transfer-amount sender recipient))
        
        (match (get-active-delegate sender)
            sender-delegate (adjust-delegated-votes sender-delegate (- (retrieve-delegated-votes sender-delegate) transfer-amount))
            true)
        
        (match (get-active-delegate recipient)
            recipient-delegate (adjust-delegated-votes recipient-delegate (+ (retrieve-delegated-votes recipient-delegate) transfer-amount))
            true)
        
        (print {event: "transfer", sender: sender, recipient: recipient, amount: transfer-amount, memo: transfer-memo})
        (ok true)))

;; Public functions - Token management

(define-public (mint-tokens (mint-amount uint) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> mint-amount u0) ERR-INVALID-TRANSFER-AMOUNT)
        (asserts! (not (is-eq recipient (as-contract tx-sender))) ERR-INVALID-RECIPIENT)
        
        (try! (ft-mint? governance-token mint-amount recipient))
        
        (match (get-active-delegate recipient)
            recipient-delegate (adjust-delegated-votes recipient-delegate (+ (retrieve-delegated-votes recipient-delegate) mint-amount))
            true)
        
        (print {event: "mint", recipient: recipient, amount: mint-amount})
        (ok true)))

(define-public (burn-tokens (burn-amount uint) (token-owner principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> burn-amount u0) ERR-INVALID-TRANSFER-AMOUNT)
        (asserts! (>= (ft-get-balance governance-token token-owner) burn-amount) ERR-INSUFFICIENT-BALANCE)
        
        (try! (ft-burn? governance-token burn-amount token-owner))
        
        (match (get-active-delegate token-owner)
            owner-delegate (adjust-delegated-votes owner-delegate (- (retrieve-delegated-votes owner-delegate) burn-amount))
            true)
        
        (print {event: "burn", owner: token-owner, amount: burn-amount})
        (ok true)))

;; Public functions - Delegation management

(define-public (delegate-voting-power (target-delegate principal))
    (begin
        (asserts! (not (is-eq tx-sender target-delegate)) ERR-CANNOT-DELEGATE-TO-SELF)
        
        (let ((delegator-balance (ft-get-balance governance-token tx-sender))
              (existing-delegate (get-active-delegate tx-sender)))
            
            (match existing-delegate
                current-delegate (adjust-delegated-votes current-delegate (- (retrieve-delegated-votes current-delegate) delegator-balance))
                true)
            
            (map-set vote-delegates tx-sender target-delegate)
            (adjust-delegated-votes target-delegate (+ (retrieve-delegated-votes target-delegate) delegator-balance))
            
            (print {event: "delegate", delegator: tx-sender, delegate: target-delegate})
            (ok true))))

(define-public (remove-delegation)
    (begin
        (let ((delegator-balance (ft-get-balance governance-token tx-sender))
              (existing-delegate (get-active-delegate tx-sender)))
            
            (match existing-delegate
                current-delegate
                    (begin
                        (adjust-delegated-votes current-delegate (- (retrieve-delegated-votes current-delegate) delegator-balance))
                        (map-delete vote-delegates tx-sender)
                        (print {event: "undelegate", delegator: tx-sender})
                        (ok true))
                (ok true)))))

;; Public functions - Snapshot creation

(define-public (record-snapshot)
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
        
        (let ((next-snapshot-id (+ (var-get snapshot-id-counter) u1))
              (current-total-supply (ft-get-supply governance-token)))
            
            (var-set snapshot-id-counter next-snapshot-id)
            (map-set historical-total-supply next-snapshot-id current-total-supply)
            (map-set snapshot-block-height next-snapshot-id stacks-block-height)
            
            (print {event: "snapshot-created", snapshot-id: next-snapshot-id, block-height: stacks-block-height})
            (ok next-snapshot-id))))

;; Private helper functions

(define-private (adjust-delegated-votes (delegate principal) (updated-vote-count uint))
    (begin
        (map-set accumulated-delegated-votes delegate updated-vote-count)
        true))

(define-private (record-balance-snapshot (snapshot-id uint) (account principal) (balance-amount uint))
    (map-set historical-account-balance {snapshot-id: snapshot-id, owner: account} balance-amount))

(define-private (record-delegated-votes-snapshot (snapshot-id uint) (delegate principal) (vote-amount uint))
    (map-set historical-delegated-votes {snapshot-id: snapshot-id, delegate: delegate} vote-amount))

(begin
    (print {event: "contract-initialized", name: token-name, symbol: token-symbol, decimals: token-decimals})
    (ok true))