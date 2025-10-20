;; GigPay - Micro-invoicing Protocol for Gig Workers
;; A decentralized platform for instant settlement and reputation scoring

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-paid (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-insufficient-payment (err u105))
(define-constant err-invoice-expired (err u106))
(define-constant err-already-exists (err u107))
(define-constant err-invalid-rating (err u108))

;; Data Variables
(define-data-var invoice-nonce uint u0)
(define-data-var platform-fee-percentage uint u2) ;; 2% platform fee

;; Data Maps

;; Worker profiles with reputation scores
(define-map workers
    principal
    {
        total-earned: uint,
        total-jobs: uint,
        average-rating: uint, ;; Scaled by 100 (e.g., 450 = 4.50 stars)
        total-ratings: uint,
        joined-at: uint
    }
)

;; Client profiles
(define-map clients
    principal
    {
        total-spent: uint,
        total-invoices: uint,
        joined-at: uint
    }
)

;; Invoice details
(define-map invoices
    uint
    {
        worker: principal,
        client: principal,
        amount: uint,
        description: (string-ascii 256),
        created-at: uint,
        due-at: uint,
        paid: bool,
        paid-at: (optional uint),
        rated: bool
    }
)

;; Read-only functions

(define-read-only (get-worker-profile (worker principal))
    (map-get? workers worker)
)

(define-read-only (get-client-profile (client principal))
    (map-get? clients client)
)

(define-read-only (get-invoice (invoice-id uint))
    (map-get? invoices invoice-id)
)

(define-read-only (get-platform-fee-percentage)
    (var-get platform-fee-percentage)
)

(define-read-only (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-percentage)) u100)
)

(define-read-only (get-invoice-nonce)
    (var-get invoice-nonce)
)

(define-read-only (get-worker-reputation (worker principal))
    (match (map-get? workers worker)
        worker-data (ok (get average-rating worker-data))
        (err err-not-found)
    )
)

;; Public functions

;; Register as a worker
(define-public (register-worker)
    (let
        (
            (caller tx-sender)
        )
        (match (map-get? workers caller)
            existing-worker err-already-exists
            (ok (map-set workers caller {
                total-earned: u0,
                total-jobs: u0,
                average-rating: u0,
                total-ratings: u0,
                joined-at: block-height
            }))
        )
    )
)

;; Register as a client
(define-public (register-client)
    (let
        (
            (caller tx-sender)
        )
        (match (map-get? clients caller)
            existing-client err-already-exists
            (ok (map-set clients caller {
                total-spent: u0,
                total-invoices: u0,
                joined-at: block-height
            }))
        )
    )
)

;; Create an invoice
(define-public (create-invoice (client principal) (amount uint) (description (string-ascii 256)) (due-blocks uint))
    (let
        (
            (worker tx-sender)
            (new-invoice-id (+ (var-get invoice-nonce) u1))
            (current-block block-height)
        )
        ;; Validate amount
        (asserts! (> amount u0) err-invalid-amount)

        ;; Ensure worker is registered
        (asserts! (is-some (map-get? workers worker)) err-unauthorized)

        ;; Create invoice
        (map-set invoices new-invoice-id {
            worker: worker,
            client: client,
            amount: amount,
            description: description,
            created-at: current-block,
            due-at: (+ current-block due-blocks),
            paid: false,
            paid-at: none,
            rated: false
        })

        ;; Increment nonce
        (var-set invoice-nonce new-invoice-id)

        (ok new-invoice-id)
    )
)

;; Pay an invoice with instant settlement
(define-public (pay-invoice (invoice-id uint))
    (let
        (
            (caller tx-sender)
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
            (worker (get worker invoice))
            (client (get client invoice))
            (amount (get amount invoice))
            (platform-fee (calculate-platform-fee amount))
            (worker-payment (- amount platform-fee))
        )
        ;; Validate payment
        (asserts! (is-eq caller client) err-unauthorized)
        (asserts! (not (get paid invoice)) err-already-paid)
        (asserts! (<= block-height (get due-at invoice)) err-invoice-expired)

        ;; Transfer payment to worker
        (try! (stx-transfer? worker-payment caller worker))

        ;; Transfer platform fee to contract owner
        (try! (stx-transfer? platform-fee caller contract-owner))

        ;; Update invoice status
        (map-set invoices invoice-id
            (merge invoice {
                paid: true,
                paid-at: (some block-height)
            })
        )

        ;; Update worker stats
        (match (map-get? workers worker)
            worker-data (map-set workers worker {
                total-earned: (+ (get total-earned worker-data) worker-payment),
                total-jobs: (+ (get total-jobs worker-data) u1),
                average-rating: (get average-rating worker-data),
                total-ratings: (get total-ratings worker-data),
                joined-at: (get joined-at worker-data)
            })
            false
        )

        ;; Update or create client stats
        (match (map-get? clients caller)
            client-data (map-set clients caller {
                total-spent: (+ (get total-spent client-data) amount),
                total-invoices: (+ (get total-invoices client-data) u1),
                joined-at: (get joined-at client-data)
            })
            (map-set clients caller {
                total-spent: amount,
                total-invoices: u1,
                joined-at: block-height
            })
        )

        (ok true)
    )
)

;; Rate a worker after payment
(define-public (rate-worker (invoice-id uint) (rating uint))
    (let
        (
            (caller tx-sender)
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
            (worker (get worker invoice))
            (worker-data (unwrap! (map-get? workers worker) err-not-found))
        )
        ;; Validate rating (1-5 stars, scaled by 100)
        (asserts! (and (>= rating u100) (<= rating u500)) err-invalid-rating)

        ;; Only client can rate
        (asserts! (is-eq caller (get client invoice)) err-unauthorized)

        ;; Invoice must be paid
        (asserts! (get paid invoice) err-unauthorized)

        ;; Can only rate once
        (asserts! (not (get rated invoice)) err-already-exists)

        ;; Calculate new average rating
        (let
            (
                (current-total (* (get average-rating worker-data) (get total-ratings worker-data)))
                (new-total-ratings (+ (get total-ratings worker-data) u1))
                (new-average (/ (+ current-total rating) new-total-ratings))
            )
            ;; Update worker rating
            (map-set workers worker
                (merge worker-data {
                    average-rating: new-average,
                    total-ratings: new-total-ratings
                })
            )

            ;; Mark invoice as rated
            (map-set invoices invoice-id
                (merge invoice { rated: true })
            )

            (ok new-average)
        )
    )
)

;; Admin function to update platform fee
(define-public (set-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-fee u10) err-invalid-amount) ;; Max 10% fee
        (var-set platform-fee-percentage new-fee)
        (ok true)
    )
)

;; Cancel an unpaid invoice (worker only)
(define-public (cancel-invoice (invoice-id uint))
    (let
        (
            (caller tx-sender)
            (invoice (unwrap! (map-get? invoices invoice-id) err-not-found))
        )
        ;; Only worker can cancel
        (asserts! (is-eq caller (get worker invoice)) err-unauthorized)

        ;; Can only cancel unpaid invoices
        (asserts! (not (get paid invoice)) err-already-paid)

        ;; Remove invoice
        (map-delete invoices invoice-id)

        (ok true)
    )
)
