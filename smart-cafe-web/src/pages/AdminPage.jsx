import { useCallback, useEffect, useState } from "react";
import { categoryLabel } from "../services/categoryLabels";
import { QRCodeSVG } from "qrcode.react";
import StaffHeader from "../components/StaffHeader";
import MenuItemForm from "../components/MenuItemForm";
import AdminAddOnForm from "../components/AdminAddOnForm";
import AdminTableManagement from "../components/AdminTableManagement";

import {
  getMenu,
  getCategories,
  getAllergens,
  getAddOns,
  getDailySummary,
  createMenuItem,
  updateMenuItem,
  deleteMenuItem,
  updateAvailability,
  uploadMenuImage,
  getAdminTables,
  rotateTableQr,
  createAddOn,
  deleteAddOn,
  updateTableStatus,
} from "../services/api";

import "../styles/admin.css";

const API_URL = import.meta.env.VITE_API_URL || "http://localhost:8080";

const sections = [
  "Dashboard",
  "Menu management",
  "Stock management",
  "Add-ons",
  "Table management",
  "Table QR codes",
];

export default function AdminPage({ staff, onLogout }) {
  const [section, setSection] = useState("Dashboard");
  const [summary, setSummary] = useState(null);
  const [products, setProducts] = useState([]);
  const [categories, setCategories] = useState([]);
  const [allergens, setAllergens] = useState([]);
  const [addOns, setAddOns] = useState([]);
  const [tables, setTables] = useState([]);
  const [stockChanges, setStockChanges] = useState({});
  const [search, setSearch] = useState("");

  const [editorOpen, setEditorOpen] = useState(false);
  const [editingItem, setEditingItem] = useState(null);
  const [loading, setLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [message, setMessage] = useState("");

  const token = staff.accessToken;

  const refresh = useCallback(async () => {
    const [daily, menu, categoryList, allergenList, addonList, tableList] =
      await Promise.all([
        getDailySummary(token),
        getMenu(),
        getCategories(),
        getAllergens(),
        getAddOns(),
        getAdminTables(token),
      ]);

    setSummary(daily);
    setProducts(menu);
    setCategories(categoryList);
    setAllergens(allergenList);
    setAddOns(addonList);
    setTables(tableList);
  }, [token]);

  useEffect(() => {
    let active = true;

    Promise.all([
      getDailySummary(token),
      getMenu(),
      getCategories(),
      getAllergens(),
      getAddOns(),
      getAdminTables(token),
    ])
      .then(
        ([daily, menu, categoryList, allergenList, addonList, tableList]) => {
          if (!active) return;

          setSummary(daily);
          setProducts(menu);
          setCategories(categoryList);
          setAllergens(allergenList);
          setAddOns(addonList);
          setTables(tableList);
        },
      )
      .catch((err) => {
        if (!active) return;

        setError(err.message);

        if (err.status === 401) onLogout();
      })
      .finally(() => {
        if (active) setLoading(false);
      });

    return () => {
      active = false;
    };
  }, [token, onLogout]);

  useEffect(() => {
    if (section !== "Table management" || busy) {
      return;
    }

    let active = true;
    let running = false;

    async function loadTables() {
      if (running) return;

      running = true;

      try {
        const result = await getAdminTables(token);

        if (active) {
          setTables(result);
        }
      } catch (err) {
        if (active) {
          setError(err.message);

          if (err.status === 401) {
            onLogout();
          }
        }
      } finally {
        running = false;
      }
    }

    loadTables();

    const interval = setInterval(loadTables, 3000);

    return () => {
      active = false;
      clearInterval(interval);
    };
  }, [section, token, busy, onLogout]);

  async function execute(action, successMessage) {
    if (busy) return false;

    setBusy(true);
    setError("");
    setMessage("");

    try {
      await action();
      setMessage(successMessage);

      try {
        await refresh();
      } catch (err) {
        setError(`Saved, but refresh failed: ${err.message}`);
        if (err.status === 401) onLogout();
      }

      return true;
    } catch (err) {
      setError(err.message);

      if (err.status === 401) onLogout();

      return false;
    } finally {
      setBusy(false);
    }
  }

  function openEditor(item = null) {
    setEditingItem(item);
    setEditorOpen(true);
    setError("");
    setMessage("");
  }

  async function saveProduct(data) {
    const success = await execute(
      () =>
        editingItem
          ? updateMenuItem(editingItem.itemId, data, token)
          : createMenuItem(data, token),
      editingItem
        ? "Product updated successfully."
        : "Product created successfully.",
    );

    if (success) setEditorOpen(false);
  }

  async function removeProduct(item) {
    if (!window.confirm(`Delete ${item.name}?`)) return;

    await execute(
      () => deleteMenuItem(item.itemId, token),
      "Product deleted successfully.",
    );
  }

  async function changeAvailability(item) {
    await execute(
      () => updateAvailability(item.itemId, !item.isAvailable, token),
      "Availability updated.",
    );
  }

  async function saveStock(item) {
    const quantity = stockChanges[item.itemId];

    if (
      quantity === undefined ||
      quantity === "" ||
      !Number.isInteger(Number(quantity)) ||
      Number(quantity) < 0
    ) {
      setError("Please enter a valid stock quantity.");
      return;
    }

    const success = await execute(
      () =>
        updateMenuItem(
          item.itemId,
          {
            name: item.name,
            category: item.category,
            price: item.price,
            ingredients: item.ingredients,
            stockQuantity: Number(quantity),
          },
          token,
        ),
      `Stock updated for ${item.name}.`,
    );

    if (success) {
      setStockChanges((previous) => {
        const next = { ...previous };
        delete next[item.itemId];
        return next;
      });
    }
  }

  async function handleImage(item, file) {
    if (!file) return;

    if (!["image/png", "image/jpeg", "image/webp"].includes(file.type)) {
      setError("Only PNG, JPEG and WEBP files are allowed.");
      return;
    }

    if (file.size > 5 * 1024 * 1024) {
      setError("Image must not exceed 5 MB.");
      return;
    }

    await execute(
      () => uploadMenuImage(item.itemId, file, token),
      "Image uploaded successfully.",
    );
  }

  async function handleTableStatusChange(table, status) {
    if (busy || table.status === status) return;

    await execute(async () => {
      try {
        await updateTableStatus(table.tableId, status, token);
      } catch (err) {
        const activeOrderConflict =
          err.status === 409 && /active or unpaid orders/i.test(err.message);

        if (status !== "VACANT" || !activeOrderConflict) {
          throw err;
        }

        const confirmed = window.confirm(
          `Table ${table.tableNumber} has active or unserved orders. ` +
            "Do you want to force it to VACANT?\n\n" +
            "Existing order and payment records will not be deleted.",
        );

        if (!confirmed) {
          throw new Error("Table was not vacated. Active orders remain.", {
            cause: err,
          });
        }

        await updateTableStatus(table.tableId, status, token, true);
      }
    }, `Table ${table.tableNumber} marked as ${status.toLowerCase()}.`);
  }
  async function handleRotate(table) {
    if (!window.confirm(`Generate a new QR code for ${table.tableNumber}?`)) {
      return;
    }

    await execute(
      () => rotateTableQr(table.tableId, token),
      `QR code renewed for ${table.tableNumber}.`,
    );
  }

  const normalizedSearch = search.trim().toLowerCase();

  const filteredProducts = products.filter((item) =>
    String(item.name ?? "")
      .trim()
      .toLowerCase()
      .startsWith(normalizedSearch),
  );
  function renderDashboard() {
    if (!summary) return <p>No summary available.</p>;

    return (
      <>
        <p className="muted-text">Presentation date: 2026-12-22</p>

        {summary.date !== "2026-12-22" && (
          <p className="muted-text">
            Daily summary: {summary.date} · {summary.timezone}
          </p>
        )}

        <div className="admin-stats">
          {[
            ["Daily revenue", `₺${Number(summary.totalRevenue).toFixed(2)}`],
            ["Total orders", summary.totalOrders],
            [
              "Occupied tables",
              `${summary.occupiedTables}/${summary.totalTables}`,
            ],
            ["Low stock items", summary.lowStockItems?.length || 0],
          ].map(([label, value]) => (
            <div className="checkout-card admin-stat" key={label}>
              <p>{label}</p>
              <strong>{value}</strong>
            </div>
          ))}
        </div>

        <div className="admin-dashboard-grid">
          <section className="checkout-card">
            <h2>Orders by status</h2>

            {Object.entries(summary.ordersByStatus || {}).map(
              ([status, count]) => (
                <div className="summary-row" key={status}>
                  <span>{status.replaceAll("_", " ")}</span>
                  <strong>{count}</strong>
                </div>
              ),
            )}
          </section>

          <section className="checkout-card">
            <h2>Low stock alerts</h2>

            {summary.lowStockItems?.length ? (
              summary.lowStockItems.map((item) => (
                <div className="summary-row" key={item.itemId}>
                  <span>{item.name}</span>

                  <strong className="low-stock-text">
                    {item.stockQuantity} left
                  </strong>
                </div>
              ))
            ) : (
              <p>No low stock alerts.</p>
            )}

            <button
              className="outline-button cancel-button"
              onClick={() => setSection("Stock management")}
            >
              Manage stock
            </button>
          </section>
        </div>
      </>
    );
  }

  function renderMenu() {
    return (
      <section className="checkout-card">
        <div className="admin-toolbar">
          <input
            placeholder="Search products..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
          />

          <button
            className="checkout-button admin-action"
            onClick={() => openEditor()}
            disabled={busy}
          >
            + Add product
          </button>
        </div>

        <div className="admin-table-wrapper">
          <table className="admin-table">
            <thead>
              <tr>
                <th>Product</th>
                <th>Category</th>
                <th>Price</th>
                <th>Stock</th>
                <th>Availability</th>
                <th>Actions</th>
              </tr>
            </thead>

            <tbody>
              {filteredProducts.map((item) => (
                <tr key={item.itemId}>
                  <td>
                    <div className="admin-product-name">
                      {item.imageUrl ? (
                        <img
                          src={new URL(item.imageUrl, API_URL).href}
                          alt={item.name}
                        />
                      ) : (
                        <span className="admin-image-placeholder">☕</span>
                      )}

                      <strong>{item.name}</strong>
                    </div>
                  </td>

                  <td>{categoryLabel(item.category)}</td>
                  <td>₺{Number(item.price).toFixed(2)}</td>

                  <td className={item.lowStock ? "low-stock-text" : ""}>
                    {item.stockQuantity}
                  </td>

                  <td>
                    <button
                      className={`availability-button ${
                        item.isAvailable ? "vacant" : "occupied"
                      }`}
                      disabled={busy}
                      onClick={() => changeAvailability(item)}
                    >
                      {item.isAvailable ? "Available" : "Disabled"}
                    </button>
                  </td>

                  <td>
                    <div className="admin-row-actions">
                      <button
                        className="outline-button"
                        disabled={busy}
                        onClick={() => openEditor(item)}
                      >
                        Edit
                      </button>

                      <label className="outline-button upload-label">
                        Upload image
                        <input
                          type="file"
                          accept="image/png,image/jpeg,image/webp"
                          disabled={busy}
                          onChange={(e) => {
                            const file = e.target.files?.[0];
                            handleImage(item, file);
                            e.target.value = "";
                          }}
                        />
                      </label>

                      <button
                        className="remove-button"
                        disabled={busy}
                        onClick={() => removeProduct(item)}
                      >
                        Delete
                      </button>
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    );
  }

  function renderStock() {
    return (
      <section className="checkout-card">
        <h2>Inventory</h2>

        <div className="admin-table-wrapper">
          <table className="admin-table">
            <thead>
              <tr>
                <th>Product</th>
                <th>Current stock</th>
                <th>Threshold</th>
                <th>New quantity</th>
                <th>Action</th>
              </tr>
            </thead>

            <tbody>
              {products.map((item) => (
                <tr key={item.itemId}>
                  <td>{item.name}</td>

                  <td className={item.lowStock ? "low-stock-text" : ""}>
                    {item.stockQuantity}
                    {item.lowStock && " · Low stock"}
                  </td>

                  <td>{item.lowStockThreshold}</td>

                  <td>
                    <input
                      className="stock-input"
                      type="number"
                      min="0"
                      step="1"
                      value={stockChanges[item.itemId] ?? item.stockQuantity}
                      onChange={(e) =>
                        setStockChanges((previous) => ({
                          ...previous,
                          [item.itemId]: e.target.value,
                        }))
                      }
                    />
                  </td>

                  <td>
                    <button
                      className="outline-button"
                      disabled={busy || stockChanges[item.itemId] === undefined}
                      onClick={() => saveStock(item)}
                    >
                      Save
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    );
  }
  async function handleCreateAddOn(data) {
    return execute(
      () => createAddOn(data, token),
      `${data.name} added successfully.`,
    );
  }
  async function handleDeleteAddOn(addon) {
    if (
      !window.confirm(
        `Delete ${addon.name}? It will also be removed from assigned products.`,
      )
    ) {
      return;
    }

    await execute(
      () => deleteAddOn(addon.addonId, token),
      `${addon.name} deleted successfully.`,
    );
  }
  function renderAddOns() {
    return (
      <>
        <AdminAddOnForm
          addOns={addOns}
          busy={busy}
          onSave={handleCreateAddOn}
        />

        <section className="checkout-card admin-section">
          <h2>Available add-ons</h2>

          {addOns.map((addon) => (
            <div className="summary-row" key={addon.addonId}>
              <div>
                <strong>{addon.name}</strong>
                <p className="muted-text">{addon.addonGroup}</p>
              </div>

              <div className="admin-row-actions">
                <strong>₺{Number(addon.extraPrice).toFixed(2)}</strong>

                <button
                  type="button"
                  className="remove-button"
                  disabled={busy}
                  onClick={() => handleDeleteAddOn(addon)}
                >
                  Delete
                </button>
              </div>
            </div>
          ))}
        </section>

        <section className="checkout-card admin-section">
          <h2>Product add-on assignments</h2>

          {products.map((item) => (
            <div className="summary-row" key={item.itemId}>
              <div>
                <strong>{item.name}</strong>
                <p className="muted-text">
                  {item.addOns?.map((a) => a.name).join(", ") || "No add-ons"}
                </p>
              </div>

              <button
                className="outline-button"
                disabled={busy}
                onClick={() => openEditor(item)}
              >
                Edit
              </button>
            </div>
          ))}
        </section>
      </>
    );
  }

  function renderQrCodes() {
    return (
      <div className="admin-qr-grid">
        {tables.map((table) => (
          <article className="checkout-card qr-card" key={table.tableId}>
            <h2>{table.tableNumber}</h2>

            <p className="muted-text">
              {table.capacity} seats · {table.status}
            </p>

            {table.qrToken && (
              <div className="qr-image">
                <QRCodeSVG
                  value={
                    `${window.location.origin}/t/` +
                    encodeURIComponent(table.qrToken)
                  }
                  size={140}
                  marginSize={2}
                />
              </div>
            )}

            <p className="muted-text">Fallback code</p>
            <strong className="fallback-code">{table.fallbackCode}</strong>

            <button
              className="outline-button cancel-button"
              disabled={busy}
              onClick={() => handleRotate(table)}
            >
              Renew QR code
            </button>
          </article>
        ))}
      </div>
    );
  }

  return (
    <div className="menu-page">
      <StaffHeader staff={staff} onLogout={onLogout} />

      <main className="admin-layout">
        <aside className="category-panel admin-sidebar">
          <h2>Manager panel</h2>

          {sections.map((name) => (
            <button
              key={name}
              className={`category-button ${
                section === name ? "selected" : ""
              }`}
              onClick={() => {
                setSection(name);
                setMessage("");
                setError("");
              }}
            >
              {name}
            </button>
          ))}
        </aside>

        <div className="admin-content">
          <div className="admin-heading">
            <h1>{section === "Dashboard" ? "Manager dashboard" : section}</h1>

            <button
              className="outline-button"
              disabled={busy}
              onClick={() => execute(refresh, "Data refreshed.")}
            >
              Refresh
            </button>
          </div>

          {error && (
            <p
              className={`error-message ${editorOpen ? "admin-error-toast" : ""}`}
              role="alert"
            >
              {error}
            </p>
          )}

          {message && (
            <p className="success-message" role="status">
              {message}
            </p>
          )}

          {loading ? (
            <p>Loading manager panel...</p>
          ) : (
            <>
              {section === "Dashboard" && renderDashboard()}
              {section === "Menu management" && renderMenu()}
              {section === "Stock management" && renderStock()}
              {section === "Add-ons" && renderAddOns()}
              {section === "Table management" && (
                <AdminTableManagement
                  tables={tables}
                  busy={busy}
                  onStatusChange={handleTableStatusChange}
                />
              )}
              {section === "Table QR codes" && renderQrCodes()}
            </>
          )}
        </div>
      </main>

      {editorOpen && (
        <MenuItemForm
          item={editingItem}
          categories={categories}
          allergens={allergens}
          addOns={addOns}
          onSave={saveProduct}
          busy={busy}
          onClose={() => setEditorOpen(false)}
        />
      )}
    </div>
  );
}
