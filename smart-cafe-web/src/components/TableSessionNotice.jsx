import { useLocation } from "react-router-dom";

export default function TableSessionNotice({ notice, tableId, onDismiss }) {
  const { pathname } = useLocation();

  const customerPage = /^\/(menu|cart|orders|ai|map)(\/|$)/.test(pathname);

  if (!notice || notice.tableId !== tableId || !customerPage) {
    return null;
  }

  return (
    <div className="session-notice" role="status">
      <div className="session-notice-content">
        <strong>Table session extended</strong>
        <p>{notice.message}</p>
      </div>

      <button
        type="button"
        className="session-notice-close"
        onClick={onDismiss}
        aria-label="Close notification"
      >
        ×
      </button>
    </div>
  );
}
