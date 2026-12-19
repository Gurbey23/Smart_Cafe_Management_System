import { createContext, useContext } from "react";

export const TableSessionContext = createContext(null);

export function useTableSession() {
  return useContext(TableSessionContext);
}
export function getTableSessionError(table, now = Date.now()) {
  if (!table || table.active === false || table.status !== "OCCUPIED") {
    return "This table is not available for ordering.";
  }

  if (table.sessionExpiresAt) {
    const expiresAt = new Date(table.sessionExpiresAt).getTime();

    if (!Number.isFinite(expiresAt) || expiresAt <= now) {
      return "Your table session has expired. Please contact a staff member.";
    }
  }

  return "";
}
