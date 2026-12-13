# Container (gallon) tracking

Tracks the station's reusable 5-gallon containers: how many the station owns,
how many customers hold, and who holds them. Counts change automatically at
delivery; the owner corrects them through an audit trail.

## Data model

| Where | Field | Meaning |
|---|---|---|
| `orders/{id}` | `containerOption` | `own`, `borrow` or `buy`, chosen when the order is placed. Missing on orders placed before tracking. |
| `orders/{id}.proof` | `containersDelivered`, `emptiesCollected`, `heldDelta`, `soldDelta` | What the rider recorded and the effect it had. `gallonsReturned` mirrors `emptiesCollected` for older readers. |
| `customers/{uid}` | `heldContainers` | Station containers the customer holds. Falls back to legacy `gallons` until first written. |
| | `ownContainers` | Containers the customer bought. |
| | `lastContainerAt` | Last delivery or adjustment that moved containers. |
| `stats/station` | `totalContainers`, `withCustomers`, `soldTotal`, `lostTotal` | Station totals. `withCustomers` always equals the sum of `heldContainers`. |
| | `openingAdjustmentId` | Set once, by the opening balance. |
| `containerAdjustments/{id}` | `type`, `quantity`, `heldDelta`, `totalDelta`, `lostDelta`, `customerId`, `reason`, `createdBy`, `createdAt` | Owner audit trail. Never changed after it is written. |
| `settings/station.products[i]` | `containerMode` | `refill` (customer picks own or borrow) or `sell` (always buy). |
| `settings/station` | `containerOverdueDays` | Default 14. |

Derived, never stored: available = total - withCustomers; returned today
(today's borrow deliveries plus return adjustments); overdue (held > 0 and no
movement for more than `containerOverdueDays`).

All arithmetic lives in `lib/models/container_ledger.dart`, tested in
`test/container_ledger_test.dart`.

## Orders with several items

An order holds one line per product (`items`: `productIndex`, `quantity`,
`unitPrice`, `containerMode`), with one delivery fee and one rider trip.
Each line snapshots its product's container mode when the order is placed:

- **refill** lines use the order's `containerOption`: `own` or `borrow`.
- **sell** lines are always sold, whatever the option.
- An order with no refill lines has the option `buy`.

The order also stores the totals `quantity`, `refillQuantity` and
`sellQuantity`. Rules check them against the lines.

At delivery the rider enters the refill containers handed over
(1..`refillQuantity`) and, for `borrow`, the empties collected. The number of
sold containers is fixed at `sellQuantity` and is recorded as
`proof.containersSold`. The ledger effect comes from
`computeOrderDeliveryEffect`:

- `heldDelta` = refill delivered − empties (borrow only, otherwise 0)
- `soldDelta` = containers sold

Single-product orders placed before item lists are read as one line. Delivery
treats them as all refill unless their option is `buy`.

## Empty pickup requests

A customer who holds station containers can tap **Return empties** on Home.
This asks a rider to collect them, for the station's pickup fee. The owner
sets the fee in **Settings → Delivery fee settings → Empty pickup fee**
(`settings/station.pickupFee`, default 20).

A pickup is an order with `kind: 'pickup'` and `pickupQuantity` (1..held).
It has no items and no container option, and its delivery fee is the pickup
fee. It goes through the normal flow: the owner assigns a rider, the customer
tracks it, and the rider records a proof with a photo and payment.

The rider enters the empties actually collected, from 0 up to what the
customer holds. 0 means nothing was ready, and the fee is still charged. The
effect comes from `computePickupEffect`:

- `heldDelta` = −collected
- `soldDelta` = 0

A pickup does not increase the customer's `orders` count.

## Delivery transaction (`OrderRepository.deliver`)

```
read order, customers/{order.customerUid}, stats/station   // all reads first
option   = order.containerOption ?? fallback (legacy orders only)
held     = customer.heldContainers ?? customer.gallons ?? 0
effect   = computeDeliveryEffect(option, delivered, empties, held)
           own:    held +0, sold +0
           borrow: held + (delivered - empties), empties <= held + delivered
           buy:    sold + delivered
write proofs/{id}           photo
update order                status delivered, proof {counts, heldDelta, soldDelta}
                            (+ containerOption, legacy orders only)
set customer                orders+1, heldContainers, ownContainers,
                            lastContainerAt (not for own), lastDeliveredOrderId
set stats/station           withCustomers, totalContainers, soldTotal,
                            lastDeliveredOrderId
```

Values are written as absolute numbers computed from the reads. If two
deliveries commit at once, Firestore retries the second against the first's
result, so both are applied.

## Adjustments

| Type | Customer | Effect |
|---|---|---|
| opening | none | sets total (once; must cover what customers hold) |
| purchase | none | total +n |
| loss, damage | required | held -n, withCustomers -n, total -n, lost +n |
| return | required | held -n, withCustomers -n |
| correction | optional | with customer: held ±n; without: total ±n |

A reason is required. Loss, damage, return and negative corrections cannot take
more than the customer holds.

## Rules (`firestore.rules.proposed`, not deployed)

- Rider delivery: the proof's effect must match the option and counts; the
  option can't change; the customer and station documents must be written in
  the same transaction, each moving by exactly the order's `heldDelta` and
  `soldDelta`; held can't go negative; replaying a delivered order is denied.
- Adjustments: owner only, write-once, reason required, effect must match the
  type and quantity, and the station/customer documents must move by it.
  Opening is allowed once.
- Riders can read customers and station totals; customers can read their own
  customer document; a customer can't create their own document with counts.

## Opening balance and starting counts

**Record opening balance** in Gallon tracking lists every customer with a
starting count. Each count is pre-filled from their stored count, or the
legacy `gallons` value. The owner corrects each count, or taps **Set all to
0**. The total must cover the sum of the counts.

Unsure counts can be left at 0. The rider's empties count reveals the real
number on the next delivery, and **Adjust → Correction** fixes the record.

## Migration and deploy order

1. Ship the app. Legacy customers keep working: reads fall back to `gallons`,
   and the first delivery or adjustment writes `heldContainers` from it.
2. Deploy the rules.
3. Owner opens Gallon tracking and records the opening balance. In one
   transaction this writes `heldContainers` on every customer missing it,
   recomputes `withCustomers`, sets `totalContainers`, defaults
   `soldTotal`/`lostTotal`, and deletes the stored `returnedToday`,
   `notReturned`, `lastResetDate` and `heldContainersMigrated`.

Orders delivered before tracking have no `containerOption` and are never
recomputed.
