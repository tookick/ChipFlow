;; title: ChipFlow
;; version: 1.0.0
;; summary: Electronic component traceability and authenticity protocol
;; description: A traceability protocol that tokenizes electronic component data,
;;              proving on-chain authenticity and origin against counterfeit threats.

;; ============================================
;; TRAITS
;; ============================================

;; ============================================
;; CONSTANTS
;; ============================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-COMPONENT-NOT-FOUND (err u101))
(define-constant ERR-COMPONENT-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-STATUS (err u103))
(define-constant ERR-MANUFACTURER-NOT-REGISTERED (err u104))
(define-constant ERR-INVALID-TRANSFER (err u105))
(define-constant ERR-COMPONENT-FLAGGED (err u106))
(define-constant ERR-ALREADY-REGISTERED (err u107))
(define-constant ERR-INVALID-INPUT (err u108))

;; Component status codes
(define-constant STATUS-MANUFACTURED u1)
(define-constant STATUS-IN-TRANSIT u2)
(define-constant STATUS-DELIVERED u3)
(define-constant STATUS-INSTALLED u4)
(define-constant STATUS-FLAGGED-COUNTERFEIT u5)

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Component ID counter
(define-data-var component-id-counter uint u0)

;; Total registered manufacturers
(define-data-var total-manufacturers uint u0)

;; Total components registered
(define-data-var total-components uint u0)

;; ============================================
;; DATA MAPS
;; ============================================

;; Registered manufacturers with their details
(define-map manufacturers
    principal
    {
        name: (string-ascii 64),
        registration-block: uint,
        is-active: bool,
        components-registered: uint
    }
)

;; Component registry - core component data
(define-map components
    uint  ;; component-id
    {
        serial-number: (string-ascii 64),
        manufacturer: principal,
        part-number: (string-ascii 32),
        batch-id: (string-ascii 32),
        manufacture-date: uint,
        current-owner: principal,
        status: uint,
        data-hash: (buff 32),  ;; Hash of off-chain detailed specs
        registration-block: uint
    }
)

;; Lookup component by serial number
(define-map serial-to-id
    (string-ascii 64)
    uint
)

;; Chain of custody - tracks all transfers
(define-map custody-chain
    { component-id: uint, transfer-index: uint }
    {
        from: principal,
        to: principal,
        timestamp: uint,
        location-hash: (buff 32),  ;; Hash of location data
        notes: (string-ascii 128)
    }
)

;; Number of transfers per component
(define-map component-transfers
    uint
    uint
)

;; Authenticity verifications
(define-map verifications
    { component-id: uint, verifier: principal }
    {
        verified-at: uint,
        is-authentic: bool,
        verification-notes: (string-ascii 256)
    }
)

;; Authorized verifiers (third-party auditors, inspectors)
(define-map authorized-verifiers
    principal
    {
        name: (string-ascii 64),
        authorized-at: uint,
        is-active: bool
    }
)

;; ============================================
;; PRIVATE FUNCTIONS
;; ============================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if principal is a registered manufacturer
(define-private (is-registered-manufacturer (who principal))
    (match (map-get? manufacturers who)
        manufacturer (get is-active manufacturer)
        false
    )
)

;; Check if principal is an authorized verifier
(define-private (is-authorized-verifier (who principal))
    (match (map-get? authorized-verifiers who)
        verifier (get is-active verifier)
        false
    )
)

;; Get next component ID
(define-private (get-next-component-id)
    (let ((current-id (var-get component-id-counter)))
        (var-set component-id-counter (+ current-id u1))
        (+ current-id u1)
    )
)

;; ============================================
;; PUBLIC FUNCTIONS
;; ============================================

;; Register a new manufacturer (only contract owner)
(define-public (register-manufacturer (manufacturer principal) (name (string-ascii 64)))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (> (len name) u0) ERR-INVALID-INPUT)
        (asserts! (is-none (map-get? manufacturers manufacturer)) ERR-ALREADY-REGISTERED)

        (map-set manufacturers manufacturer {
            name: name,
            registration-block: stacks-block-height,
            is-active: true,
            components-registered: u0
        })

        (var-set total-manufacturers (+ (var-get total-manufacturers) u1))
        (ok true)
    )
)

