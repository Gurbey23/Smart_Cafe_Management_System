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
- Table session countdown and one-time extension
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

## Developer

Safiye Ataşalan

Frontend Lead - React Web

Sakarya University - Software Engineering
