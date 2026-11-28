# AquaGo Order Lifecycle

## Purpose

This document defines the single allowed order lifecycle for customers, owners,
and riders. Screens may display or initiate actions, but the lifecycle rules are
the authority for whether an action is permitted.

The current app model is `Order` with `OrderStatus`, `PaymentMethod`,
`customerId`, and `riderId`. `OrderStatus.outForDelivery` is serialized as
`out_for_delivery`; the other statuses use their lower-camel names. Delivery
photo presence is represented by a non-empty `DeliveryProof.photoPath`.

**Persistence note:** `AppStore` currently holds orders in memory. It does not
write order changes or snapshots to Firestore. The field effects below define
the order data that changes; they are also the fields a future Firestore write
or listener should represent.

## Statuses

| Status | Meaning |
| --- | --- |
| `pending` | The customer placed the order; the station has not accepted it. |
| `accepted` | The owner accepted the order. |
| `preparing` | The station is preparing the order. |
| `outForDelivery` | The assigned rider has picked up the order and is delivering it. |
| `delivered` | Delivery was completed and valid proof was recorded. |
| `cancelled` | The order was cancelled before delivery. |

## Allowed transitions

| From | To | Who may do it | Extra preconditions |
| --- | --- | --- | --- |
| `pending` | `accepted` | Owner | None |
| `pending` | `cancelled` | Owner or owning customer | Customer must own the order |
| `accepted` | `preparing` | Owner | None |
| `accepted` | `cancelled` | Owner | None |
| `preparing` | `cancelled` | Owner | None |
| `preparing` | `outForDelivery` | Assigned rider | `order.riderId == user.uid` |
| `outForDelivery` | `delivered` | Assigned rider | Assigned rider and valid proof |
| `delivered`, `cancelled` | None | Nobody | Terminal states |

Skipped steps, backwards transitions, repeated delivery, and all other
transitions are rejected.

```text
pending ──owner accepts──> accepted ──owner starts──> preparing
   │                            │                         │
   │                            │                         ├──owner cancels──> cancelled
   │                            ├──owner cancels──> cancelled
   └──owner/customer cancels──> cancelled                └──assigned rider──> outForDelivery
                                                                          │
                                                                          └──valid proof──> delivered
```

## Rider assignment

- Only an owner may assign or reassign a rider.
- Assignment is allowed only while the order is `accepted` or `preparing`.
- The selected person must be an existing `UserProfile` whose role is `rider`
  and whose UID is non-empty.
- Assignment changes `rider` and `riderId`; it does not change status or add a
  status timeline entry.

## Proof of delivery

Proof is valid only when all of the following hold:

- A photo was captured (`photoPath` is non-null and non-empty).
- `receivedBy` is not empty after trimming whitespace.
- For cash orders, `cashCollected` is true. GCash orders do not require cash
  collection.
- `gallonsReturned` is zero or greater.

## Role visibility and actions

- **Customer:** sees their own orders, tracking, history, and delivery proof.
  They may cancel only their own `pending` order; the cancel action disappears
  after it leaves `pending`.
- **Owner:** sees the order queue and order details. They may accept or cancel
  a pending order, start preparation after acceptance, cancel accepted or
  preparing orders, and assign/reassign a rider while accepted or preparing.
- **Rider:** sees orders assigned to their UID. They may start delivery while
  the order is preparing and complete it while out for delivery, subject to
  proof validation.
- **Terminal orders:** delivered and cancelled orders expose no lifecycle
  actions.

## Data written by transitions

Each successful status transition updates `Order.status` and adds the current
time to `Order.timeline` under the new status. In serialized form, the keys
are the status JSON values (for example, `timeline.out_for_delivery`).

| Action | Fields changed |
| --- | --- |
| Accept, prepare, cancel, start delivery | `status`; `timeline.<new status>` |
| Assign/reassign rider | `rider`; `riderId` |
| Complete delivery | `status`; `timeline.delivered`; `proof` containing `photoPath`, `receivedBy`, `deliveredAt`, `cashCollected`, `gallonsReturned`, and `note` |

The in-memory store also updates its delivery/sales/gallon counters when a
delivery succeeds. No Firestore order write currently exists; a future
Firestore implementation must persist the same validated changes atomically
where multiple fields change together.

## Audit of existing behavior

- `OrderActions`: already filtered owner pending/accepted/preparing actions,
  but it previously called lifecycle logic directly and mixed role and rider
  assignment checks. It now uses `allowedNext` and `canAssignRider`.
- `DeliveryDetailsScreen`/`DeliveryDetails`: both used lifecycle visibility
  helpers for rider actions but had direct `setStatus` calls. Store checks now
  remain the final authority and lifecycle blocks are surfaced in SnackBars.
- `ProofOfDeliveryScreen`: already validated photo, receiver, and cash locally,
  but delivery remained guarded only in the store. `deliver` now also checks
  the lifecycle, proof, assignment, and terminal-state rules.
- `CustomerCancelOrderButton`/tracking detail: now uses `allowedNext`, while
  `cancelOrder` in `AppStore` routes through the same lifecycle guard.
- Other status assignments found in the app are initialization/demo data only;
  live status mutations are routed through `setStatus`, `cancelOrder`, or
  `deliver`.
