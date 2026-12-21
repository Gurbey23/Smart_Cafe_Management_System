import { useEffect, useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import {
  useTableSession,
  getTableSessionError,
} from "../services/tableSession";
import CustomerHeader from "../components/CustomerHeader";
import {
  createOrder,
  getOrders,
  getOrder,
  cancelOrder,
  simulatePayment,
} from "../services/api";
import { getGuestSessionId } from "../services/guestSession";
import "../styles/cart.css";

export default function CartPage({ table, cart, setCart }) {
  const navigate = useNavigate();
  const { updateTable, refreshTable } = useTableSession();
  const guestSessionId = getGuestSessionId();

  const [note, setNote] = useState("");
  const [order, setOrder] = useState(null);
  const [now, setNow] = useState(Date.now);
  const tableError = getTableSessionError(table, now);
  const [busy, setBusy] = useState(false);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [paymentFailed, setPaymentFailed] = useState(false);

  const [card, setCard] = useState({
    cardHolderName: "",
    cardNumber: "",
    expiry: "",
    cvv: "",
  });

  useEffect(() => {
    let active = true;

    getOrders(guestSessionId, table.tableId)
      .then((orders) => {
        if (!active) return;

        const pending = orders.find(
          (item) =>
            item.status === "UNDER_REVIEW" &&
            new Date(item.expiresAt).getTime() > Date.now(),
        );

        setNow(Date.now());
        setOrder(pending || null);
      })
      .catch((err) => {
        if (active) setError(err.message);
      })
      .finally(() => {
        if (active) setLoading(false);
      });

    return () => {
      active = false;
    };
  }, [guestSessionId, table.tableId]);

  useEffect(() => {
    const timer = setInterval(() => {
      setNow(Date.now());
    }, 1000);

    return () => clearInterval(timer);
  }, []);

  const orderId = order?.orderId;
  const orderStatus = order?.status;

  useEffect(() => {
    if (!orderId || orderStatus !== "UNDER_REVIEW" || busy) {
      return;
    }

    let active = true;
    let running = false;

    async function refreshOrder() {
      if (running) return;

      running = true;

      try {
        const latest = await getOrder(orderId, guestSessionId);

        if (active) {
          setOrder((previous) =>
            previous?.orderId === orderId && previous.status === "UNDER_REVIEW"
              ? latest
              : previous,
          );
        }
      } catch {
        // Keep the last known order information.
      } finally {
        running = false;
      }
    }

    refreshOrder();

    const interval = setInterval(refreshOrder, 2000);

    return () => {
      active = false;
      clearInterval(interval);
    };
  }, [orderId, orderStatus, guestSessionId, busy]);

  const cartCount = cart.reduce((sum, item) => sum + item.quantity, 0);

  const total = cart.reduce(
    (sum, item) => sum + item.unitPrice * item.quantity,
    0,
  );

  const orderRemaining =
    order?.status === "UNDER_REVIEW" && order.expiresAt
      ? Math.max(
          0,
          Math.ceil((new Date(order.expiresAt).getTime() - now) / 1000),
        )
      : 0;

  const tableDeadline = table.sessionExpiresAt
    ? new Date(table.sessionExpiresAt).getTime()
    : null;

  const tableRemaining =
    tableDeadline === null
      ? Infinity
      : Math.max(0, Math.ceil((tableDeadline - now) / 1000));

  const awaitingAutomaticExtension =
    Boolean(tableDeadline) &&
    table.status === "OCCUPIED" &&
    table.active !== false &&
    !table.sessionExtended &&
    now >= tableDeadline &&
    now < tableDeadline + 180000;

  const remaining = tableError ? 0 : Math.min(orderRemaining, tableRemaining);

  const canPay =
    order?.status === "UNDER_REVIEW" && remaining > 0 && !tableError;

  const timeText =
    String(Math.floor(remaining / 60)).padStart(2, "0") +
    ":" +
    String(remaining % 60).padStart(2, "0");

  function changeQuantity(lineId, amount) {
    setCart((previous) =>
      previous
        .map((item) =>
          item.lineId === lineId
            ? {
                ...item,
                quantity: Math.min(
                  20,
                  item.stockQuantity,
                  item.quantity + amount,
                ),
              }
            : item,
        )
        .filter((item) => item.quantity > 0),
    );
  }

  function removeItem(lineId) {
    setCart((previous) => previous.filter((item) => item.lineId !== lineId));
  }

  async function handleOrder() {
    if (cart.length === 0 || busy || loading) return;

    setBusy(true);
    setError("");

    try {
      const latestTable = await refreshTable();
      const sessionError = getTableSessionError(latestTable);

      if (sessionError) {
        throw new Error(sessionError);
      }

      const result = await createOrder({
        tableId: table.tableId,
        guestSessionId,
        customerNote: note,
        items: cart.map((item) => ({
          itemId: item.itemId,
          quantity: item.quantity,
          ...(item.sizeCode ? { sizeCode: item.sizeCode } : {}),
          addOnIds: item.addOnIds,
          removedIngredients: item.removedIngredients,
        })),
      });

      setOrder(result);
      setNow(Date.now());
      setCart([]);
      setNote("");
    } catch (err) {
      const isStockError =
        err.status === 409 && /out of stock|unavailable/i.test(err.message);

      if (isStockError) {
        setError(`Out of stock. ${err.message}`);
        return;
      }

      setError(err.message);

      if (err.status === 409) {
        try {
          const orders = await getOrders(guestSessionId, table.tableId);

          const existing = orders.find(
            (item) =>
              item.status === "UNDER_REVIEW" &&
              new Date(item.expiresAt).getTime() > Date.now(),
          );

          if (existing) {
            setNow(Date.now());
            setOrder(existing);
            setError("Please complete your pending order first.");
          }
        } catch {
          setError(err.message);
        }
      }
    } finally {
      setBusy(false);
    }
  }

  function returnToCart() {
    setOrder(null);
    setError("");
    setPaymentFailed(false);

    setCard({
      cardHolderName: "",
      cardNumber: "",
      expiry: "",
      cvv: "",
    });
  }

  async function handleCancel() {
    if (!order || busy) return;

    if (order.status !== "UNDER_REVIEW") {
      returnToCart();
      return;
    }

    setBusy(true);
    setError("");

    try {
      const latest = await getOrder(order.orderId, guestSessionId);

      if (latest.status !== "UNDER_REVIEW") {
        returnToCart();
        return;
      }

      await cancelOrder(order.orderId, guestSessionId);

      returnToCart();
    } catch (err) {
      if (err.status === 409) {
        try {
          const latest = await getOrder(order.orderId, guestSessionId);

          if (latest.status !== "UNDER_REVIEW") {
            returnToCart();
            return;
          }
        } catch {
          // Keep the original error.
        }
      }

      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  async function handlePayment(event) {
    event.preventDefault();

    if (!order || !canPay || busy) return;

    setBusy(true);
    setError("");
    setPaymentFailed(false);

    try {
      const latestTable = await refreshTable();
      const sessionError = getTableSessionError(latestTable);

      if (sessionError) {
        throw new Error(sessionError);
      }

      const latestOrder = await getOrder(order.orderId, guestSessionId);

      if (latestOrder.status !== "UNDER_REVIEW") {
        setOrder(latestOrder);
        return;
      }

      if (new Date(latestOrder.expiresAt).getTime() <= Date.now()) {
        throw new Error("Your payment window has expired.");
      }
      const finalSessionError = getTableSessionError(latestTable);

      if (finalSessionError) {
        throw new Error(finalSessionError);
      }
      const receipt = await simulatePayment({
        orderId: latestOrder.orderId,
        guestSessionId,
        ...card,
      });

      setCard({
        cardHolderName: "",
        cardNumber: "",
        expiry: "",
        cvv: "",
      });

      updateTable({
        ...latestTable,
        sessionExpiresAt: null,
        remainingSeconds: null,
        waiterAlertSent: false,
        updatedAt: receipt.paidAt,
      });

      refreshTable().catch(() => {});

      navigate("/orders", { state: { receipt } });
    } catch (err) {
      if (err.status === 409) {
        try {
          const latest = await getOrder(order.orderId, guestSessionId);

          if (latest.status !== "UNDER_REVIEW") {
            setOrder(latest);
            setError("");
            return;
          }
        } catch {
          // Keep the original error.
        }

        if (/current status:\s*cancelled/i.test(err.message)) {
          setOrder((previous) =>
            previous ? { ...previous, status: "CANCELLED" } : previous,
          );

          setError("");
          return;
        }
      }

      setError(err.message.replace(/\s*\(Luhn check failed\)/gi, ""));

      if (err.status === 402) {
        setPaymentFailed(true);
      }
    } finally {
      setBusy(false);
    }
  }

  function updateCard(event) {
    const { name, value } = event.target;

    setCard((previous) => {
      let formattedValue = value;

      if (name === "cardNumber") {
        let digits = value.replace(/\D/g, "").slice(0, 16);

        if (
          previous.cardNumber.endsWith(" ") &&
          value === previous.cardNumber.slice(0, -1)
        ) {
          digits = digits.slice(0, -1);
        }

        formattedValue = digits.match(/.{1,4}/g)?.join(" ") || "";

        if (
          digits.length > 0 &&
          digits.length < 16 &&
          digits.length % 4 === 0
        ) {
          formattedValue += " ";
        }
      }

      if (name === "expiry") {
        let digits = value.replace(/\D/g, "").slice(0, 4);

        if (
          previous.expiry.endsWith("/") &&
          value === previous.expiry.slice(0, -1)
        ) {
          digits = digits.slice(0, -1);
        }

        formattedValue =
          digits.length >= 2
            ? `${digits.slice(0, 2)}/${digits.slice(2)}`
            : digits;
      }

      if (name === "cvv") {
        formattedValue = value.replace(/\D/g, "").slice(0, 3);
      }

      return {
        ...previous,
        [name]: formattedValue,
      };
    });
  }

  return (
    <div className="menu-page">
      <CustomerHeader table={table} cartCount={cartCount} />

      <main className="checkout-main">
        <Link to="/menu" className="back-link">
          ← Back to menu
        </Link>

        <h1>{order ? "Payment" : "Shopping cart"}</h1>
        {tableError && (
          <p className="error-message" role="alert">
            {tableError}
          </p>
        )}

        {error && (
          <p className="error-message" role="alert">
            {error}
          </p>
        )}

        {loading ? (
          <p>Loading cart...</p>
        ) : order ? (
          <div className="checkout-layout">
            <section className="checkout-card">
              <h2>Order #{order.orderCode}</h2>

              <div className="payment-timer">
                <strong>
                  {order.status === "CANCELLED"
                    ? "Order cancelled"
                    : order.status === "EXPIRED"
                      ? "Time expired"
                      : order.status !== "UNDER_REVIEW"
                        ? "Payment unavailable"
                        : remaining > 0
                          ? "Under review"
                          : awaitingAutomaticExtension && orderRemaining > 0
                            ? "Extending table session"
                            : "Time expired"}
                </strong>
                <span>{timeText}</span>
                <p>Complete your payment within the payment window.</p>
              </div>

              {canPay ? (
                <form className="payment-form" onSubmit={handlePayment}>
                  <h3>Mock card payment</h3>

                  <p className="muted-text">
                    Simulation only. Do not enter real card details.
                  </p>

                  {paymentFailed && (
                    <p className="error-message">
                      Payment declined. You can try again.
                    </p>
                  )}

                  <label>
                    Cardholder name
                    <input
                      name="cardHolderName"
                      value={card.cardHolderName}
                      onChange={updateCard}
                      placeholder="Test Customer"
                      maxLength={80}
                    />
                  </label>

                  <label>
                    Card number
                    <input
                      name="cardNumber"
                      value={card.cardNumber}
                      onChange={updateCard}
                      inputMode="numeric"
                      placeholder="4242 4242 4242 4242"
                      maxLength={19}
                      required
                    />
                  </label>

                  <div className="payment-fields">
                    <label>
                      Expiration Date (MM/YY)
                      <input
                        name="expiry"
                        value={card.expiry}
                        onChange={updateCard}
                        inputMode="numeric"
                        placeholder="12/29"
                        maxLength={5}
                        required
                      />
                    </label>

                    <label>
                      CVV
                      <input
                        name="cvv"
                        type="text"
                        value={card.cvv}
                        onChange={updateCard}
                        inputMode="numeric"
                        placeholder="123"
                        maxLength={3}
                        required
                      />
                    </label>
                  </div>

                  <button
                    className="checkout-button"
                    disabled={busy || Boolean(tableError)}
                    type="submit"
                  >
                    {busy
                      ? "Processing..."
                      : `Pay ₺${Number(order.totalAmount).toFixed(2)}`}
                  </button>
                </form>
              ) : (
                <div>
                  <p className="error-message">
                    {order.status === "CANCELLED"
                      ? "This order has been cancelled and can no longer be paid."
                      : order.status === "EXPIRED"
                        ? "Your payment window has expired."
                        : order.status !== "UNDER_REVIEW"
                          ? "This order is no longer awaiting payment."
                          : orderRemaining <= 0
                            ? "Your payment window has expired."
                            : awaitingAutomaticExtension
                              ? "Please wait while your table session is extended."
                              : tableError ||
                                "Your payment window has expired."}
                  </p>

                  <button
                    className="checkout-button"
                    onClick={handleCancel}
                    disabled={busy}
                  >
                    {order.status === "CANCELLED"
                      ? "Cancel order"
                      : "Return to cart"}
                  </button>
                </div>
              )}

              {canPay && (
                <button
                  className="outline-button cancel-button"
                  onClick={handleCancel}
                  disabled={busy}
                >
                  Cancel order
                </button>
              )}
            </section>

            <aside className="checkout-card">
              <h2>Order summary</h2>

              {order.items?.map((item) => (
                <div key={item.orderItemId} className="summary-row">
                  <span>
                    {item.quantity} × {item.itemName}
                  </span>

                  <strong>₺{Number(item.lineTotal).toFixed(2)}</strong>
                </div>
              ))}

              <div className="cart-total">
                <strong>Total</strong>
                <strong>₺{Number(order.totalAmount).toFixed(2)}</strong>
              </div>
            </aside>
          </div>
        ) : (
          <div className="checkout-layout">
            <section className="checkout-card">
              <h2>Your items ({cartCount})</h2>

              {cart.length === 0 && <p>Your cart is empty.</p>}

              {cart.map((item) => (
                <article className="checkout-item" key={item.lineId}>
                  <div>
                    <h3>{item.name}</h3>

                    <p className="muted-text">{item.sizeLabel}</p>

                    <p className="muted-text">{item.addOnNames.join(", ")}</p>

                    {item.removedIngredients.length > 0 && (
                      <p className="muted-text">
                        Without: {item.removedIngredients.join(", ")}
                      </p>
                    )}

                    <button
                      className="remove-button"
                      onClick={() => removeItem(item.lineId)}
                      disabled={busy}
                    >
                      Remove
                    </button>
                  </div>

                  <div className="quantity-control">
                    <button
                      onClick={() => changeQuantity(item.lineId, -1)}
                      disabled={busy}
                    >
                      −
                    </button>

                    <span>{item.quantity}</span>

                    <button
                      onClick={() => changeQuantity(item.lineId, 1)}
                      disabled={
                        busy ||
                        item.quantity >= Math.min(20, item.stockQuantity)
                      }
                    >
                      +
                    </button>
                  </div>

                  <strong>
                    ₺{(item.unitPrice * item.quantity).toFixed(2)}
                  </strong>
                </article>
              ))}

              <div className="customer-note">
                <div className="note-heading">
                  <label htmlFor="customer-note">Customer note</label>
                  <span>{note.length}/200</span>
                </div>

                <textarea
                  id="customer-note"
                  maxLength={200}
                  value={note}
                  onChange={(event) => setNote(event.target.value)}
                  placeholder="Any special requests?"
                  rows={4}
                  disabled={busy}
                />
              </div>
            </section>

            <aside className="checkout-card">
              <h2>Order summary</h2>
              <p className="muted-text">Table {table.tableNumber}</p>

              <div className="cart-total">
                <strong>Total</strong>
                <strong>₺{total.toFixed(2)}</strong>
              </div>

              <button
                className="checkout-button"
                onClick={handleOrder}
                disabled={cart.length === 0 || busy || Boolean(tableError)}
              >
                {busy ? "Placing order..." : "Place order"}
              </button>

              <Link to="/menu" className="outline-button cancel-button">
                Continue shopping
              </Link>
            </aside>
          </div>
        )}
      </main>
    </div>
  );
}
