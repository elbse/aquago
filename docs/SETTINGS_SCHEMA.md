# AquaGo Settings Schema

## settings/station

| Field | Type | Meaning |
|---|---|---|
| `name` | string | Station display name |
| `address` | string | Station address |
| `phone` | string | Station contact number |
| `email` | string (optional) | Station email |
| `hours` | map | Keys `mon` through `sun`; value `{open, close, closed}` |
| `products` | array | Ordered by `kProducts`; each `{price, available}` |
| `deliveryFee` | integer | Standard delivery fee, 0-1000 |
| `freeDeliveryMinGallons` | integer | Minimum gallons for free delivery; 0 disables |

## users/{uid}

Shared profile fields:

- `name`, `phone`, `email`, `address`, `role`, `createdAt`
- `defaultPayment`: `cash` or `gcash`
- `gcashNumber`: normalized Philippine mobile number
- `preferences`: `{orderUpdates: bool, promotions: bool}`
- `active`: rider account status (default true)
- `onDuty`: rider availability
- `vehicle`, `plateNumber`
- `emergencyContactName`, `emergencyContactPhone`

## users/{uid}/addresses/{addressId}

- `label`: `Home`, `Work`, or `Other`
- `address`: string
- `isDefault`: boolean
- `createdAt`: Firestore timestamp
- `latitude`, `longitude`: reserved nullable map coordinates
