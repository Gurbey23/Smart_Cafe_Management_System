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
- Digital menu and category filtering
- Product customization and size selection
- Add-ons and removable ingredients
- Allergen filtering
- Shopping cart and customer notes
- Simulated card payment
- Digital receipt and order tracking
- AI-powered menu recommendations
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
- Word-prefix product search
- Live table status monitoring
- Table vacating with active order validation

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

## Backend Integration Notes

- Automatic table session extension is currently triggered
  by the active web client.
- Server-side enforcement of table session expiration during
  order creation and payment requires additional backend support.
- Manager table management supports live table monitoring
  and changing eligible tables to VACANT.
- RESERVED and OCCUPIED status updates require additional
  manager API endpoints.
- Stock-related API errors are displayed to customers.
  Detailed cancellation reasons require backend support.
- Savory Bites is used as the frontend display label while
  preserving the original backend category value.

## Developer

Safiye Ataşalan

Frontend Lead - React Web

Sakarya University - Software Engineering
