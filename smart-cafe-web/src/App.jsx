import { useCallback, useEffect, useState } from "react";
import { BrowserRouter, Routes, Route, Navigate } from "react-router-dom";

import WelcomePage from "./pages/WelcomePage";
import MenuPage from "./pages/MenuPage";
import CartPage from "./pages/CartPage";
import OrdersPage from "./pages/OrdersPage";
import QrEntryPage from "./pages/QrEntryPage";
import AiPage from "./pages/AiPage";
import TableMapPage from "./pages/TableMapPage";
import StaffLoginPage from "./pages/StaffLoginPage";
import BaristaPage from "./pages/BaristaPage";
import AdminPage from "./pages/AdminPage";

import TableSessionNotice from "./components/TableSessionNotice";
import { getTable } from "./services/api";
import { TableSessionContext } from "./services/tableSession";
import useAutomaticTableExtension from "./services/useAutomaticTableExtension";

import "./styles/welcome.css";
import "./styles/staff.css";

function App() {
  const [selectedAllergens, setSelectedAllergens] = useState([]);

  const [table, setTable] = useState(() => {
    try {
      return JSON.parse(sessionStorage.getItem("activeTable"));
    } catch {
      return null;
    }
  });

  const [cart, setCart] = useState(() => {
    try {
      return JSON.parse(sessionStorage.getItem("cart")) || [];
    } catch {
      return [];
    }
  });

  const [staff, setStaff] = useState(() => {
    try {
      const saved = JSON.parse(sessionStorage.getItem("staff"));

      if (
        saved?.accessToken &&
        new Date(saved.expiresAt).getTime() > Date.now()
      ) {
        return saved;
      }

      return null;
    } catch {
      return null;
    }
  });

  useEffect(() => {
    sessionStorage.setItem("cart", JSON.stringify(cart));
  }, [cart]);

  const tableId = table?.tableId;

  const updateTable = useCallback((updatedTable) => {
    setTable((previous) => {
      if (previous?.tableId !== updatedTable.tableId) {
        return previous;
      }

      if (
        previous.updatedAt &&
        updatedTable.updatedAt &&
        Date.parse(updatedTable.updatedAt) < Date.parse(previous.updatedAt)
      ) {
        return previous;
      }

      return updatedTable;
    });
  }, []);

  const refreshTable = useCallback(async () => {
    if (!tableId) return null;

    const updatedTable = await getTable(tableId);

    updateTable(updatedTable);

    return updatedTable;
  }, [tableId, updateTable]);

  const { notice, dismissNotice } = useAutomaticTableExtension(
    table,
    refreshTable,
    updateTable,
  );

  useEffect(() => {
    if (!tableId) return;

    let running = false;

    async function refresh() {
      if (running) return;

      running = true;

      try {
        await refreshTable();
      } catch {
        // Keep the last known table information.
      } finally {
        running = false;
      }
    }

    refresh();

    const interval = setInterval(refresh, 2000);

    return () => clearInterval(interval);
  }, [tableId, refreshTable]);

  useEffect(() => {
    if (table) {
      sessionStorage.setItem("activeTable", JSON.stringify(table));
    } else {
      sessionStorage.removeItem("activeTable");
    }
  }, [table]);

  function handleTableEnter(tableData) {
    if (table?.tableId !== tableData.tableId) {
      setCart([]);
    }

    setTable(tableData);

    sessionStorage.setItem("activeTable", JSON.stringify(tableData));
  }

  function addToCart(product) {
    setCart((previous) => [...previous, product]);
  }

  function handleStaffLogin(staffData) {
    setStaff(staffData);

    sessionStorage.setItem("staff", JSON.stringify(staffData));
  }

  const handleLogout = useCallback(() => {
    setStaff(null);
    sessionStorage.removeItem("staff");
  }, []);

  useEffect(() => {
    if (!staff) return;

    const timer = setInterval(() => {
      if (new Date(staff.expiresAt).getTime() <= Date.now()) {
        handleLogout();
      }
    }, 1000);

    return () => clearInterval(timer);
  }, [staff, handleLogout]);

  return (
    <TableSessionContext.Provider value={{ updateTable, refreshTable }}>
      <BrowserRouter>
        <TableSessionNotice
          notice={notice}
          tableId={tableId}
          onDismiss={dismissNotice}
        />

        <Routes>
          <Route
            path="/"
            element={<WelcomePage onTableEnter={handleTableEnter} />}
          />

          <Route
            path="/t/:token"
            element={<QrEntryPage onTableEnter={handleTableEnter} />}
          />

          <Route
            path="/menu/:id?"
            element={
              table ? (
                <MenuPage
                  table={table}
                  cart={cart}
                  onAddToCart={addToCart}
                  selectedAllergens={selectedAllergens}
                  setSelectedAllergens={setSelectedAllergens}
                />
              ) : (
                <Navigate to="/" replace />
              )
            }
          />

          <Route
            path="/cart"
            element={
              table ? (
                <CartPage
                  key={table.tableId}
                  table={table}
                  cart={cart}
                  setCart={setCart}
                />
              ) : (
                <Navigate to="/" replace />
              )
            }
          />

          <Route
            path="/orders"
            element={
              table ? (
                <OrdersPage table={table} cart={cart} />
              ) : (
                <Navigate to="/" replace />
              )
            }
          />

          <Route
            path="/ai"
            element={
              table ? (
                <AiPage
                  key={table.tableId}
                  table={table}
                  cart={cart}
                  selectedAllergens={selectedAllergens}
                  setSelectedAllergens={setSelectedAllergens}
                />
              ) : (
                <Navigate to="/" replace />
              )
            }
          />

          <Route
            path="/map"
            element={<TableMapPage table={table} cart={cart} />}
          />

          <Route
            path="/staff/login"
            element={<StaffLoginPage onLogin={handleStaffLogin} />}
          />

          <Route
            path="/barista"
            element={
              staff?.role === "BARISTA" ? (
                <BaristaPage staff={staff} onLogout={handleLogout} />
              ) : (
                <Navigate to="/staff/login" replace />
              )
            }
          />

          <Route
            path="/admin"
            element={
              staff?.role === "MANAGER" ? (
                <AdminPage staff={staff} onLogout={handleLogout} />
              ) : (
                <Navigate to="/staff/login" replace />
              )
            }
          />

          <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
      </BrowserRouter>
    </TableSessionContext.Provider>
  );
}

export default App;
