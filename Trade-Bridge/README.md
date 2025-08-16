# Decentralized E-Commerce Marketplace Smart Contract

A comprehensive blockchain-based marketplace platform built on the Stacks blockchain that enables secure peer-to-peer commerce with automated order processing, inventory management, payment handling, dispute resolution, and an integrated review system.

## Overview

This smart contract implements a fully-featured decentralized marketplace where sellers can list products, buyers can place orders, and the platform automatically handles payments, fees, and order fulfillment. The contract includes built-in security measures, refund mechanisms, and administrative controls.

## Key Features

### Core Marketplace Functions
- **Product Management**: Create, update, activate/deactivate products
- **Order Processing**: Automated order placement, fulfillment, and cancellation
- **Payment Handling**: Secure STX transfers with automated fee collection
- **Inventory Tracking**: Real-time stock management and sales metrics
- **Review System**: Customer ratings and feedback for products
- **Refund System**: Time-limited refund requests for fulfilled orders

### Security & Administration
- **Access Control**: Role-based permissions for buyers, sellers, and marketplace owner
- **Emergency Functions**: Administrative order cancellation and marketplace pause
- **Fee Management**: Configurable platform fees with maximum limits
- **Validation**: Comprehensive input validation and error handling

## Smart Contract Architecture

### Constants
- **Maximum Platform Fee**: 10% (1000 basis points)
- **Refund Window**: 100 blocks after order fulfillment
- **Rating Range**: 1-5 stars
- **Product Limits**: 100 products per seller, 500 orders per buyer

### Data Structures

#### Products
```clarity
{
    product-name: (string-ascii 50),
    product-description: (string-ascii 200),
    unit-price: uint,
    available-stock: uint,
    seller-address: principal,
    is-active: bool,
    total-units-sold: uint,
    creation-timestamp: uint
}
```

#### Orders
```clarity
{
    ordered-product-id: uint,
    buyer-address: principal,
    ordered-quantity: uint,
    total-order-value: uint,
    order-status: (string-ascii 20), // "pending", "fulfilled", "cancelled", "refunded"
    order-creation-time: uint,
    order-fulfillment-time: (optional uint),
    delivery-address: (string-ascii 100),
    platform-fee-amount: uint
}
```

#### Reviews
```clarity
{
    customer-rating: uint,
    review-comment: (string-ascii 200),
    review-timestamp: uint
}
```

## Core Functions

### Product Management

#### `create-marketplace-product`
Creates a new product listing in the marketplace.
- **Parameters**: product-name, product-description, unit-price, initial-stock
- **Returns**: Product ID
- **Access**: Any user can create products

#### `update-product-inventory`
Updates the available stock for an existing product.
- **Parameters**: product-identifier, new-stock-amount
- **Access**: Product seller only

#### `update-product-pricing`
Modifies the unit price of an existing product.
- **Parameters**: product-identifier, new-unit-price
- **Access**: Product seller only

#### `deactivate-marketplace-product` / `reactivate-marketplace-product`
Controls product visibility and availability.
- **Parameters**: product-identifier
- **Access**: Product seller only

### Order Processing

#### `place-customer-order`
Places a new order for a product with automatic payment processing.
- **Parameters**: product-identifier, desired-quantity, delivery-address
- **Returns**: Order ID
- **Payment**: Automatically transfers STX from buyer to contract

#### `fulfill-customer-order`
Marks an order as fulfilled and releases payment to seller.
- **Parameters**: order-identifier
- **Access**: Product seller only
- **Payment**: Transfers seller portion (minus platform fee) to seller

#### `cancel-customer-order`
Cancels a pending order with full refund.
- **Parameters**: order-identifier
- **Access**: Order buyer only
- **Payment**: Returns full payment to buyer

#### `request-order-refund`
Requests refund for a fulfilled order within the refund window.
- **Parameters**: order-identifier
- **Access**: Order buyer only
- **Limitation**: Must be within 100 blocks of fulfillment

