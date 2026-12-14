import { useEffect, useState } from "react";
import { Link, useLocation } from "react-router-dom";
import CustomerHeader from "../components/CustomerHeader";
import { getOrders } from "../services/api";
import { getGuestSessionId } from "../services/guestSession";
import "../styles/cart.css";

export default function OrdersPage({ table, cart }) {
  const location = useLocation();
  const receipt = location.state?.receipt;

  const [orders, setOrders] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  const guestSessionId = getGuestSessionId();

  const cartCount = cart.reduce((sum, item) => sum + item.quantity, 0);

  useEffect(() => {
    let active = true;

    async function loadOrders() {
      try {
        const result = await getOrders(guestSessionId, table.tableId);

        if (active) {
          setOrders(result);
          setError("");
        }
      } catch (err) {
        if (active) setError(err.message);
      } finally {
        if (active) setLoading(false);
      }
    }

    loadOrders();

    const interval = setInterval(loadOrders, 3000);

    return () => {
      active = false;
      clearInterval(interval);
    };
  }, [guestSessionId, table.tableId]);

  return (
    <div className="menu-page">
      <CustomerHeader table={table} cartCount={cartCount} />

      <main className="checkout-main">
        <h1>My orders</h1>

        {receipt && (
          <section className="checkout-card receipt-card">
            <div className="success-message">
              Payment successful. Your order has been confirmed.
            </div>

            <h2>Digital receipt</h2>

            <p>Order: {receipt.orderCode}</p>
            <p>Table: {receipt.tableNumber}</p>
            <p>Card: {receipt.maskedCard}</p>
            <p>Payment: {receipt.txStatus}</p>

            {receipt.paidAt && (
              <p>{new Date(receipt.paidAt).toLocaleString()}</p>
            )}

            {receipt.items?.map((item, index) => (
              <div className="summary-row" key={index}>
                <span>
                  {item.quantity} × {item.itemName}
                </span>

                <strong>₺{Number(item.lineTotal).toFixed(2)}</strong>
              </div>
            ))}

            <div className="cart-total">
              <strong>Amount paid</strong>
              <strong>₺{Number(receipt.amount).toFixed(2)}</strong>
            </div>
          </section>
        )}

        {error && <p className="error-message">{error}</p>}

        {loading && <p>Loading orders...</p>}

        {!loading && orders.length === 0 && (
          <section className="checkout-card">
            <h2>No orders yet</h2>
            <p>Your orders will appear here.</p>
            <Link to="/menu" className="dark-button">
              Explore menu
            </Link>
          </section>
        )}

        <div className="order-list">
          {orders.map((order) => (
            <article key={order.orderId} className="checkout-card">
              <div className="order-heading">
                <h3>#{order.orderCode}</h3>

                <span className={`order-status ${order.status.toLowerCase()}`}>
                  {order.status.replaceAll("_", " ")}
                </span>
              </div>

              <p className="muted-text">Table {order.tableNumber}</p>

              {order.items?.map((item) => (
                <div className="summary-row" key={item.orderItemId}>
                  <span>
                    {item.quantity} × {item.itemName}
                    {item.sizeLabel ? ` (${item.sizeLabel})` : ""}
                  </span>

                  <strong>₺{Number(item.lineTotal).toFixed(2)}</strong>
                </div>
              ))}

              <div className="cart-total">
                <strong>Total</strong>

                <strong>₺{Number(order.totalAmount).toFixed(2)}</strong>
              </div>

              {order.status === "UNDER_REVIEW" && (
                <Link to="/cart" className="dark-button">
                  Continue to payment
                </Link>
              )}
            </article>
          ))}
        </div>
      </main>
    </div>
  );
}
