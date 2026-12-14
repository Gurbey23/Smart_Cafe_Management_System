import { useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import { staffLogin } from "../services/api";

export default function StaffLoginPage({ onLogin }) {
  const navigate = useNavigate();

  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  async function handleSubmit(event) {
    event.preventDefault();

    if (busy) return;

    setBusy(true);
    setError("");

    try {
      const staff = await staffLogin(email, password);

      if (!["MANAGER", "BARISTA"].includes(staff.role)) {
        setError("Please use the mobile application for this role.");
        return;
      }

      onLogin(staff);

      navigate(staff.role === "MANAGER" ? "/admin" : "/barista", {
        replace: true,
      });
    } catch (err) {
      setError(err.message || "Login failed.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="welcome-page">
      <header className="welcome-header">
        <Link to="/" className="brand">
          Smart Café
        </Link>
        <Link to="/">Customer website</Link>
      </header>

      <main className="welcome-main">
        <section className="checkout-card staff-login-card">
          <h1>Staff Login</h1>

          <p className="muted-text">Sign in to access your staff workspace.</p>

          <form className="payment-form" onSubmit={handleSubmit}>
            <label>
              Email
              <input
                type="email"
                value={email}
                onChange={(event) => setEmail(event.target.value)}
                placeholder="name@smartcafe.com"
                autoComplete="username"
                required
              />
            </label>

            <label>
              Password
              <input
                type="password"
                value={password}
                onChange={(event) => setPassword(event.target.value)}
                autoComplete="current-password"
                required
              />
            </label>

            {error && (
              <p className="error-message" role="alert">
                {error}
              </p>
            )}

            <button className="checkout-button" type="submit" disabled={busy}>
              {busy ? "Signing in..." : "Sign in"}
            </button>
          </form>
        </section>
      </main>
    </div>
  );
}
