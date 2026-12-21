import { useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";
import { getMenuItem } from "../services/api";
import "../styles/product.css";

const API_URL = import.meta.env.VITE_API_URL || "http://localhost:8080";

export default function ProductDetails({ id, onAddToCart }) {
  const navigate = useNavigate();

  const [product, setProduct] = useState(null);
  const [sizeCode, setSizeCode] = useState("");
  const [selectedAddOns, setSelectedAddOns] = useState([]);
  const [removedIngredients, setRemovedIngredients] = useState([]);
  const [quantity, setQuantity] = useState(1);
  const [error, setError] = useState("");

  useEffect(() => {
    let active = true;

    getMenuItem(id)
      .then((data) => {
        if (!active) return;

        setProduct(data);

        const defaultSize =
          data.sizes.find((size) => size.isDefault) || data.sizes[0];

        setSizeCode(defaultSize?.sizeCode || "");
      })
      .catch((err) => {
        if (active) setError(err.message);
      });

    return () => {
      active = false;
    };
  }, [id]);

  function toggleAddOn(addon) {
    setSelectedAddOns((previous) => {
      if (previous.includes(addon.addonId)) {
        return previous.filter((id) => id !== addon.addonId);
      }

      if (addon.addonGroup.trim().toLowerCase() === "milk options") {
        const sameGroupIds = product.addOns
          .filter(
            (item) => item.addonGroup.trim().toLowerCase() === "milk options",
          )
          .map((item) => item.addonId);

        return [
          ...previous.filter((id) => !sameGroupIds.includes(id)),
          addon.addonId,
        ];
      }

      return [...previous, addon.addonId];
    });
  }

  function toggleIngredient(ingredient) {
    setRemovedIngredients((previous) =>
      previous.includes(ingredient)
        ? previous.filter((item) => item !== ingredient)
        : [...previous, ingredient],
    );
  }

  const close = () => navigate("/menu");

  if (error || !product) {
    return (
      <div className="product-overlay">
        <section className="product-modal">
          <button className="close-button" onClick={close}>
            ×
          </button>
          <p>{error || "Loading product..."}</p>
        </section>
      </div>
    );
  }

  const selectedSize = product.sizes.find((size) => size.sizeCode === sizeCode);

  const addOns = product.addOns.filter((addon) =>
    selectedAddOns.includes(addon.addonId),
  );

  const extraPrice = addOns.reduce(
    (total, addon) => total + Number(addon.extraPrice),
    0,
  );

  const unitPrice =
    Number(product.price) + Number(selectedSize?.priceDelta || 0) + extraPrice;

  const totalPrice = unitPrice * quantity;

  const soldOut = !product.isAvailable || product.stockQuantity === 0;

  const addonGroups = [
    ...new Set(product.addOns.map((addon) => addon.addonGroup)),
  ];

  function handleAddToCart() {
    if (soldOut) return;

    onAddToCart({
      lineId: crypto.randomUUID(),
      itemId: product.itemId,
      name: product.name,
      sizeCode: sizeCode || null,
      sizeLabel: selectedSize?.sizeLabel || "",
      addOnIds: selectedAddOns,
      addOnNames: addOns.map((addon) => addon.name),
      removedIngredients,
      quantity,
      unitPrice,
      stockQuantity: product.stockQuantity,
    });

    navigate("/menu");
  }

  return (
    <div className="product-overlay">
      <section
        className="product-modal"
        role="dialog"
        aria-modal="true"
        aria-labelledby="product-title"
      >
        <button
          className="close-button"
          onClick={close}
          aria-label="Close product details"
        >
          ×
        </button>

        <div className="product-detail-top">
          <div className="detail-image">
            {product.imageUrl ? (
              <img
                src={new URL(product.imageUrl, API_URL).href}
                alt={product.name}
              />
            ) : (
              <span>
                {product.category.includes("Coffee")
                  ? "☕"
                  : product.category.includes("Drinks")
                    ? "🥤"
                    : product.category.includes("Dessert")
                      ? "🍰"
                      : "🥐"}
              </span>
            )}
          </div>

          <div>
            <h2 id="product-title">{product.name}</h2>
            <p>{product.description}</p>
            <p className="muted-text">{product.calories} kcal</p>
            <strong>₺{Number(product.price).toFixed(2)}</strong>
          </div>
        </div>

        <div className="detail-section">
          <h3>Ingredients</h3>
          <p>{product.ingredients}</p>
        </div>

        <div className="detail-section">
          <h3>Allergen information</h3>

          {product.allergens.length === 0 && <p>No allergens listed.</p>}

          <div className="allergen-badges">
            {product.allergens.map((allergen) => (
              <span
                className={
                  allergen.containsTrace
                    ? "allergen-badge trace"
                    : "allergen-badge"
                }
                key={allergen.allergenId}
                title={allergen.severityNote}
              >
                {allergen.containsTrace && "May contain: "}
                {allergen.name}
              </span>
            ))}
          </div>
        </div>

        {product.sizes.length > 0 && (
          <div className="detail-section">
            <h3>Choose your size</h3>

            <div className="size-options">
              {product.sizes.map((size) => (
                <button
                  key={size.sizeId}
                  className={
                    sizeCode === size.sizeCode
                      ? "size-option selected"
                      : "size-option"
                  }
                  onClick={() => setSizeCode(size.sizeCode)}
                >
                  {size.sizeLabel}
                  <small>+₺{size.priceDelta}</small>
                </button>
              ))}
            </div>
          </div>
        )}

        {addonGroups.map((group) => (
          <div className="detail-section" key={group}>
            <h3>{group}</h3>

            {product.addOns
              .filter((addon) => addon.addonGroup === group)
              .map((addon) => (
                <label key={addon.addonId} className="option-row">
                  <input
                    type="checkbox"
                    checked={selectedAddOns.includes(addon.addonId)}
                    onChange={() => toggleAddOn(addon)}
                    disabled={!addon.isAvailable}
                  />

                  <span>{addon.name}</span>

                  <strong>+₺{addon.extraPrice}</strong>
                </label>
              ))}
          </div>
        ))}

        {product.removableIngredients.length > 0 && (
          <div className="detail-section">
            <h3>Remove ingredients</h3>

            {product.removableIngredients.map((ingredient) => (
              <label key={ingredient} className="option-row">
                <input
                  type="checkbox"
                  checked={removedIngredients.includes(ingredient)}
                  onChange={() => toggleIngredient(ingredient)}
                />
                <span>No {ingredient}</span>
              </label>
            ))}

            <p className="muted-text">
              Removing ingredients does not guarantee an allergen-free product.
            </p>
          </div>
        )}

        <div className="detail-footer">
          <div className="quantity-control">
            <button
              disabled={quantity <= 1}
              onClick={() => setQuantity((q) => q - 1)}
            >
              −
            </button>

            <span>{quantity}</span>

            <button
              disabled={quantity >= Math.min(20, product.stockQuantity)}
              onClick={() => setQuantity((q) => q + 1)}
            >
              +
            </button>
          </div>

          <button
            className="add-cart-button"
            disabled={soldOut}
            onClick={handleAddToCart}
          >
            {soldOut ? "Sold out" : `Add to cart · ₺${totalPrice.toFixed(2)}`}
          </button>
        </div>
      </section>
    </div>
  );
}
