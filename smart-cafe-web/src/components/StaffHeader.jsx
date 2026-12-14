import { Link } from "react-router-dom";

export default function StaffHeader({ staff, onLogout }) {
  return (
    <header className="customer-header">
      <Link to="/" className="brand">
        Smart Café
      </Link>

      <div className="staff-header-info">
        <span className="role-badge">{staff.role}</span>
        <strong>{staff.fullName}</strong>

        <button className="outline-button" onClick={onLogout}>
          Sign out
        </button>
      </div>
    </header>
  );
}
