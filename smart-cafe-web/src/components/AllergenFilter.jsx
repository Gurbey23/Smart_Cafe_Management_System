import { useEffect, useState } from "react";
import { getAllergens } from "../services/api";
import "../styles/assistant.css";

export default function AllergenFilter({
  selectedAllergens,
  onApply,
  onClose,
}) {
  const [allergens, setAllergens] = useState([]);
  const [selected, setSelected] = useState(selectedAllergens);
  const [error, setError] = useState("");

  useEffect(() => {
    getAllergens()
      .then(setAllergens)
      .catch((err) => setError(err.message));
  }, []);

  function toggle(code) {
    setSelected((previous) =>
      previous.includes(code)
        ? previous.filter((item) => item !== code)
        : [...previous, code],
    );
  }

  return (
    <div className="product-overlay">
      <section
        className="product-modal allergen-modal"
        role="dialog"
        aria-modal="true"
        aria-labelledby="filter-title"
      >
        <button
          className="close-button"
          onClick={onClose}
          aria-label="Close filters"
        >
          ×
        </button>

        <h2 id="filter-title">Allergen filters</h2>

        <p className="muted-text">Select the allergens you want to exclude.</p>

        {error && <p className="error-message">{error}</p>}

        {allergens.map((allergen) => (
          <label className="option-row" key={allergen.allergenId}>
            <input
              type="checkbox"
              checked={selected.includes(allergen.badgeCode)}
              onChange={() => toggle(allergen.badgeCode)}
            />

            <div>
              <strong>{allergen.name}</strong>
              <small className="allergen-description">
                {allergen.severityNote}
              </small>
            </div>
          </label>
        ))}

        <p className="allergy-warning">
          Filters do not guarantee an allergen-free meal. Please inform staff
          about serious allergies.
        </p>

        <button className="checkout-button" onClick={() => onApply(selected)}>
          Apply filters
        </button>

        <button
          className="outline-button cancel-button"
          onClick={() => setSelected([])}
        >
          Clear selection
        </button>
      </section>
    </div>
  );
}
