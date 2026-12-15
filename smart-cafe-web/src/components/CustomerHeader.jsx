import { useEffect, useState } from "react";
import { NavLink } from "react-router-dom";
import { getTable, extendTable } from "../services/api";

export default function CustomerHeader({ table, cartCount = 0 }) {
  const [currentTable, setCurrentTable] = useState(table);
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

  useEffect(() => {
    let active = true;

    async function refreshTable() {
      try {
        const data = await getTable(tableId);

        if (active) {
          setCurrentTable(data);
        }
      } catch {
        // Keep the last known table information.
      }
    }

    refreshTable();

    const interval = setInterval(refreshTable, 3000);

    return () => {
      active = false;
      clearInterval(interval);
    };
  }, [tableId]);

  const expiresAt = currentTable.sessionExpiresAt;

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
      setCurrentTable(updatedTable);
      setNow(Date.now());
    } catch (err) {
      setError(err.message);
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
            {currentTable.tableNumber}

            {expiresAt && ` · ${minutes}:${seconds}`}
          </span>

          {expiresAt && !currentTable.sessionExtended && (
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

      {expiresAt && remainingSeconds === 0 && (
        <p className="timer-message error-message">
          Your table session time has expired.
          {!currentTable.sessionExtended
            ? " You can extend it once."
            : " Please contact a staff member."}
        </p>
      )}
    </>
  );
}
