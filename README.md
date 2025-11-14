# P2P Energy Trading Smart Contract

A secure, decentralized marketplace for peer-to-peer energy trading on the Stacks blockchain with automated escrow, reputation tracking, and dispute resolution.

## 🌟 Overview

This Clarity smart contract enables direct energy trading between producers and consumers, eliminating intermediaries while ensuring security through automated escrow protection and a reputation-based trust system.

## ⚡ Key Features

### 1. **Decentralized Energy Marketplace**
- Create energy listings with custom pricing and energy types
- Real-time availability tracking
- Support for multiple energy sources (solar, wind, hydro, etc.)
- Dynamic listing management (update prices, toggle active status)

### 2. **Automated Escrow Protection**
- Buyer funds locked in contract until delivery confirmation
- Automatic payment release upon buyer confirmation
- 2% platform fee automatically calculated and collected
- Full refund available through trade cancellation
- Protection against self-trading

### 3. **Reputation System**
- Starting score: 100 points for all users
- Sellers earn +5 points per successful trade
- Buyers earn +2 points per completed purchase
- Track total energy bought/sold
- View active and historical trade statistics

### 4. **Dispute Resolution**
- 24-hour window (~144 blocks) to raise disputes
- Both buyers and sellers can initiate disputes
- Contract owner mediates with documented reasoning
- Flexible resolution: refund buyer or pay seller
- Transparent on-chain dispute records

### 5. **Complete Trade Lifecycle**
- **Pending**: Trade created, funds escrowed
- **Completed**: Buyer confirmed, payment released
- **Cancelled**: Buyer cancelled, full refund issued
- **Disputed**: Conflict raised, awaiting resolution
- **Resolved**: Dispute settled by owner

## 📋 Contract Functions

### Read-Only Functions

```clarity
;; Get listing details
(get-listing (listing-id uint))

;; Get trade information
(get-trade (trade-id uint))

;; Get user profile with reputation and stats
(get-user-profile (user principal))

;; Check escrowed amount for a trade
(get-escrow-balance (trade-id uint))

;; Get current platform fee percentage
(get-platform-fee-percent)

;; Calculate total cost including platform fee
(calculate-total-cost (energy-amount uint) (price-per-unit uint))
```

### Public Functions

#### For Energy Sellers

```clarity
;; Create a new energy listing
(create-listing (energy-amount uint) (price-per-unit uint) (energy-type (string-ascii 20)))
;; Example: (contract-call? .p2p-energy create-listing u1000 u50 "solar")

;; Update existing listing
(update-listing (listing-id uint) (new-price uint) (active bool))
;; Example: (contract-call? .p2p-energy update-listing u1 u45 true)
```

#### For Energy Buyers

```clarity
;; Purchase energy (funds automatically escrowed)
(buy-energy (listing-id uint) (energy-amount uint))
;; Example: (contract-call? .p2p-energy buy-energy u1 u100)

;; Confirm energy delivery (releases payment to seller)
(confirm-delivery (trade-id uint))
;; Example: (contract-call? .p2p-energy confirm-delivery u1)

;; Cancel pending trade (full refund)
(cancel-trade (trade-id uint))
;; Example: (contract-call? .p2p-energy cancel-trade u1)
```

#### Dispute Management

```clarity
;; Raise a dispute (buyer or seller)
(raise-dispute (trade-id uint) (reason (string-ascii 200)))
;; Example: (contract-call? .p2p-energy raise-dispute u1 "Energy not delivered")

;; Resolve dispute (owner only)
(resolve-dispute (trade-id uint) (refund-buyer bool) (resolution (string-ascii 200)))
```

#### Administrative (Owner Only)

```clarity
;; Set platform fee (max 10%)
(set-platform-fee (new-fee uint))

;; Withdraw accumulated platform fees
(withdraw-fees (amount uint))
```

## 🔒 Security Features

| Feature | Description |
|---------|-------------|
| **Escrow Protection** | All payments held in contract until delivery confirmed |
| **Authorization Checks** | Every function validates caller permissions |
| **Self-Trade Prevention** | Users cannot buy their own energy listings |
| **Status Validation** | Prevents invalid state transitions |
| **Input Validation** | All amounts and strings validated before processing |
| **Time-Locked Disputes** | 24-hour window prevents stale dispute claims |
| **Owner-Only Admin** | Critical functions restricted to contract owner |

## 💰 Economic Model

### Platform Fee Structure
- **Current Fee**: 2% of transaction value
- **Maximum Fee**: 10% (owner adjustable)
- **Fee Calculation**: Applied to base cost before seller payment

### Transaction Example

```
Listing: 100 kWh @ 50 STX per kWh
═══════════════════════════════════════
Base Cost:        100 × 50 = 5,000 STX
Platform Fee (2%): 5,000 × 0.02 = 100 STX
─────────────────────────────────────
Buyer Pays:       5,100 STX
Seller Receives:  5,000 STX
Platform Earns:   100 STX
```

## 🚀 Usage Workflow

### Complete Trade Flow

```
1. SELLER: Create Listing
   └─> (create-listing u1000 u50 "solar")
   └─> Returns listing-id: u1

2. BUYER: Purchase Energy
   └─> (buy-energy u1 u100)
   └─> 5,100 STX escrowed
   └─> Returns trade-id: u1
   └─> Listing availability: 1000 → 900 kWh

3. SELLER: Delivers Energy
   └─> (Off-chain energy delivery)

4. BUYER: Confirm Delivery
   └─> (confirm-delivery u1)
   └─> 5,000 STX released to seller
   └─> 100 STX retained as platform fee
   └─> Both parties gain reputation points
   └─> Seller: +5 points
   └─> Buyer: +2 points
```

