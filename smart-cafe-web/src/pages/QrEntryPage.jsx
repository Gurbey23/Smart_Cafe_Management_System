import { useEffect, useRef, useState } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import { enterTable } from "../services/api";
import { getGuestSessionId } from "../services/guestSession";

export default function QrEntryPage({ onTableEnter }) {
  const { token } = useParams();
  const navigate = useNavigate();
  const request = useRef(null);
  const [error, setError] = useState("");

  useEffect(() => {
    let active = true;

    if (request.current?.token !== token) {
      request.current = {
        token,
        promise: enterTable({
          qrToken: token,
          guestSessionId: getGuestSessionId(),
        }),
      };
    }

    request.current.promise
      .then((table) => {
        if (!active) return;
        onTableEnter(table);
        navigate("/menu", { replace: true });
      })
      .catch((err) => {
        if (active) setError(err.message);
      });

    return () => {
      active = false;
    };
  }, [token, navigate, onTableEnter]);

  return (
    <div className="welcome-page">
      <header className="welcome-header">
        <Link to="/" className="brand">
          Smart Café
        </Link>
      </header>

      <main className="welcome-main">
        <section className="welcome-card">
          <h2>Connecting to your table</h2>

          {error ? (
            <>
              <p className="error-message">{error}</p>
              <Link to="/" className="outline-button">
                Enter table code
              </Link>
            </>
          ) : (
            <p>Validating QR code...</p>
          )}
        </section>
      </main>
    </div>
  );
}
