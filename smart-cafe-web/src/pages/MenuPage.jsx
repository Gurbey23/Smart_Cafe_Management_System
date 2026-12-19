import { useEffect, useState } from "react";
import { categoryLabel } from "../services/categoryLabels";
import { Link, useParams } from "react-router-dom";
import CustomerHeader from "../components/CustomerHeader";
import ProductDetails from "./ProductDetails";
import { getMenu, getCategories } from "../services/api";
import AllergenFilter from "../components/AllergenFilter";
import "../styles/menu.css";

const API_URL = import.meta.env.VITE_API_URL || "http://localhost:8080";

export default function MenuPage({
  table,
  cart,
  onAddToCart,
  selectedAllergens,
  setSelectedAllergens,
}) {
  const { id } = useParams();

  const [products, setProducts] = useState([]);
  const [category, setCategory] = useState("All products");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [filterOpen, setFilterOpen] = useState(false);
  const [categories, setCategories] = useState(["All products"]);

  useEffect(() => {
    let active = true;

    getMenu(selectedAllergens)
      .then((data) => {
        if (active) {
          setProducts(data);
          setError("");
        }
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
  }, [selectedAllergens]);

  useEffect(() => {
    getCategories()
      .then((data) => {
        setCategories(["All products", ...data]);
      })
      .catch((err) => setError(err.message));
  }, []);

  const cartCount = cart.reduce((total, item) => total + item.quantity, 0);

  const cartTotal = cart.reduce(
    (total, item) => total + item.unitPrice * item.quantity,
    0,
  );

  const filteredProducts =
    category === "All products"
      ? products
      : products.filter((product) => product.category === category);

  return (
    <div className="menu-page">
      <CustomerHeader table={table} cartCount={cartCount} />

      <main className="menu-main">
        <div className="menu-intro">
          <h1>Digital menu</h1>
          <p>Explore our menu and find your next favourite.</p>
        </div>

        <div className="menu-layout">
          <aside className="category-panel">
            <h2>Categories</h2>

            <div className="category-list">
              {categories.map((name) => (
                <button
                  key={name}
                  className={
                    category === name
                      ? "category-button selected"
                      : "category-button"
                  }
                  onClick={() => setCategory(name)}
                >
                  {categoryLabel(name)}
                </button>
              ))}
            </div>

            <div className="category-divider" />

            <button
              className="outline-button"
              onClick={() => setFilterOpen(true)}
            >
              Allergen filters ({selectedAllergens.length})
            </button>

            {selectedAllergens.length > 0 && (
              <button
                className="outline-button cancel-button"
                onClick={() => setSelectedAllergens([])}
              >
                Clear filters
              </button>
            )}
          </aside>

          <section className="products-section">
            <h2>{categoryLabel(category)}</h2>

            <p className="product-count">
              {filteredProducts.length} products · Browse by category
            </p>

            {loading && <p>Loading menu...</p>}

            {error && <p className="error-message">{error}</p>}

            <div className="product-grid">
              {filteredProducts.map((product) => {
                const soldOut =
                  !product.isAvailable || product.stockQuantity === 0;

                return (
                  <article key={product.itemId} className="product-card">
                    <div className="product-image">
                      {product.imageUrl ? (
                        <img
                          src={new URL(product.imageUrl, API_URL).href}
                          alt={product.name}
                        />
                      ) : (
                        <span className="product-placeholder">
                          {product.category.includes("Coffee")
                            ? "☕"
                            : product.category.includes("Drinks")
                              ? "🥤"
                              : product.category.includes("Dessert")
                                ? "🍰"
                                : "🥐"}
                        </span>
                      )}

                      {soldOut && (
                        <span className="sold-out-badge">Sold out</span>
                      )}
                    </div>

                    <div className="product-information">
                      <h3>{product.name}</h3>
                      <p>{product.calories} kcal</p>

                      <div className="product-bottom">
                        <strong>₺{Number(product.price).toFixed(2)}</strong>

                        <Link
                          to={`/menu/${product.itemId}`}
                          className="outline-button view-button"
                        >
                          View
                        </Link>
                      </div>
                    </div>
                  </article>
                );
              })}
            </div>

            {!loading && !error && filteredProducts.length === 0 && (
              <p>No products found.</p>
            )}
          </section>

          <aside className="cart-preview">
            <h2>Your cart</h2>

            <p className="cart-table">
              {table.tableNumber} · {cartCount} items
            </p>

            {cart.length === 0 ? (
              <div className="empty-cart-preview">Your cart is empty.</div>
            ) : (
              <div className="cart-preview-items">
                {cart.map((item) => (
                  <div className="cart-preview-item" key={item.lineId}>
                    <strong>
                      {item.quantity} × {item.name}
                    </strong>

                    {item.sizeLabel && <small>{item.sizeLabel}</small>}

                    {item.addOnNames.length > 0 && (
                      <small>{item.addOnNames.join(", ")}</small>
                    )}

                    {item.removedIngredients.length > 0 && (
                      <small>
                        Without: {item.removedIngredients.join(", ")}
                      </small>
                    )}

                    <span>₺{(item.quantity * item.unitPrice).toFixed(2)}</span>
                  </div>
                ))}
              </div>
            )}

            <div className="cart-total">
              <strong>Total</strong>
              <strong>₺{cartTotal.toFixed(2)}</strong>
            </div>

            <Link to="/cart" className="dark-button">
              View cart
            </Link>

            <Link to="/ai" className="outline-button">
              Ask AI Assistant
            </Link>
          </aside>
        </div>
      </main>

      {filterOpen && (
        <AllergenFilter
          selectedAllergens={selectedAllergens}
          onApply={(values) => {
            setSelectedAllergens(values);
            setFilterOpen(false);
          }}
          onClose={() => setFilterOpen(false)}
        />
      )}
      {id && <ProductDetails key={id} id={id} onAddToCart={onAddToCart} />}
    </div>
  );
}
