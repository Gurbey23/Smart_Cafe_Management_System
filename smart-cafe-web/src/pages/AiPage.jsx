import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import CustomerHeader from "../components/CustomerHeader";
import AllergenFilter from "../components/AllergenFilter";
import { recommendMenu, getAiHistory } from "../services/api";
import { getGuestSessionId } from "../services/guestSession";
import "../styles/assistant.css";

export default function AiPage({
  table,
  cart,
  selectedAllergens,
  setSelectedAllergens,
}) {
  const [query, setQuery] = useState("");
  const [messages, setMessages] = useState([]);
  const [recommendations, setRecommendations] = useState([]);
  const [filterOpen, setFilterOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  const guestSessionId = getGuestSessionId();

  const cartCount = cart.reduce((sum, item) => sum + item.quantity, 0);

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

  async function handleSend(event) {
    event.preventDefault();

    const message = query.trim();

    if (!message || busy || loading) return;

    setBusy(true);
    setError("");
    setRecommendations([]);

    setMessages((previous) => [...previous, { role: "user", text: message }]);

    setQuery("");

    try {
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

      setRecommendations(result.recommendedItems || []);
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
                disabled={busy}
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

            {error && <p className="error-message">{error}</p>}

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

            <form className="chat-form" onSubmit={handleSend}>
              <input
                value={query}
                onChange={(event) => setQuery(event.target.value)}
                placeholder="Ask about our menu..."
                maxLength={500}
                aria-label="Message"
                disabled={busy}
              />

              <button type="submit" disabled={!query.trim() || busy || loading}>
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
            setRecommendations([]);
            setFilterOpen(false);
          }}
          onClose={() => setFilterOpen(false)}
        />
      )}
    </div>
  );
}
