import { useState } from "react";

export default function MenuItemForm({
  item,
  categories,
  allergens,
  addOns,
  onSave,
  onClose,
  busy,
}) {
  const [form, setForm] = useState({
    name: item?.name || "",
    category: item?.category || "",
    price: item?.price ?? "",
    description: item?.description || "",
    calories: item?.calories ?? 0,
    ingredients: item?.ingredients || "",
    removableIngredients: item?.removableIngredients?.join(", ") || "",
    stockQuantity: item?.stockQuantity ?? 20,
    lowStockThreshold: item?.lowStockThreshold ?? 5,
    isAvailable: item?.isAvailable ?? true,
    sizes: item?.sizes || [],
    addOnIds: item?.addOns?.map((a) => a.addonId) || [],
    allergens: item?.allergens || [],
  });

  function change(field, value) {
    setForm((previous) => ({
      ...previous,
      [field]: value,
    }));
  }

  function toggleAddOn(id) {
    change(
      "addOnIds",
      form.addOnIds.includes(id)
        ? form.addOnIds.filter((value) => value !== id)
        : [...form.addOnIds, id],
    );
  }

  function toggleAllergen(allergen) {
    const exists = form.allergens.some(
      (a) => a.allergenId === allergen.allergenId,
    );

    change(
      "allergens",
      exists
        ? form.allergens.filter((a) => a.allergenId !== allergen.allergenId)
        : [...form.allergens, { ...allergen, containsTrace: false }],
    );
  }

  function toggleTrace(id) {
    change(
      "allergens",
      form.allergens.map((a) =>
        a.allergenId === id ? { ...a, containsTrace: !a.containsTrace } : a,
      ),
    );
  }

  function updateSize(index, field, value) {
    change(
      "sizes",
      form.sizes.map((size, i) =>
        i === index ? { ...size, [field]: value } : size,
      ),
    );
  }

  function addSize() {
    const code = ["S", "M", "L"].find(
      (value) => !form.sizes.some((size) => size.sizeCode === value),
    );

    if (!code) return;

    change("sizes", [
      ...form.sizes,
      {
        sizeCode: code,
        sizeLabel: {
          S: "Small",
          M: "Medium",
          L: "Large",
        }[code],
        priceDelta: 0,
        isDefault: form.sizes.length === 0,
      },
    ]);
  }

  function handleSubmit(event) {
    event.preventDefault();

    onSave({
      ...form,
      name: form.name.trim(),
      category: form.category.trim(),
      price: Number(form.price),
      calories: Number(form.calories),
      stockQuantity: Number(form.stockQuantity),
      lowStockThreshold: Number(form.lowStockThreshold),
      removableIngredients: form.removableIngredients
        .split(",")
        .map((value) => value.trim())
        .filter(Boolean),
      sizes: form.sizes.map((size) => ({
        sizeCode: size.sizeCode,
        sizeLabel: size.sizeLabel,
        priceDelta: Number(size.priceDelta),
        isDefault: size.isDefault,
      })),
    });
  }

  return (
    <div className="product-overlay">
      <section
        className="product-modal admin-modal"
        role="dialog"
        aria-modal="true"
        aria-labelledby="admin-form-title"
      >
        <button
          className="close-button"
          onClick={onClose}
          disabled={busy}
          aria-label="Close form"
        >
          ×
        </button>

        <h2 id="admin-form-title">{item ? "Edit product" : "Add product"}</h2>

        <form className="admin-form" onSubmit={handleSubmit}>
          <label>
            Product name
            <input
              value={form.name}
              onChange={(e) => change("name", e.target.value)}
              maxLength={120}
              required
            />
          </label>

          <label>
            Category
            <input
              list="menu-categories"
              value={form.category}
              onChange={(e) => change("category", e.target.value)}
              maxLength={60}
              required
            />
            <datalist id="menu-categories">
              {categories.map((category) => (
                <option key={category} value={category} />
              ))}
            </datalist>
          </label>

          <div className="admin-form-grid">
            {[
              ["price", "Price (₺)"],
              ["calories", "Calories"],
              ["stockQuantity", "Stock quantity"],
              ["lowStockThreshold", "Low stock threshold"],
            ].map(([field, label]) => (
              <label key={field}>
                {label}
                <input
                  type="number"
                  min="0"
                  step={field === "price" ? "0.01" : "1"}
                  value={form[field]}
                  onChange={(e) => change(field, e.target.value)}
                  required
                />
              </label>
            ))}
          </div>

          <label>
            Description
            <textarea
              value={form.description}
              onChange={(e) => change("description", e.target.value)}
              rows={3}
            />
          </label>

          <label>
            Ingredients
            <textarea
              value={form.ingredients}
              onChange={(e) => change("ingredients", e.target.value)}
              rows={3}
              required
            />
          </label>

          <label>
            Removable ingredients
            <input
              value={form.removableIngredients}
              onChange={(e) => change("removableIngredients", e.target.value)}
              placeholder="Ice, Milk Foam, Cinnamon"
            />
          </label>

          <label className="admin-check">
            <input
              type="checkbox"
              checked={form.isAvailable}
              onChange={(e) => change("isAvailable", e.target.checked)}
            />
            Available for ordering
          </label>

          <div className="detail-section">
            <h3>Product sizes</h3>

            {form.sizes.map((size, index) => (
              <div className="admin-size-row" key={size.sizeCode}>
                <strong>{size.sizeCode}</strong>

                <input
                  aria-label="Size label"
                  value={size.sizeLabel}
                  onChange={(e) =>
                    updateSize(index, "sizeLabel", e.target.value)
                  }
                  maxLength={30}
                  required
                />

                <input
                  aria-label="Extra price"
                  type="number"
                  min="0"
                  step="0.01"
                  value={size.priceDelta}
                  onChange={(e) =>
                    updateSize(index, "priceDelta", e.target.value)
                  }
                  required
                />

                <label className="admin-check">
                  <input
                    type="radio"
                    name="defaultSize"
                    checked={size.isDefault}
                    onChange={() =>
                      change(
                        "sizes",
                        form.sizes.map((value, i) => ({
                          ...value,
                          isDefault: i === index,
                        })),
                      )
                    }
                  />
                  Default
                </label>

                <button
                  type="button"
                  className="remove-button"
                  onClick={() => {
                    const sizes = form.sizes.filter((_, i) => i !== index);

                    if (sizes.length && !sizes.some((s) => s.isDefault)) {
                      sizes[0] = {
                        ...sizes[0],
                        isDefault: true,
                      };
                    }

                    change("sizes", sizes);
                  }}
                >
                  Remove
                </button>
              </div>
            ))}

            <button
              type="button"
              className="outline-button"
              disabled={form.sizes.length >= 3}
              onClick={addSize}
            >
              + Add size
            </button>
          </div>

          <div className="detail-section">
            <h3>Available add-ons</h3>

            {addOns.map((addon) => (
              <label className="admin-check" key={addon.addonId}>
                <input
                  type="checkbox"
                  checked={form.addOnIds.includes(addon.addonId)}
                  onChange={() => toggleAddOn(addon.addonId)}
                />
                {addon.name} (+₺{addon.extraPrice})
              </label>
            ))}
          </div>

          <div className="detail-section">
            <h3>Allergens</h3>

            {allergens.map((allergen) => {
              const selected = form.allergens.find(
                (a) => a.allergenId === allergen.allergenId,
              );

              return (
                <div className="admin-allergen-row" key={allergen.allergenId}>
                  <label className="admin-check">
                    <input
                      type="checkbox"
                      checked={Boolean(selected)}
                      onChange={() => toggleAllergen(allergen)}
                    />
                    {allergen.name}
                  </label>

                  {selected && (
                    <label className="admin-check">
                      <input
                        type="checkbox"
                        checked={selected.containsTrace}
                        onChange={() => toggleTrace(allergen.allergenId)}
                      />
                      Contains trace
                    </label>
                  )}
                </div>
              );
            })}
          </div>

          <button className="checkout-button" type="submit" disabled={busy}>
            {busy ? "Saving..." : "Save product"}
          </button>
        </form>
      </section>
    </div>
  );
}
