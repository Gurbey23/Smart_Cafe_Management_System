import { useEffect, useState } from "react";
import { NavLink } from "react-router-dom";
import { extendTable } from "../services/api";
import { useTableSession } from "../services/tableSession";

export default function CustomerHeader({ table, cartCount = 0 }) {
  const { updateTable, refreshTable } = useTableSession();

  const [now, setNow] = useState(Date.now);
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);

  const tableId = table.tableId;

  useEffect(() => {
    const interval = setInterval(() => {
      setNow(Date.now());
    }, 1000);

    return () => clearInterval(interval);
  }, []);

  const expiresAt = table.sessionExpiresAt;

  const remainingSeconds = expiresAt
    ? Math.max(0, Math.ceil((new Date(expiresAt).getTime() - now) / 1000))
    : 0;

  const minutes = String(Math.floor(remainingSeconds / 60)).padStart(2, "0");

  const seconds = String(remainingSeconds % 60).padStart(2, "0");

  async function handleExtend() {
    setLoading(true);
    setError("");

    try {
      const updatedTable = await extendTable(tableId);

      setNow(Date.now());
      updateTable(updatedTable);
    } catch (err) {
      setError(err.message);

      await refreshTable().catch(() => {});
    } finally {
      setLoading(false);
    }
  }

  return (
    <>
      <header className="customer-header">
        <NavLink to="/menu" className="brand">
          Smart Café
        </NavLink>

        <nav className="customer-nav">
          <NavLink to="/menu">Menu</NavLink>
          <NavLink to="/ai">AI Assistant</NavLink>
          <NavLink to="/map">Table map</NavLink>
          <NavLink to="/orders">My orders</NavLink>
        </nav>

        <div className="header-actions">
          <span
            className={
              expiresAt
                ? `table-timer ${remainingSeconds <= 60 ? "critical" : ""}`
                : "table-timer"
            }
          >
            {table.tableNumber}

            {expiresAt && ` · ${minutes}:${seconds}`}
          </span>

          {expiresAt && !table.sessionExtended && remainingSeconds > 0 && (
            <button
              className="extend-button"
              onClick={handleExtend}
              disabled={loading}
            >
              {loading ? "Extending..." : "+3 min"}
            </button>
          )}

          <NavLink to="/cart" className="header-cart">
            Cart ({cartCount})
          </NavLink>
        </div>
      </header>

      {error && (
        <p className="timer-message error-message" role="alert">
          {error}
        </p>
      )}

      {expiresAt &&
        remainingSeconds === 0 &&
        (table.sessionExtended ||
          now >= new Date(expiresAt).getTime() + 180000) && (
          <p className="timer-message error-message" role="alert">
            Your table session time has expired. Please contact a staff member.
          </p>
        )}
    </>
  );
}