### Review System

#### `submit-product-review`
Submits a rating and review for a purchased product.
- **Parameters**: product-identifier, customer-rating (1-5), review-comment
- **Access**: Any user

### Administrative Functions

#### `update-marketplace-fee-rate`
Updates the platform fee percentage.
- **Parameters**: new-fee-basis-points
- **Access**: Marketplace owner only
- **Limitation**: Cannot exceed 10%

#### `pause-marketplace-operations` / `resume-marketplace-operations`
Controls marketplace availability.
- **Access**: Marketplace owner only

#### `withdraw-accumulated-platform-fees`
Withdraws collected platform fees.
- **Access**: Marketplace owner only
- **Returns**: Amount withdrawn

#### `emergency-cancel-order`
Emergency order cancellation by marketplace owner.
- **Parameters**: order-identifier
- **Access**: Marketplace owner only

## Query Functions (Read-Only)

- `get-marketplace-product-details(product-id)`: Retrieve product information
- `get-customer-order-details(order-id)`: Retrieve order information
- `get-buyer-purchase-history(buyer-address)`: List buyer's orders
- `get-seller-product-listings(seller-address)`: List seller's products
- `get-current-platform-fee-rate()`: Current fee percentage
- `get-total-accumulated-fees()`: Total platform fees collected
- `is-marketplace-currently-paused()`: Marketplace status
- `get-product-review-by-customer(product-id, reviewer)`: Specific review
- `get-next-product-id()` / `get-next-order-id()`: Next available IDs

## Error Codes

| Code | Description |
|------|-------------|
| 100 | Owner only function |
| 101 | Invalid product price |
| 102 | Invalid order quantity |
| 103 | Product not found |
| 104 | Order not found |
| 105 | Insufficient buyer funds |
| 106 | Insufficient product stock |
| 107 | Order already fulfilled |
| 108 | Order already cancelled |
| 109 | Unauthorized access |
| 110 | Invalid order status |
| 111 | Product already exists |
| 112 | Invalid shipping address |
| 113 | Refund processing failed |
| 114 | Invalid review rating |
| 115 | Marketplace paused |
| 116 | Invalid fee percentage |
| 117 | Maximum list size exceeded |
| 118 | No fees to withdraw |
| 119 | Invalid input parameters |
| 120 | Product inactive |
| 121 | Refund window expired |

## Usage Examples

### Creating a Product
```clarity
(contract-call? .marketplace create-marketplace-product 
    "Digital Art NFT" 
    "Beautiful digital artwork collection piece" 
    u1000000 
    u5)
```

### Placing an Order
```clarity
(contract-call? .marketplace place-customer-order 
    u1 
    u2 
    "123 Main St, City, State 12345")
```

### Fulfilling an Order
```clarity
(contract-call? .marketplace fulfill-customer-order u1)
```

### Submitting a Review
```clarity
(contract-call? .marketplace submit-product-review 
    u1 
    u5 
    "Excellent product, fast delivery!")
```

## Security Considerations

- **Payment Security**: All payments are held in contract escrow until fulfillment
- **Access Control**: Strict validation of user permissions for all operations
- **Input Validation**: Comprehensive parameter checking to prevent invalid states
- **Emergency Controls**: Owner can pause marketplace and cancel orders if needed
- **Refund Protection**: Limited refund window prevents abuse

## Fee Structure

- **Default Platform Fee**: 2.5% of order value
- **Maximum Platform Fee**: 10% of order value
- **Fee Collection**: Automatic collection during order placement
- **Fee Distribution**: Sellers receive order value minus platform fee

## Limitations

- **Product Limit**: 100 products per seller
- **Order Limit**: 500 orders per buyer  
- **String Limits**: Product names (50 chars), descriptions (200 chars)
- **Refund Window**: 100 blocks after fulfillment
- **Currency**: STX tokens only