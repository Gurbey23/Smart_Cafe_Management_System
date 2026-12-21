import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import CustomerHeader from "../components/CustomerHeader";
import AllergenFilter from "../components/AllergenFilter";
import { recommendMenu, getAiHistory } from "../services/api";
import { getGuestSessionId } from "../services/guestSession";
import {
  useTableSession,
  getTableSessionError,
} from "../services/tableSession";
import "../styles/assistant.css";

export default function AiPage({
  table,
  cart,
  selectedAllergens,
  setSelectedAllergens,
}) {
  const { refreshTable } = useTableSession();

  const guestSessionId = getGuestSessionId();

  const recommendationKey = `ai-recommendations:${guestSessionId}:${table.tableId}`;

  const allergenKey = [...selectedAllergens].sort().join("|");

  const [query, setQuery] = useState("");
  const [messages, setMessages] = useState([]);

  const [savedRecommendations, setSavedRecommendations] = useState(() => {
    try {
      return JSON.parse(sessionStorage.getItem(recommendationKey));
    } catch {
      return null;
    }
  });

  const [filterOpen, setFilterOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [now, setNow] = useState(Date.now);

  const tableError = getTableSessionError(table, now);

  const recommendations =
    savedRecommendations?.allergenKey === allergenKey &&
    Array.isArray(savedRecommendations.items)
      ? savedRecommendations.items
      : [];

  const cartCount = cart.reduce((sum, item) => sum + item.quantity, 0);

  useEffect(() => {
    const timer = setInterval(() => {
      setNow(Date.now());
    }, 1000);

    return () => clearInterval(timer);
  }, []);

  useEffect(() => {
    let active = true;

    getAiHistory(table.tableId, guestSessionId)
      .then((history) => {
        if (!active) return;

        const sorted = [...history].sort(
          (a, b) => new Date(a.createdAt) - new Date(b.createdAt),
        );

        setMessages(
          sorted.flatMap((item) => [
            {
              role: "user",
              text: item.userQuery,
            },
            {
              role: "assistant",
              text: item.aiResponse,
            },
          ]),
        );
      })
      .catch((err) => {
        if (active) setError(err.message);
      })
      .finally(() => {
        if (active) setLoading(false);
      });

    return () => {
      active = false;
    };
  }, [table.tableId, guestSessionId]);

  function saveRecommendations(items) {
    const data = {
      allergenKey,
      items,
    };

    setSavedRecommendations(data);

    try {
      sessionStorage.setItem(recommendationKey, JSON.stringify(data));
    } catch {
      // Recommendations remain available in the current page.
    }
  }

  async function handleSend(event) {
    event.preventDefault();

    const message = query.trim();

    if (!message || busy || loading) return;

    const currentSessionError = getTableSessionError(table);

    if (currentSessionError) {
      setError(currentSessionError);
      return;
    }

    setBusy(true);
    setError("");

    try {
      const latestTable = await refreshTable();
      const sessionError = getTableSessionError(latestTable);

      if (sessionError) {
        throw new Error(sessionError);
      }

      setMessages((previous) => [
        ...previous,
        {
          role: "user",
          text: message,
        },
      ]);

      setQuery("");

      const result = await recommendMenu({
        tableId: table.tableId,
        guestSessionId,
        query: message,
        selectedAllergens,
      });

      setMessages((previous) => [
        ...previous,
        {
          role: "assistant",
          text: result.reply,
        },
      ]);

      saveRecommendations(result.recommendedItems || []);
    } catch (err) {
      setError(err.message);
      setQuery(message);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="menu-page">
      <CustomerHeader table={table} cartCount={cartCount} />

      <main className="checkout-main">
        <Link to="/menu" className="back-link">
          ← Back to menu
        </Link>

        <h1>AI Assistant</h1>

        <div className="assistant-layout">
          <section className="checkout-card">
            <h2>Your preferences</h2>

            <button
              className="outline-button"
              onClick={() => setFilterOpen(true)}
              disabled={busy}
            >
              Allergen filters ({selectedAllergens.length})
            </button>

            <div className="allergen-badges preferences">
              {selectedAllergens.map((allergen) => (
                <span className="allergen-badge" key={allergen}>
                  {allergen.replaceAll("_", " ")}
                </span>
              ))}
            </div>

            <p className="allergy-warning">
              Please verify ingredients with staff if you have a serious food
              allergy.
            </p>

            <h3>Suggested questions</h3>

            {[
              "What coffee would you recommend?",
              "Show me dairy-free drinks.",
              "Recommend a light dessert.",
            ].map((question) => (
              <button
                className="outline-button suggestion-button"
                key={question}
                onClick={() => setQuery(question)}
                disabled={busy || Boolean(tableError)}
              >
                {question}
              </button>
            ))}
          </section>

          <section className="checkout-card assistant-card">
            <h2>Smart Café Assistant</h2>

            <div className="chat-messages">
              <div className="chat-bubble assistant">
                Hello! I can help you explore our menu based on your
                preferences.
              </div>

              {messages.map((message, index) => (
                <div className={`chat-bubble ${message.role}`} key={index}>
                  {message.text}
                </div>
              ))}

              {loading && <p>Loading chat...</p>}

              {busy && <p>Finding recommendations...</p>}
            </div>

            {error && (
              <p className="error-message" role="alert">
                {error}
              </p>
            )}

            {recommendations.length > 0 && (
              <div className="recommendation-list">
                <h3>Recommended products</h3>

                {recommendations.map((item) => (
                  <article className="recommendation-item" key={item.itemId}>
                    <div>
                      <strong>{item.name}</strong>

                      <p className="muted-text">{item.calories} kcal</p>
                    </div>

                    <strong>₺{Number(item.price).toFixed(2)}</strong>

                    <Link
                      className="outline-button"
                      to={`/menu/${item.itemId}`}
                    >
                      View
                    </Link>
                  </article>
                ))}
              </div>
            )}

            {tableError && (
              <p className="error-message" role="alert">
                {tableError}
              </p>
            )}

            <form className="chat-form" onSubmit={handleSend}>
              <input
                value={query}
                onChange={(event) => setQuery(event.target.value)}
                placeholder={
                  tableError
                    ? "Table session unavailable"
                    : "Ask about our menu..."
                }
                maxLength={500}
                aria-label="Message"
                disabled={busy || Boolean(tableError)}
              />

              <button
                type="submit"
                disabled={
                  !query.trim() || busy || loading || Boolean(tableError)
                }
              >
                Send
              </button>
            </form>
          </section>
        </div>
      </main>

      {filterOpen && (
        <AllergenFilter
          selectedAllergens={selectedAllergens}
          onApply={(values) => {
            setSelectedAllergens(values);
            saveRecommendations([]);
            setFilterOpen(false);
          }}
          onClose={() => setFilterOpen(false)}
        />
      )}
    </div>
  );
}
