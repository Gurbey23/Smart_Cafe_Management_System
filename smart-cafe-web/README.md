# Smart Café Management System - Web Frontend

## Overview

The web frontend of the Smart Café Management System provides
customer ordering, AI-assisted menu recommendations, and staff
management interfaces.

The application communicates with the Spring Boot backend
through REST APIs.

## Technologies

- React
- JavaScript
- Vite
- React Router
- CSS
- REST API
- JWT Authentication
- QRCode.react

## Customer Features

- QR code and four-digit table code entry
- Centralized table session countdown
- One-time manual or automatic table session extension
- Animated and dismissible session extension notifications
- Table session validation before ordering and payment
- Payment countdown limited by the remaining table session
- Digital menu and category filtering
- Product customization and size selection
- Exclusive milk option selection
- Add-ons and removable ingredients
- Allergen filtering
- Shopping cart and customer notes
- Stock availability error handling
- Simulated card payment
- Automatic card number and expiration date formatting
- Digital receipt and order tracking
- AI-powered menu recommendations
- Persistent latest AI recommendations during navigation
- AI request validation against the active table session
- Live table availability map

## Barista Features

- Staff authentication
- Live paid order queue
- Product customization details
- Customer notes
- Order status management

## Manager Features

- Daily sales dashboard
- Menu item creation, editing and deletion
- Product availability management
- Inventory and low-stock management
- Product image upload
- Allergen and add-on assignments
- Table QR code management
- Product-name prefix search
- Live table status monitoring
- VACANT, OCCUPIED and RESERVED table status management
- Confirmed force-vacate operation for tables with active orders
- New add-on creation and product assignment

## Installation

Install the project dependencies:

```bash
npm ci
```

Start the development server:

```bash
npm run dev
```

The frontend runs at:

http://localhost:5173

The Spring Boot backend must be running at:

http://localhost:8080

The backend also requires its PostgreSQL database.

## Environment Configuration

Copy `.env.example` to `.env.local` if a custom API
address is needed.

```env
VITE_API_URL=http://localhost:8080
```

## Application Routes

| Route        | Description                  |
| ------------ | ---------------------------- |
| /            | Welcome and table code entry |
| /t/:token    | QR code entry                |
| /menu        | Digital menu                 |
| /menu/:id    | Product details              |
| /cart        | Shopping cart and payment    |
| /orders      | Order tracking               |
| /ai          | AI assistant                 |
| /map         | Live table map               |
| /staff/login | Staff login                  |
| /barista     | Barista panel                |
| /admin       | Manager panel                |

## Table Session Management

- A table session initially lasts five minutes.
- The session can be extended once by three minutes.
- If manual extension has not been used, the active web client
  requests an automatic extension when the initial session ends.
- Customers receive an animated, dismissible notification
  after automatic session extension.
- The payment countdown uses the shorter of the order payment
  window and the remaining table session.
- New orders, payments and AI requests are blocked in the
  web interface after the final table session expires.
- After successful payment, the backend stops the table
  countdown so customers can place additional orders.

## Manager Table Management

Managers can monitor and update table statuses:

- VACANT
- OCCUPIED
- RESERVED

Tables with active orders cannot normally be marked as
VACANT or RESERVED.

Managers can confirm a force-vacate operation when necessary.
Existing order and payment records are preserved.

## Add-on Management

Managers can create new add-ons by specifying:

- Add-on name
- Add-on group
- Extra price
- Availability

New add-ons are retrieved from the backend and can be assigned
to menu products through the product editing form.

Customers can select only one option from the Milk options
group at a time. Other add-on groups retain multiple selection.

## Build and Code Quality

```bash
npm run build
npm run lint
```

## Notes

- Payments are simulated. No real payment processing is used.
- Staff endpoints require JWT authentication.
- Menu, stock, order and table information is retrieved
  from the backend.
- QR codes use the current frontend origin. Access from
  other devices requires a reachable frontend address.
- AI recommendations are stored in browser session storage
  for the current customer, table and allergen preferences.
- The manager dashboard includes the project presentation
  date of December 22, 2026, without modifying actual sales data.

## Backend Integration Notes

- Automatic table session extension is currently triggered
  by the active web client.
- Table session expiration is validated by both the web
  client and backend during order creation and payment.
- The payment countdown uses the shorter of the order
  payment window and the remaining table session.
- Manager table status updates use the authenticated
  PATCH /api/admin/tables/{tableId}/status endpoint.
- Force-vacate requires explicit manager confirmation.
  Existing order and payment records are preserved.
- New add-ons are created through the authenticated
  POST /api/admin/add-ons endpoint.
- Stock-related API errors are displayed to customers.
  Detailed cancellation reasons require backend support.
- Savory Bites is used as the frontend display label while
  preserving the original backend category value.

## Developer

Safiye Ataşalan

Frontend Lead - React Web

Sakarya University - Software Engineering
