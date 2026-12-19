export default function StaffHeader({ staff, onLogout }) {
  return (
    <header className="customer-header">
      <span className="brand">Smart Café</span>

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
