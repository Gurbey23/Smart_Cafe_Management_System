DROP TABLE IF EXISTS ai_chat_log CASCADE;
DROP TABLE IF EXISTS payment CASCADE;
DROP TABLE IF EXISTS order_item CASCADE;
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS menu_item_allergen CASCADE;
DROP TABLE IF EXISTS menu_add_on CASCADE;
DROP TABLE IF EXISTS menu_item CASCADE;
DROP TABLE IF EXISTS allergen CASCADE;
DROP TABLE IF EXISTS cafe_table CASCADE;
DROP TABLE IF EXISTS staff_user CASCADE;

DROP TYPE IF EXISTS order_status CASCADE;
DROP TYPE IF EXISTS table_status CASCADE;
DROP TYPE IF EXISTS staff_role CASCADE;

CREATE TYPE order_status AS ENUM (
    'UNDER_REVIEW',
    'PAID',
    'PREPARING',
    'READY',
    'SERVED'
);

CREATE TYPE table_status AS ENUM (
    'VACANT',
    'OCCUPIED',
    'RESERVED'
);

CREATE TYPE staff_role AS ENUM (
    'MANAGER',
    'BARISTA',
    'WAITER'
);

CREATE TABLE staff_user (
    user_id       SERIAL PRIMARY KEY,
    full_name     VARCHAR(120) NOT NULL,
    email         VARCHAR(150) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    role          staff_role NOT NULL,
    created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE cafe_table (
    table_id      SERIAL PRIMARY KEY,
    table_number  VARCHAR(20) NOT NULL UNIQUE,
    qr_token      VARCHAR(100) NOT NULL UNIQUE,
    fallback_code CHAR(4) NOT NULL UNIQUE,
    capacity      INT NOT NULL CHECK (capacity > 0),
    status        table_status NOT NULL DEFAULT 'VACANT',
    updated_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE allergen (
    allergen_id   SERIAL PRIMARY KEY,
    name          VARCHAR(80) NOT NULL UNIQUE,
    badge_code    VARCHAR(30) NOT NULL UNIQUE,
    severity_note VARCHAR(255)
);

CREATE TABLE menu_item (
    item_id               SERIAL PRIMARY KEY,
    name                  VARCHAR(120) NOT NULL UNIQUE,
    category              VARCHAR(60) NOT NULL,
    price                 NUMERIC(10, 2) NOT NULL CHECK (price >= 0),
    ingredients           TEXT NOT NULL,
    removable_ingredients JSONB NOT NULL DEFAULT '[]'::jsonb,
    is_available          BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE menu_item_allergen (
    item_id        INT NOT NULL REFERENCES menu_item(item_id) ON DELETE CASCADE,
    allergen_id    INT NOT NULL REFERENCES allergen(allergen_id) ON DELETE RESTRICT,
    contains_trace BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (item_id, allergen_id)
);

CREATE TABLE menu_add_on (
    addon_id     SERIAL PRIMARY KEY,
    name         VARCHAR(100) NOT NULL UNIQUE,
    extra_price  NUMERIC(10, 2) NOT NULL CHECK (extra_price >= 0),
    is_available BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE orders (
    order_id           SERIAL PRIMARY KEY,
    table_id           INT NOT NULL REFERENCES cafe_table(table_id) ON DELETE RESTRICT,
    handled_by_user_id INT REFERENCES staff_user(user_id) ON DELETE SET NULL,
    status             order_status NOT NULL DEFAULT 'UNDER_REVIEW',
    total_amount       NUMERIC(10, 2) NOT NULL CHECK (total_amount >= 0),
    created_at         TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    paid_at            TIMESTAMP,
    expires_at         TIMESTAMP NOT NULL
);

CREATE TABLE order_item (
    order_item_id       SERIAL PRIMARY KEY,
    order_id            INT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    item_id             INT NOT NULL REFERENCES menu_item(item_id) ON DELETE RESTRICT,
    quantity            INT NOT NULL CHECK (quantity > 0),
    unit_price          NUMERIC(10, 2) NOT NULL CHECK (unit_price >= 0),
    removed_ingredients JSONB NOT NULL DEFAULT '[]'::jsonb,
    selected_add_ons    JSONB NOT NULL DEFAULT '[]'::jsonb
);

CREATE TABLE payment (
    payment_id   SERIAL PRIMARY KEY,
    order_id     INT NOT NULL UNIQUE REFERENCES orders(order_id) ON DELETE CASCADE,
    masked_card  VARCHAR(25) NOT NULL,
    amount       NUMERIC(10, 2) NOT NULL CHECK (amount >= 0),
    tx_status    VARCHAR(30) NOT NULL,
    paid_at      TIMESTAMP
);

CREATE TABLE ai_chat_log (
    log_id             SERIAL PRIMARY KEY,
    table_id           INT REFERENCES cafe_table(table_id) ON DELETE SET NULL,
    selected_allergens JSONB NOT NULL DEFAULT '[]'::jsonb,
    user_query         TEXT NOT NULL,
    ai_response        TEXT NOT NULL,
    allergen_checked   BOOLEAN NOT NULL DEFAULT FALSE,
    created_at         TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_cafe_table_status ON cafe_table(status);
CREATE INDEX idx_cafe_table_qr_token ON cafe_table(qr_token);
CREATE INDEX idx_cafe_table_fallback_code ON cafe_table(fallback_code);
CREATE INDEX idx_menu_item_category_available ON menu_item(category, is_available);
CREATE INDEX idx_menu_item_allergen_allergen ON menu_item_allergen(allergen_id);
CREATE INDEX idx_orders_table_status ON orders(table_id, status);
CREATE INDEX idx_orders_status_created_at ON orders(status, created_at);
CREATE INDEX idx_orders_expires_at ON orders(expires_at) WHERE status = 'UNDER_REVIEW';
CREATE INDEX idx_order_item_order_id ON order_item(order_id);
CREATE INDEX idx_ai_chat_log_table_id ON ai_chat_log(table_id, created_at DESC);

INSERT INTO cafe_table (table_number, qr_token, fallback_code, capacity, status) VALUES
('T01', 'QR_T01_8412', '1001', 2, 'VACANT'),
('T02', 'QR_T02_3920', '1002', 2, 'VACANT'),
('T03', 'QR_T03_5174', '1003', 4, 'VACANT'),
('T04', 'QR_T04_6608', '1004', 4, 'RESERVED'),
('T05', 'QR_T05_9910', '1005', 4, 'VACANT'),
('T06', 'QR_T06_2481', '1006', 2, 'VACANT'),
('T07', 'QR_T07_7359', '1007', 6, 'VACANT'),
('T08', 'QR_T08_4093', '1008', 4, 'VACANT'),
('T09', 'QR_T09_8826', '1009', 2, 'VACANT'),
('T10', 'QR_T10_1547', '1010', 6, 'VACANT');

INSERT INTO staff_user (full_name, email, password_hash, role) VALUES
('Selin Demir', 'manager@smartcafe.local', '$2a$10$examplehashmanager00000000000000000000000000000000000', 'MANAGER'),
('Kerem Kaya', 'barista@smartcafe.local', '$2a$10$examplehashbarista00000000000000000000000000000000000', 'BARISTA'),
('Deniz Arslan', 'waiter1@smartcafe.local', '$2a$10$examplehashwaiter10000000000000000000000000000000000', 'WAITER'),
('Mert Yildiz', 'waiter2@smartcafe.local', '$2a$10$examplehashwaiter20000000000000000000000000000000000', 'WAITER');

INSERT INTO allergen (name, badge_code, severity_note) VALUES
('Tree Nuts & Peanuts', 'NUTS', 'High risk for individuals with nut allergies.'),
('Dairy & Milk Products', 'DAIRY', 'Contains milk, cream, butter, or cheese.'),
('Gluten', 'GLUTEN', 'Contains wheat or gluten-bearing grains.'),
('Soy', 'SOY', 'Contains soy milk, soy sauce, or soy lecithin.'),
('Eggs', 'EGGS', 'Contains whole egg or egg-based ingredients.');

INSERT INTO menu_add_on (name, extra_price, is_available) VALUES
('Almond Milk', 25.00, TRUE),
('Oat Milk', 25.00, TRUE),
('Extra Espresso Shot', 30.00, TRUE),
('Vanilla Syrup', 20.00, TRUE);

INSERT INTO menu_item (name, category, price, ingredients, removable_ingredients, is_available) VALUES
-- Drinks (9)
('Espresso', 'Hot Coffee', 80.00,
 'Finely ground roasted coffee beans, hot filtered water.',
 '[]'::jsonb, TRUE),
('Classic Latte', 'Hot Coffee', 110.00,
 'Double espresso shot, steamed cow milk, light milk foam.',
 '["Milk Foam"]'::jsonb, TRUE),
('Cappuccino', 'Hot Coffee', 110.00,
 'Espresso, steamed cow milk, thick milk foam, optional cinnamon.',
 '["Cinnamon", "Milk Foam"]'::jsonb, TRUE),
('Americano', 'Hot Coffee', 90.00,
 'Espresso, hot filtered water.',
 '[]'::jsonb, TRUE),
('Iced Oat Latte', 'Iced Drinks', 120.00,
 'Cold-brewed espresso, oat milk, ice cubes.',
 '["Ice"]'::jsonb, TRUE),
('Iced Caramel Macchiato', 'Iced Drinks', 125.00,
 'Cold cow milk, vanilla flavoring, espresso, caramel drizzle, ice cubes.',
 '["Ice", "Caramel Drizzle"]'::jsonb, TRUE),
('Matcha Latte', 'Hot Coffee', 125.00,
 'Japanese matcha green tea powder, steamed cow milk, hot water.',
 '["Milk Foam"]'::jsonb, TRUE),
('Iced Soy Latte', 'Iced Drinks', 120.00,
 'Espresso, soy milk, ice cubes.',
 '["Ice"]'::jsonb, TRUE),
('Lemonade & Mint', 'Iced Drinks', 95.00,
 'Freshly squeezed lemon juice, water, sugar syrup, fresh mint leaves, ice cubes.',
 '["Ice", "Mint Leaves", "Sugar Syrup"]'::jsonb, TRUE),

-- Desserts & Bakery (5)
('San Sebastian Cheesecake', 'Desserts', 145.00,
 'Cream cheese, fresh heavy cream, eggs, granulated sugar, wheat flour, vanilla extract.',
 '[]'::jsonb, TRUE),
('Almond Croissant', 'Bakery', 105.00,
 'Wheat flour, butter, almond flour, sliced almonds, yeast, sugar, eggs.',
 '["Sliced Almonds"]'::jsonb, TRUE),
('Chia Pudding', 'Desserts', 115.00,
 'Chia seeds, coconut milk, maple syrup, strawberries, blueberries.',
 '["Strawberries", "Blueberries"]'::jsonb, TRUE),
('Hazelnut Brownie', 'Desserts', 130.00,
 'Dark chocolate (cocoa mass, soy lecithin, sugar), butter, eggs, wheat flour, roasted hazelnuts.',
 '["Roasted Hazelnuts"]'::jsonb, TRUE),
('Cinnamon Roll', 'Bakery', 100.00,
 'Wheat flour, butter, milk, eggs, brown sugar, ground cinnamon.',
 '["Cinnamon"]'::jsonb, TRUE),

-- Savory & Snacks (3)
('Cheese Toastie', 'Savory & Snacks', 120.00,
 'Whole wheat bread, cheddar cheese, white cheese, butter.',
 '["Butter"]'::jsonb, TRUE),
('Basil Mozzarella Sandwich', 'Savory & Snacks', 140.00,
 'Ciabatta bread (wheat flour, olive oil, yeast, salt), fresh mozzarella cheese, tomatoes, basil pesto (fresh basil, olive oil, pine nuts, parmesan cheese).',
 '["Tomatoes", "Pesto Sauce"]'::jsonb, TRUE),
('Soy Glazed Veggie Wrap', 'Savory & Snacks', 135.00,
 'Wheat tortilla wrap, zucchini, carrots, red bell pepper, soy sauce, sesame oil.',
 '[]'::jsonb, TRUE);

INSERT INTO menu_item_allergen (item_id, allergen_id, contains_trace)
SELECT m.item_id, a.allergen_id, FALSE
FROM menu_item m
JOIN allergen a ON (
    (m.name IN ('Classic Latte', 'Cappuccino', 'Iced Caramel Macchiato', 'Matcha Latte', 'San Sebastian Cheesecake', 'Almond Croissant', 'Hazelnut Brownie', 'Cinnamon Roll', 'Cheese Toastie', 'Basil Mozzarella Sandwich') AND a.badge_code = 'DAIRY')
    OR
    (m.name IN ('San Sebastian Cheesecake', 'Almond Croissant', 'Hazelnut Brownie', 'Cinnamon Roll', 'Cheese Toastie', 'Basil Mozzarella Sandwich', 'Soy Glazed Veggie Wrap') AND a.badge_code = 'GLUTEN')
    OR
    (m.name IN ('San Sebastian Cheesecake', 'Almond Croissant', 'Hazelnut Brownie', 'Cinnamon Roll') AND a.badge_code = 'EGGS')
    OR
    (m.name IN ('Almond Croissant', 'Hazelnut Brownie', 'Basil Mozzarella Sandwich') AND a.badge_code = 'NUTS')
    OR
    (m.name IN ('Iced Soy Latte', 'Hazelnut Brownie', 'Soy Glazed Veggie Wrap') AND a.badge_code = 'SOY')
);