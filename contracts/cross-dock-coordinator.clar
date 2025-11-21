;; title: cross-dock-coordinator
;; version: 1.0.0
;; summary: Coordinates shipments through a decentralized cross-docking network.
;; description:
;;   This contract models a simplified cross-docking logistics network.
;;   It tracks facilities, shipments, status transitions, and basic
;;   settlement balances between facility operators.
;;
;;   Design constraints:
;;   - No traits.
;;   - No cross-contract calls.
;;   - Focused on clarity and correctness over complexity.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; error codes
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-constant ERR_UNAUTHORIZED u100)
(define-constant ERR_FACILITY_EXISTS u101)
(define-constant ERR_FACILITY_UNKNOWN u102)
(define-constant ERR_SHIPMENT_UNKNOWN u103)
(define-constant ERR_INVALID_STATUS u104)
(define-constant ERR_ALREADY_ASSIGNED u105)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; status codes
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-constant STATUS_CREATED   u0)
(define-constant STATUS_ASSIGNED  u1)
(define-constant STATUS_ARRIVED   u2)
(define-constant STATUS_PROCESSED u3)
(define-constant STATUS_DEPARTED  u4)
(define-constant STATUS_DELIVERED u5)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; data vars
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-data-var next-facility-id uint u1)
(define-data-var next-shipment-id uint u1)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; data maps
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; facilities are keyed by a numeric id
(define-map facilities
  { id: uint }
  { operator: principal,
    name: (string-ascii 64),
    capacity: uint,
    active: bool })

;; shipments are keyed by a numeric id
(define-map shipments
  { id: uint }
  { owner: principal,
    origin: (string-ascii 64),
    destination: (string-ascii 64),
    size: uint,
    status: uint,
    assigned-facility: (optional uint) })

;; utilization counters per facility and time-slot bucket
;; time-bucket can be an external index (e.g. day or hour id)
(define-map facility-utilization
  { facility-id: uint, time-bucket: uint }
  { shipments-handled: uint })

;; simple settlement balances between facility operators
;; key: facility-operator principal
(define-map operator-balances
  { operator: principal }
  { credits: uint })

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; helpers
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-private (is-sender (who principal))
  (is-eq tx-sender who))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; public functions: facility management
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-public (register-facility (name (string-ascii 64)) (capacity uint))
  (let
    ((fid (var-get next-facility-id))
     (operator tx-sender))
    (if (is-some (map-get? facilities { id: fid }))
        (err ERR_FACILITY_EXISTS)
        (begin
          (map-set facilities
            { id: fid }
            {
              operator: operator,
              name: name,
              capacity: capacity,
              active: true
            })
          (var-set next-facility-id (+ fid u1))
          (ok fid)))))

(define-public (deactivate-facility (facility-id uint))
  (match (map-get? facilities { id: facility-id })
    facility
    (if (not (is-sender (get operator facility)))
        (err ERR_UNAUTHORIZED)
        (begin
          (map-set facilities
            { id: facility-id }
            {
              operator: (get operator facility),
              name: (get name facility),
              capacity: (get capacity facility),
              active: false
            })
          (ok true)))
    (err ERR_FACILITY_UNKNOWN)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; public functions: shipment lifecycle
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-public (register-shipment
    (origin (string-ascii 64))
    (destination (string-ascii 64))
    (size uint))
  (let
    ((sid (var-get next-shipment-id))
     (owner tx-sender))
    (begin
      (map-set shipments
        { id: sid }
        {
          owner: owner,
          origin: origin,
          destination: destination,
          size: size,
          status: STATUS_CREATED,
          assigned-facility: none
        })
      (var-set next-shipment-id (+ sid u1))
      (ok sid))))

(define-public (assign-shipment
    (shipment-id uint)
    (facility-id uint))
  (match (map-get? shipments { id: shipment-id })
    shipment
    (match (map-get? facilities { id: facility-id })
      facility
      (if (not (is-sender (get owner shipment)))
          (err ERR_UNAUTHORIZED)
          (if (is-some (get assigned-facility shipment))
              (err ERR_ALREADY_ASSIGNED)
              (begin
                (map-set shipments
                  { id: shipment-id }
                  {
                    owner: (get owner shipment),
                    origin: (get origin shipment),
                    destination: (get destination shipment),
                    size: (get size shipment),
                    status: STATUS_ASSIGNED,
                    assigned-facility: (some facility-id)
                  })
                (ok true))))
      (err ERR_FACILITY_UNKNOWN))
    (err ERR_SHIPMENT_UNKNOWN)))

(define-public (update-status
    (shipment-id uint)
    (new-status uint)
    (time-bucket uint))
  (match (map-get? shipments { id: shipment-id })
    shipment
    (match (get assigned-facility shipment) fid
      (if (or (is-eq new-status STATUS_ARRIVED)
              (is-eq new-status STATUS_PROCESSED)
              (is-eq new-status STATUS_DEPARTED)
              (is-eq new-status STATUS_DELIVERED))
          (begin
            (update-facility-utilization fid time-bucket)
            (update-operator-credits fid)
            (map-set shipments
              { id: shipment-id }
              {
                owner: (get owner shipment),
                origin: (get origin shipment),
                destination: (get destination shipment),
                size: (get size shipment),
                status: new-status,
                assigned-facility: (some fid)
              })
            (ok true))
          (err ERR_INVALID_STATUS))
      (err ERR_INVALID_STATUS))
    (err ERR_SHIPMENT_UNKNOWN)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; read-only views
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-read-only (get-facility-by-id (facility-id uint))
  (map-get? facilities { id: facility-id }))

(define-read-only (get-shipment-by-id (shipment-id uint))
  (map-get? shipments { id: shipment-id }))

(define-read-only (get-utilization
    (facility-id uint)
    (time-bucket uint))
  (default-to { shipments-handled: u0 }
    (map-get? facility-utilization
      { facility-id: facility-id, time-bucket: time-bucket })))

(define-read-only (get-operator-credits (operator principal))
  (default-to { credits: u0 }
    (map-get? operator-balances { operator: operator })))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; private helpers for utilization and settlement
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-private (update-facility-utilization
    (facility-id uint)
    (time-bucket uint))
  (let
    ((current (map-get? facility-utilization
                 { facility-id: facility-id, time-bucket: time-bucket })))
    (match current existing
      (begin
        (map-set facility-utilization
          { facility-id: facility-id, time-bucket: time-bucket }
          { shipments-handled: (+ (get shipments-handled existing) u1) })
        true)
      (begin
        (map-set facility-utilization
          { facility-id: facility-id, time-bucket: time-bucket }
          { shipments-handled: u1 })
        true))))

(define-private (update-operator-credits (facility-id uint))
  (match (map-get? facilities { id: facility-id })
    facility
    (let
      ((op (get operator facility))
       (current (map-get? operator-balances { operator: (get operator facility) })))
      (match current existing
        (begin
          (map-set operator-balances
            { operator: op }
            { credits: (+ (get credits existing) u1) })
          true)
        (begin
          (map-set operator-balances
            { operator: op }
            { credits: u1 })
          true)))
    false))

