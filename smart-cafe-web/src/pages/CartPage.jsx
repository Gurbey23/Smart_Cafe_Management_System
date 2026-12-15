import { useEffect, useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import CustomerHeader from "../components/CustomerHeader";
import {
  createOrder,
  getOrders,
  cancelOrder,
  simulatePayment,
} from "../services/api";
import { getGuestSessionId } from "../services/guestSession";
import "../styles/cart.css";

export default function CartPage({ table, cart, setCart }) {
  const navigate = useNavigate();
  const guestSessionId = getGuestSessionId();

  const [note, setNote] = useState("");
  const [order, setOrder] = useState(null);
  const [now, setNow] = useState(Date.now);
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

  const cartCount = cart.reduce((sum, item) => sum + item.quantity, 0);

  const total = cart.reduce(
    (sum, item) => sum + item.unitPrice * item.quantity,
    0,
  );

  const remaining = order?.expiresAt
    ? Math.max(0, Math.ceil((new Date(order.expiresAt).getTime() - now) / 1000))
    : 0;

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
      setError(err.message);

      if (err.status === 409) {
        try {
          const orders = await getOrders(guestSessionId);

          const existing = orders.find(
            (item) =>
              item.status === "UNDER_REVIEW" &&
              new Date(item.expiresAt).getTime() > Date.now(),
          );

          if (existing) {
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

  async function handleCancel() {
    if (!order || busy) return;

    setBusy(true);
    setError("");

    try {
      await cancelOrder(order.orderId, guestSessionId);

      setOrder(null);
      setPaymentFailed(false);
      setCard({
        cardHolderName: "",
        cardNumber: "",
        expiry: "",
        cvv: "",
      });
    } catch (err) {
      setError(err.message);
    } finally {
      setBusy(false);
    }
  }

  async function handlePayment(event) {
    event.preventDefault();

    if (!order || remaining === 0 || busy) return;

    setBusy(true);
    setError("");
    setPaymentFailed(false);

    try {
      const receipt = await simulatePayment({
        orderId: order.orderId,
        guestSessionId,
        ...card,
      });

      setCard({
        cardHolderName: "",
        cardNumber: "",
        expiry: "",
        cvv: "",
      });

      navigate("/orders", { state: { receipt } });
    } catch (err) {
      setError(err.message);

      if (err.status === 402) {
        setPaymentFailed(true);
      }
    } finally {
      setBusy(false);
    }
  }

  function updateCard(event) {
    setCard((previous) => ({
      ...previous,
      [event.target.name]: event.target.value,
    }));
  }

  return (
    <div className="menu-page">
      <CustomerHeader table={table} cartCount={cartCount} />

      <main className="checkout-main">
        <Link to="/menu" className="back-link">
          ← Back to menu
        </Link>

        <h1>{order ? "Payment" : "Shopping cart"}</h1>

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
                  {remaining > 0 ? "Under review" : "Time expired"}
                </strong>
                <span>{timeText}</span>
                <p>Complete your payment within the payment window.</p>
              </div>

              {remaining > 0 ? (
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
                      Expiry (MM/YY)
                      <input
                        name="expiry"
                        value={card.expiry}
                        onChange={updateCard}
                        placeholder="12/29"
                        maxLength={5}
                        required
                      />
                    </label>

                    <label>
                      CVV
                      <input
                        name="cvv"
                        type="password"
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
                    disabled={busy}
                    type="submit"
                  >
                    {busy
                      ? "Processing..."
                      : `Pay ₺${Number(order.totalAmount).toFixed(2)}`}
                  </button>
                </form>
              ) : (
                <div>
                  <p>Your payment window has expired.</p>

                  <button
                    className="checkout-button"
                    onClick={() => {
                      setOrder(null);
                      setError("");
                      setPaymentFailed(false);
                    }}
                  >
                    Return to cart
                  </button>
                </div>
              )}

              {remaining > 0 && (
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
                disabled={cart.length === 0 || busy}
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
