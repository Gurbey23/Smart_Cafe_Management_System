import { useEffect, useState } from "react";
import StaffHeader from "../components/StaffHeader";
import { getBaristaOrders, updateBaristaOrder } from "../services/api";

export default function BaristaPage({ staff, onLogout }) {
  const [orders, setOrders] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [busyId, setBusyId] = useState(null);

  const token = staff.accessToken;

  useEffect(() => {
    if (busyId !== null) return;

    let active = true;

    async function loadOrders() {
      try {
        const data = await getBaristaOrders(token);

        if (active) {
          setOrders(data);
          setError("");
        }
      } catch (err) {
        if (active) {
          setError(err.message);

          if (err.status === 401) {
            onLogout();
          }
        }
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
  }, [token, busyId, onLogout]);

  async function handleStatus(order, status) {
    if (busyId !== null) return;

    const confirmed = window.confirm(
      status === "PREPARING"
        ? `Start preparing order ${order.orderCode}?`
        : `Mark order ${order.orderCode} as ready?`,
    );

    if (!confirmed) return;

    setBusyId(order.orderId);
    setError("");

    try {
      const updated = await updateBaristaOrder(order.orderId, status, token);

      setOrders((previous) =>
        previous
          .map((item) => (item.orderId === updated.orderId ? updated : item))
          .filter((item) => ["PAID", "PREPARING"].includes(item.status)),
      );
    } catch (err) {
      setError(err.message);

      if (err.status === 401) onLogout();
    } finally {
      setBusyId(null);
    }
  }

  const paidOrders = orders.filter((order) => order.status === "PAID");

  const preparingOrders = orders.filter(
    (order) => order.status === "PREPARING",
  );

  function renderOrder(order) {
    return (
      <article key={order.orderId} className="checkout-card barista-order">
        <div className="order-heading">
          <h3>#{order.orderCode}</h3>

          <span className={`order-status ${order.status.toLowerCase()}`}>
            {order.status}
          </span>
        </div>

        <p>
          <strong>Table: {order.tableNumber}</strong>
        </p>

        {order.createdAt && (
          <p className="muted-text">
            {new Date(order.createdAt).toLocaleTimeString()}
          </p>
        )}

        {order.items?.map((item) => (
          <div key={item.orderItemId} className="barista-item">
            <strong>
              {item.quantity} × {item.itemName}
            </strong>

            {item.sizeLabel && <p>Size: {item.sizeLabel}</p>}

            {item.selectedAddOns?.length > 0 && (
              <p>Add-ons: {item.selectedAddOns.join(", ")}</p>
            )}

            {item.removedIngredients?.length > 0 && (
              <p className="removed-ingredients">
                Without: {item.removedIngredients.join(", ")}
              </p>
            )}
          </div>
        ))}

        {order.customerNote && (
          <div className="barista-note">
            <strong>Customer note</strong>
            <p>{order.customerNote}</p>
          </div>
        )}

        <button
          className="checkout-button"
          disabled={busyId !== null}
          onClick={() =>
            handleStatus(order, order.status === "PAID" ? "PREPARING" : "READY")
          }
        >
          {busyId === order.orderId
            ? "Updating..."
            : order.status === "PAID"
              ? "Start preparing"
              : "Mark as ready"}
        </button>
      </article>
    );
  }

  return (
    <div className="menu-page">
      <StaffHeader staff={staff} onLogout={onLogout} />

      <main className="checkout-main">
        <h1>Live order queue</h1>

        <p className="muted-text">
          Manage paid orders and prepare customer requests.
        </p>

        <div className="staff-stats">
          <div className="checkout-card">
            <p>New orders</p>
            <strong>{paidOrders.length}</strong>
          </div>

          <div className="checkout-card">
            <p>Preparing</p>
            <strong>{preparingOrders.length}</strong>
          </div>

          <div className="checkout-card">
            <p>Total in queue</p>
            <strong>{orders.length}</strong>
          </div>
        </div>

        {error && (
          <p className="error-message" role="alert">
            {error}
          </p>
        )}

        {loading && <p>Loading orders...</p>}

        <div className="barista-columns">
          <section>
            <h2>New orders ({paidOrders.length})</h2>

            {paidOrders.length === 0 && !loading && (
              <p className="checkout-card muted-text">No new orders.</p>
            )}

            {paidOrders.map(renderOrder)}
          </section>

          <section>
            <h2>Preparing ({preparingOrders.length})</h2>

            {preparingOrders.length === 0 && !loading && (
              <p className="checkout-card muted-text">
                No orders being prepared.
              </p>
            )}

            {preparingOrders.map(renderOrder)}
          </section>
        </div>
      </main>
    </div>
  );
}
