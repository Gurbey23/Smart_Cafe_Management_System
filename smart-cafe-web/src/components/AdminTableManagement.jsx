import { useState } from "react";
import "../styles/staff.css";

const statuses = ["VACANT", "OCCUPIED", "RESERVED"];

export default function AdminTableManagement({ tables, busy, onVacate }) {
  const [selectedId, setSelectedId] = useState(null);

  const selectedTable = tables.find((table) => table.tableId === selectedId);

  return (
    <div className="map-layout admin-table-management">
      <section className="checkout-card">
        <div className="cafe-counter">Smart Café · Service counter</div>

        <div className="tables-grid">
          {tables.map((table) => (
            <button
              key={table.tableId}
              type="button"
              className={`table-card ${table.status.toLowerCase()} ${
                selectedId === table.tableId ? "selected" : ""
              }`}
              onClick={() => setSelectedId(table.tableId)}
              aria-pressed={selectedId === table.tableId}
            >
              <span className="chair top-chair" />
              <span className="chair bottom-chair" />

              {table.capacity === 4 && (
                <>
                  <span className="chair left-chair" />
                  <span className="chair right-chair" />
                </>
              )}

              <strong>{table.tableNumber}</strong>
              <span>{table.capacity} seats</span>
              <small>{table.status}</small>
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

        {statuses.map((status) => (
          <div className="summary-row" key={status}>
            <span className={`status-label ${status.toLowerCase()}`}>
              {status}
            </span>

            <strong>
              {tables.filter((table) => table.status === status).length}
            </strong>
          </div>
        ))}

        {selectedTable ? (
          <div className="table-details">
            <h3>Table {selectedTable.tableNumber}</h3>

            <p>Capacity: {selectedTable.capacity}</p>
            <p>Zone: {selectedTable.zone}</p>
            <p>Status: {selectedTable.status}</p>
            <p>Active orders: {selectedTable.activeOrderCount}</p>

            <div className="admin-table-actions">
              <button
                className="outline-button"
                disabled={
                  busy ||
                  selectedTable.status === "VACANT" ||
                  selectedTable.hasActiveOrder ||
                  selectedTable.active === false
                }
                onClick={() => onVacate(selectedTable)}
              >
                Mark as vacant
              </button>

              <button className="outline-button" disabled>
                Mark as occupied
              </button>

              <button className="outline-button" disabled>
                Mark as reserved
              </button>
            </div>

            {selectedTable.hasActiveOrder && (
              <p className="muted-text">
                Tables with active orders cannot be vacated.
              </p>
            )}

            <p className="muted-text">
              Occupied and reserved status updates require backend support.
            </p>
          </div>
        ) : (
          <p className="muted-text">Select a table to manage its status.</p>
        )}
      </aside>
    </div>
  );
}
