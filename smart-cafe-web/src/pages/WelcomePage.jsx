import { useState } from "react";
import { Link, useNavigate } from "react-router-dom";
import { enterTable } from "../services/api";
import { getGuestSessionId } from "../services/guestSession";

export default function WelcomePage({ onTableEnter }) {
  const [code, setCode] = useState("");
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);

  const navigate = useNavigate();

  async function handleSubmit(event) {
    event.preventDefault();
    setError("");

    if (!/^\d{4}$/.test(code)) {
      setError("Please enter a valid 4-digit table code.");
      return;
    }

    setLoading(true);

    try {
      const table = await enterTable({
        fallbackCode: code,
        guestSessionId: getGuestSessionId(),
      });

      onTableEnter(table);
      navigate("/menu");
    } catch (err) {
      setError(err.message || "Invalid table code.");
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="welcome-page">
      <header className="welcome-header">
        <Link to="/" className="brand">
          Smart Café
        </Link>

        <nav className="welcome-nav">
          <Link to="/map">Live Table Map</Link>
          <Link to="/staff/login">Staff Login</Link>
        </nav>
      </header>

      <main className="welcome-main">
        <div className="welcome-intro">
          <h1>Welcome to Smart Café</h1>
          <p>Your table, your favourites, your way.</p>
        </div>

        <section className="welcome-card">
          <h2>Start your visit</h2>

          <p className="welcome-description">
            Enter the four-digit code printed on your table.
          </p>

          <form onSubmit={handleSubmit}>
            <label htmlFor="table-code">Table code</label>

            <input
              id="table-code"
              type="text"
              inputMode="numeric"
              maxLength={4}
              placeholder="Enter code"
              value={code}
              onChange={(event) => {
                setCode(event.target.value.replace(/\D/g, ""));
                setError("");
              }}
              required
            />

            <div className="welcome-feedback">
              {error && (
                <p className="error-message" role="alert">
                  {error}
                </p>
              )}
            </div>

            <button className="primary-button" type="submit" disabled={loading}>
              {loading ? "Connecting..." : "Open menu"}
            </button>

            <p className="input-help">
              On mobile? Scan the QR label using your camera.
            </p>
          </form>
        </section>
      </main>
    </div>
  );
}