;; Deactivate a manufacturer (only contract owner)
(define-public (deactivate-manufacturer (manufacturer principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (match (map-get? manufacturers manufacturer)
            existing-manufacturer
                (begin
                    (map-set manufacturers manufacturer
                        (merge existing-manufacturer { is-active: false }))
                    (ok true)
                )
            ERR-MANUFACTURER-NOT-REGISTERED
        )
    )
)

;; Authorize a third-party verifier (only contract owner)
(define-public (authorize-verifier (verifier principal) (name (string-ascii 64)))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (> (len name) u0) ERR-INVALID-INPUT)
        (asserts! (is-none (map-get? authorized-verifiers verifier)) ERR-ALREADY-REGISTERED)

        (map-set authorized-verifiers verifier {
            name: name,
            authorized-at: stacks-block-height,
            is-active: true
        })
        (ok true)
    )
)

;; Revoke verifier authorization (only contract owner)
(define-public (revoke-verifier (verifier principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (match (map-get? authorized-verifiers verifier)
            existing-verifier
                (begin
                    (map-set authorized-verifiers verifier
                        (merge existing-verifier { is-active: false }))
                    (ok true)
                )
            ERR-NOT-AUTHORIZED
        )
    )
)

;; Register a new electronic component (only registered manufacturers)
(define-public (register-component
    (serial-number (string-ascii 64))
    (part-number (string-ascii 32))
    (batch-id (string-ascii 32))
    (manufacture-date uint)
    (data-hash (buff 32)))

    (let (
        (new-id (get-next-component-id))
        (manufacturer-data (map-get? manufacturers tx-sender))
    )
        ;; Verify caller is an active manufacturer
        (asserts! (is-registered-manufacturer tx-sender) ERR-MANUFACTURER-NOT-REGISTERED)

        ;; Verify serial number is not empty
        (asserts! (> (len serial-number) u0) ERR-INVALID-INPUT)

        ;; Verify serial number doesn't already exist
        (asserts! (is-none (map-get? serial-to-id serial-number)) ERR-COMPONENT-ALREADY-EXISTS)

        ;; Register the component
        (map-set components new-id {
            serial-number: serial-number,
            manufacturer: tx-sender,
            part-number: part-number,
            batch-id: batch-id,
            manufacture-date: manufacture-date,
            current-owner: tx-sender,
            status: STATUS-MANUFACTURED,
            data-hash: data-hash,
            registration-block: stacks-block-height
        })

        ;; Create serial number lookup
        (map-set serial-to-id serial-number new-id)

        ;; Initialize transfer count
        (map-set component-transfers new-id u0)

        ;; Update manufacturer stats
        (match manufacturer-data
            mfr-data
                (map-set manufacturers tx-sender
                    (merge mfr-data { components-registered: (+ (get components-registered mfr-data) u1) }))
            true
        )

        ;; Update total components
        (var-set total-components (+ (var-get total-components) u1))

        (ok new-id)
    )
)

;; Transfer component ownership (supply chain movement)
(define-public (transfer-component
    (component-id uint)
    (new-owner principal)
    (location-hash (buff 32))
    (notes (string-ascii 128)))

    (let (
        (component (unwrap! (map-get? components component-id) ERR-COMPONENT-NOT-FOUND))
        (current-transfers (default-to u0 (map-get? component-transfers component-id)))
    )
        ;; Verify caller is current owner
        (asserts! (is-eq tx-sender (get current-owner component)) ERR-NOT-AUTHORIZED)

        ;; Verify component is not flagged as counterfeit
        (asserts! (not (is-eq (get status component) STATUS-FLAGGED-COUNTERFEIT)) ERR-COMPONENT-FLAGGED)

        ;; Verify not transferring to self
        (asserts! (not (is-eq tx-sender new-owner)) ERR-INVALID-TRANSFER)

        ;; Record custody chain entry
        (map-set custody-chain
            { component-id: component-id, transfer-index: current-transfers }
            {
                from: tx-sender,
                to: new-owner,
                timestamp: stacks-block-height,
                location-hash: location-hash,
                notes: notes
            }
        )

        ;; Update component ownership and status
        (map-set components component-id
            (merge component {
                current-owner: new-owner,
                status: STATUS-IN-TRANSIT
            })
        )

        ;; Increment transfer count
        (map-set component-transfers component-id (+ current-transfers u1))

        (ok true)
    )
)

;; Update component status (by current owner)
(define-public (update-component-status (component-id uint) (new-status uint))
    (let (
        (component (unwrap! (map-get? components component-id) ERR-COMPONENT-NOT-FOUND))
    )
        ;; Verify caller is current owner
        (asserts! (is-eq tx-sender (get current-owner component)) ERR-NOT-AUTHORIZED)

        ;; Verify valid status (1-4, status 5 is reserved for flagging)
        (asserts! (and (>= new-status u1) (<= new-status u4)) ERR-INVALID-STATUS)

        ;; Verify component is not already flagged
        (asserts! (not (is-eq (get status component) STATUS-FLAGGED-COUNTERFEIT)) ERR-COMPONENT-FLAGGED)

        ;; Update status
        (map-set components component-id
            (merge component { status: new-status })
        )

        (ok true)
    )
)

;; Verify component authenticity (by authorized verifiers or contract owner)
(define-public (verify-component
    (component-id uint)
    (is-authentic bool)
    (verification-notes (string-ascii 256)))

    (let (
        (component (unwrap! (map-get? components component-id) ERR-COMPONENT-NOT-FOUND))
    )
        ;; Verify caller is authorized verifier or contract owner
        (asserts! (or (is-authorized-verifier tx-sender) (is-contract-owner)) ERR-NOT-AUTHORIZED)

        ;; Record verification
        (map-set verifications
            { component-id: component-id, verifier: tx-sender }
            {
                verified-at: stacks-block-height,
                is-authentic: is-authentic,
                verification-notes: verification-notes
            }
        )

        ;; If not authentic, flag the component
        (if (not is-authentic)
            (map-set components component-id
                (merge component { status: STATUS-FLAGGED-COUNTERFEIT })
            )
            true
        )

        (ok true)
    )
)

;; Flag component as potentially counterfeit (by manufacturer or contract owner)
(define-public (flag-counterfeit (component-id uint) (reason (string-ascii 256)))
    (let (
        (component (unwrap! (map-get? components component-id) ERR-COMPONENT-NOT-FOUND))
    )
        ;; Only manufacturer of the component or contract owner can flag
        (asserts! (or
            (is-eq tx-sender (get manufacturer component))
            (is-contract-owner)
        ) ERR-NOT-AUTHORIZED)

        ;; Update status to flagged
        (map-set components component-id
            (merge component { status: STATUS-FLAGGED-COUNTERFEIT })
        )

        ;; Record as verification
        (map-set verifications
            { component-id: component-id, verifier: tx-sender }
            {
                verified-at: stacks-block-height,
                is-authentic: false,
                verification-notes: reason
            }
        )

        (ok true)
    )
)

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get component details by ID
(define-read-only (get-component (component-id uint))
    (map-get? components component-id)
)

;; Get component ID by serial number
(define-read-only (get-component-by-serial (serial-number (string-ascii 64)))
    (match (map-get? serial-to-id serial-number)
        id (map-get? components id)
        none
    )
)

;; Get component ID from serial number
(define-read-only (get-id-from-serial (serial-number (string-ascii 64)))
    (map-get? serial-to-id serial-number)
)

;; Get manufacturer details
(define-read-only (get-manufacturer (manufacturer principal))
    (map-get? manufacturers manufacturer)
)

;; Get verifier details
(define-read-only (get-verifier (verifier principal))
    (map-get? authorized-verifiers verifier)
)

;; Get specific custody chain entry
(define-read-only (get-custody-entry (component-id uint) (transfer-index uint))
    (map-get? custody-chain { component-id: component-id, transfer-index: transfer-index })
)

;; Get number of transfers for a component
(define-read-only (get-transfer-count (component-id uint))
    (default-to u0 (map-get? component-transfers component-id))
)

;; Get verification record
(define-read-only (get-verification (component-id uint) (verifier principal))
    (map-get? verifications { component-id: component-id, verifier: verifier })
)

;; Check if component is authentic (not flagged)
(define-read-only (is-component-authentic (component-id uint))
    (match (map-get? components component-id)
        component (not (is-eq (get status component) STATUS-FLAGGED-COUNTERFEIT))
        false
    )
)

;; Get component current status
(define-read-only (get-component-status (component-id uint))
    (match (map-get? components component-id)
        component (some (get status component))
        none
    )
)

;; Get total registered components
(define-read-only (get-total-components)
    (var-get total-components)
)

;; Get total registered manufacturers
(define-read-only (get-total-manufacturers)
    (var-get total-manufacturers)
)

;; Check if address is a registered active manufacturer
(define-read-only (check-manufacturer-status (who principal))
    (is-registered-manufacturer who)
)

;; Check if address is an authorized active verifier
(define-read-only (check-verifier-status (who principal))
    (is-authorized-verifier who)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    CONTRACT-OWNER
)

;; Verify component data integrity (compare provided hash with stored hash)
(define-read-only (verify-data-integrity (component-id uint) (provided-hash (buff 32)))
    (match (map-get? components component-id)
        component (is-eq (get data-hash component) provided-hash)
        false
    )
)
