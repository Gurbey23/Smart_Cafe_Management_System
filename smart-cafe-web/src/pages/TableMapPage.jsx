import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import CustomerHeader from "../components/CustomerHeader";
import { getTables } from "../services/api";
import "../styles/staff.css";

export default function TableMapPage({ table, cart }) {
  const [tables, setTables] = useState([]);
  const [selectedId, setSelectedId] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  useEffect(() => {
    let active = true;

    async function loadTables() {
      try {
        const data = await getTables();

        if (active) {
          setTables(data);
          setError("");
        }
      } catch (err) {
        if (active) setError(err.message);
      } finally {
        if (active) setLoading(false);
      }
    }

    loadTables();

    const interval = setInterval(loadTables, 3000);

    return () => {
      active = false;
      clearInterval(interval);
    };
  }, []);

  const selectedTable = tables.find((item) => item.tableId === selectedId);

  const vacant = tables.filter((item) => item.status === "VACANT").length;

  const occupied = tables.filter((item) => item.status === "OCCUPIED").length;

  const reserved = tables.filter((item) => item.status === "RESERVED").length;

  const cartCount = cart.reduce((sum, item) => sum + item.quantity, 0);

  return (
    <div className="menu-page">
      {table ? (
        <CustomerHeader table={table} cartCount={cartCount} />
      ) : (
        <header className="welcome-header">
          <Link to="/" className="brand">
            Smart Café
          </Link>
          <Link to="/">Start your visit</Link>
        </header>
      )}

      <main className="checkout-main">
        <h1>Live table map</h1>

        <p className="muted-text">Check real-time table availability.</p>

        {loading && <p>Loading tables...</p>}

        {error && (
          <p className="error-message" role="alert">
            {error}
          </p>
        )}

        <div className="map-layout">
          <section className="checkout-card">
            <div className="cafe-counter">Smart Café · Service counter</div>

            <div className="tables-grid">
              {tables.map((item) => (
                <button
                  key={item.tableId}
                  className={`table-card ${item.status.toLowerCase()} ${
                    selectedId === item.tableId ? "selected" : ""
                  }`}
                  onClick={() => setSelectedId(item.tableId)}
                  aria-pressed={selectedId === item.tableId}
                >
                  <span className="chair top-chair" />
                  <span className="chair bottom-chair" />

                  {item.capacity === 4 && (
                    <>
                      <span className="chair left-chair" />
                      <span className="chair right-chair" />
                    </>
                  )}

                  <strong>{item.tableNumber}</strong>
                  <span>{item.capacity} seats</span>
                  <small>{item.status}</small>

                  {table?.tableId === item.tableId && <small>Your table</small>}
                </button>
              ))}
            </div>

            <div className="cafe-entrance">Entrance</div>
          </section>

          <aside className="checkout-card">
            <h2>Table availability</h2>

            <div className="summary-row">
              <strong>Total tables</strong>
              <strong>{tables.length}</strong>
            </div>

            <div className="summary-row">
              <span className="status-label vacant">Vacant</span>
              <strong>{vacant}</strong>
            </div>

            <div className="summary-row">
              <span className="status-label occupied">Occupied</span>
              <strong>{occupied}</strong>
            </div>

            <div className="summary-row">
              <span className="status-label reserved">Reserved</span>
              <strong>{reserved}</strong>
            </div>

            {selectedTable && (
              <div className="table-details">
                <h3>Table {selectedTable.tableNumber}</h3>
                <p>Capacity: {selectedTable.capacity}</p>
                <p>Zone: {selectedTable.zone}</p>
                <p>Status: {selectedTable.status}</p>
              </div>
            )}

            <p className="muted-text">Automatically updated every 3 seconds.</p>

            <Link to={table ? "/menu" : "/"} className="dark-button">
              {table ? "Return to menu" : "Start your visit"}
            </Link>
          </aside>
        </div>
      </main>
    </div>
  );
}