### Dispute Scenario

```
1. Issue Occurs
   └─> Energy not delivered or quality dispute

2. BUYER/SELLER: Raise Dispute
   └─> (raise-dispute u1 "Energy not delivered as promised")
   └─> Trade status: pending → disputed
   └─> Funds remain in escrow

3. OWNER: Investigate & Resolve
   └─> Review evidence from both parties
   └─> (resolve-dispute u1 true "Insufficient proof of delivery")
   └─> If refund-buyer = true: Full refund to buyer
   └─> If refund-buyer = false: Payment to seller
```

## ⚠️ Error Codes

| Code | Constant | When It Occurs |
|------|----------|----------------|
| `u100` | `err-owner-only` | Non-owner calls admin function |
| `u101` | `err-not-found` | Listing, trade, or profile doesn't exist |
| `u102` | `err-unauthorized` | User not authorized for action |
| `u103` | `err-invalid-amount` | Zero or negative amount, or empty string |
| `u104` | `err-insufficient-balance` | Not enough STX for transaction |
| `u105` | `err-listing-inactive` | Attempting to buy from inactive listing |
| `u106` | `err-already-exists` | Resource already exists |
| `u107` | `err-invalid-status` | Action not allowed in current trade status |
| `u108` | `err-self-trade` | User attempting to buy own listing |
| `u109` | `err-dispute-window-closed` | Dispute raised after 24-hour window |

## 📊 Data Structures

### Energy Listing
```clarity
{
  seller: principal,           // Listing owner
  energy-amount: uint,         // Total kWh available
  price-per-unit: uint,        // Price in STX per kWh
  available-amount: uint,      // Remaining kWh
  energy-type: string-ascii,   // "solar", "wind", etc.
  active: bool,                // Can accept new trades
  created-at: uint             // Block height
}
```

### Trade Record
```clarity
{
  listing-id: uint,            // Reference to listing
  buyer: principal,            // Buyer address
  seller: principal,           // Seller address
  energy-amount: uint,         // kWh purchased
  total-price: uint,           // Including platform fee
  status: string-ascii,        // "pending", "completed", etc.
  created-at: uint,            // Block height
  completed-at: optional uint, // Completion block height
  escrowed: bool               // Funds currently held
}
```

### User Profile
```clarity
{
  total-energy-sold: uint,     // Cumulative kWh sold
  total-energy-bought: uint,   // Cumulative kWh bought
  reputation-score: uint,      // Starts at 100
  active-trades: uint,         // Current pending trades
  total-trades: uint           // Lifetime completed trades
}
```

## 🎯 Use Cases

### 1. **Residential Solar Trading**
Homeowners with rooftop solar panels sell excess daytime energy to neighbors, monetizing their renewable investment.

### 2. **Community Microgrids**
Local communities create self-sufficient energy networks, trading renewable energy within neighborhoods.

### 3. **Business Energy Arbitrage**
Commercial solar installations sell peak-hour surplus at premium prices during high-demand periods.

### 4. **EV Charging Networks**
Electric vehicle charging stations trade energy based on real-time availability and demand.

### 5. **Green Energy Markets**
Environmentally-conscious consumers pay premium prices for verified renewable energy from specific sources.

## 📈 Best Practices

### For Sellers
✅ Set competitive prices based on market rates  
✅ Maintain high reputation through reliable delivery  
✅ Update listing availability promptly  
✅ Respond to disputes with documented evidence  
✅ Deactivate listings when unable to fulfill orders  

### For Buyers
✅ Check seller reputation before purchasing  
✅ Confirm delivery within 24 hours  
✅ Raise disputes promptly if issues occur  
✅ Cancel unwanted trades quickly  
✅ Build reputation through consistent participation  

### For Contract Owner
✅ Resolve disputes fairly and transparently  
✅ Document resolution reasoning clearly  
✅ Monitor platform for suspicious activity  
✅ Adjust fees based on market conditions  
✅ Withdraw fees regularly for operations  

## 🔧 Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Contract Size**: 269 lines
- **Dispute Window**: ~144 blocks (~24 hours)
- **Initial Reputation**: 100 points
- **Default Platform Fee**: 2%
- **Maximum Platform Fee**: 10%
- **String Validations**: All inputs checked for empty strings

## 🛡️ Security Considerations

### Implemented Protections
- ✅ Escrow isolation per trade
- ✅ Atomic fund transfers
- ✅ Role-based access control
- ✅ Input validation on all parameters
- ✅ Status-based state machines
- ✅ Time-locked operations
- ✅ Self-trade prevention

### Known Limitations
- ⚠️ No physical delivery verification (requires external oracles)
- ⚠️ Centralized dispute resolution (owner-mediated)
- ⚠️ Fixed 24-hour dispute window
- ⚠️ No multi-signature admin controls

## 🚧 Future Enhancements

**Phase 1**: Oracle integration for automated delivery verification  
**Phase 2**: Multi-token support (stablecoins, energy tokens)  
**Phase 3**: DAO-based governance for dispute resolution  
**Phase 4**: Time-based delivery scheduling  
**Phase 5**: Integration with IoT smart meters  
