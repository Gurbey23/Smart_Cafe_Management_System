import { useEffect, useState } from "react";
import { extendTable } from "./api";

export default function useAutomaticTableExtension(
  table,
  refreshTable,
  updateTable,
) {
  const [notice, setNotice] = useState(null);

  const tableId = table?.tableId;
  const status = table?.status;
  const active = table?.active;
  const expiresAt = table?.sessionExpiresAt;
  const sessionExtended = table?.sessionExtended;

  useEffect(() => {
    if (
      !tableId ||
      status !== "OCCUPIED" ||
      active === false ||
      !expiresAt ||
      sessionExtended
    ) {
      return;
    }

    const deadline = new Date(expiresAt).getTime();

    if (!Number.isFinite(deadline)) return;

    let stopped = false;
    let timer;

    async function extendAutomatically() {
      if (stopped || Date.now() >= deadline + 180000) {
        return;
      }

      try {
        const latest = await refreshTable();

        if (
          stopped ||
          !latest ||
          latest.status !== "OCCUPIED" ||
          latest.active === false ||
          latest.sessionExtended ||
          !latest.sessionExpiresAt ||
          new Date(latest.sessionExpiresAt).getTime() !== deadline
        ) {
          return;
        }

        if (Date.now() < deadline || latest.remainingSeconds > 0) {
          timer = setTimeout(extendAutomatically, 1000);
          return;
        }

        const updatedTable = await extendTable(tableId);

        updateTable(updatedTable);

        setNotice({
          tableId,
          message:
            "Your table session has been automatically extended by 3 minutes.",
        });
      } catch {
        if (!stopped) {
          timer = setTimeout(extendAutomatically, 1000);
        }
      }
    }

    timer = setTimeout(extendAutomatically, Math.max(0, deadline - Date.now()));

    return () => {
      stopped = true;
      clearTimeout(timer);
    };
  }, [
    tableId,
    status,
    active,
    expiresAt,
    sessionExtended,
    refreshTable,
    updateTable,
  ]);

  useEffect(() => {
    if (!notice) return;

    const timer = setTimeout(() => {
      setNotice(null);
    }, 5550);

    return () => clearTimeout(timer);
  }, [notice]);

  function dismissNotice() {
    setNotice(null);
  }

  return { notice, dismissNotice };
}
