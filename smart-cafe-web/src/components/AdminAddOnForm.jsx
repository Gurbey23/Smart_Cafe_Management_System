import { useState } from "react";

const emptyForm = {
  name: "",
  addonGroup: "",
  extraPrice: "",
  isAvailable: true,
};

export default function AdminAddOnForm({ addOns, busy, onSave }) {
  const [form, setForm] = useState(emptyForm);

  const groups = [
    ...new Set(addOns.map((addon) => addon.addonGroup).filter(Boolean)),
  ];

  const price = Number(form.extraPrice);

  const canSave =
    form.name.trim() !== "" &&
    form.addonGroup.trim() !== "" &&
    form.extraPrice !== "" &&
    Number.isFinite(price) &&
    price >= 0;

  function change(field, value) {
    setForm((previous) => ({
      ...previous,
      [field]: value,
    }));
  }

  async function handleSubmit(event) {
    event.preventDefault();

    if (!canSave || busy) return;

    const group = form.addonGroup.trim();

    const existingGroup = groups.find(
      (item) => item.toLowerCase() === group.toLowerCase(),
    );

    const saved = await onSave({
      name: form.name.trim(),
      addonGroup: existingGroup || group,
      extraPrice: price,
      isAvailable: form.isAvailable,
    });

    if (saved) {
      setForm(emptyForm);
    }
  }

  return (
    <section className="checkout-card admin-section">
      <h2>Create add-on</h2>

      <form className="admin-form" onSubmit={handleSubmit}>
        <div className="admin-form-grid">
          <label>
            Add-on name
            <input
              value={form.name}
              onChange={(event) => change("name", event.target.value)}
              placeholder="Caramel Syrup"
              maxLength={80}
              required
              disabled={busy}
            />
          </label>

          <label>
            Add-on group
            <input
              list="addon-groups"
              value={form.addonGroup}
              onChange={(event) => change("addonGroup", event.target.value)}
              placeholder="Syrups"
              maxLength={50}
              required
              disabled={busy}
            />
            <datalist id="addon-groups">
              {groups.map((group) => (
                <option key={group} value={group} />
              ))}
            </datalist>
          </label>

          <label>
            Extra price (₺)
            <input
              type="number"
              min="0"
              step="0.01"
              value={form.extraPrice}
              onChange={(event) => change("extraPrice", event.target.value)}
              placeholder="35.00"
              required
              disabled={busy}
            />
          </label>

          <label className="admin-check">
            <input
              type="checkbox"
              checked={form.isAvailable}
              onChange={(event) => change("isAvailable", event.target.checked)}
              disabled={busy}
            />
            Available
          </label>
        </div>

        <button
          type="submit"
          className="checkout-button"
          disabled={!canSave || busy}
        >
          {busy ? "Saving..." : "Create add-on"}
        </button>
      </form>
    </section>
  );
}
