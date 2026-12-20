DROP TABLE IF EXISTS ai_chat_log CASCADE;
DROP TABLE IF EXISTS payment CASCADE;
DROP TABLE IF EXISTS order_item CASCADE;
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS menu_item_size CASCADE;
DROP TABLE IF EXISTS menu_item_add_on CASCADE;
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
    'SERVED',
    'CANCELLED',
    'EXPIRED'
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
    created_at    TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE cafe_table (
    table_id      SERIAL PRIMARY KEY,
    table_number  VARCHAR(20) NOT NULL UNIQUE,
    qr_token      VARCHAR(100) NOT NULL UNIQUE,
    fallback_code CHAR(4) NOT NULL UNIQUE,
    capacity      INT NOT NULL CHECK (capacity > 0),
    status        table_status NOT NULL DEFAULT 'VACANT',
    zone          VARCHAR(60) NOT NULL DEFAULT 'Main seating',
    is_active     BOOLEAN NOT NULL DEFAULT TRUE,
    qr_rotated_at      TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    session_expires_at TIMESTAMPTZ,
    session_extended   BOOLEAN NOT NULL DEFAULT FALSE,
    waiter_alert_sent  BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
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
    description           TEXT NOT NULL DEFAULT '',
    calories              INT NOT NULL DEFAULT 0 CHECK (calories >= 0),
    ingredients           TEXT NOT NULL,
    removable_ingredients JSONB NOT NULL DEFAULT '[]'::jsonb,
    stock_quantity        INT NOT NULL DEFAULT 20 CHECK (stock_quantity >= 0),
    low_stock_threshold   INT NOT NULL DEFAULT 5 CHECK (low_stock_threshold >= 0),
    image_url             VARCHAR(255),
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
    addon_group  VARCHAR(60) NOT NULL DEFAULT 'Extras',
    extra_price  NUMERIC(10, 2) NOT NULL CHECK (extra_price >= 0),
    is_available BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE menu_item_add_on (
    item_id  INT NOT NULL REFERENCES menu_item(item_id) ON DELETE CASCADE,
    addon_id INT NOT NULL REFERENCES menu_add_on(addon_id) ON DELETE CASCADE,
    PRIMARY KEY (item_id, addon_id)
);

CREATE TABLE menu_item_size (
    size_id     SERIAL PRIMARY KEY,
    item_id     INT NOT NULL REFERENCES menu_item(item_id) ON DELETE CASCADE,
    size_code   VARCHAR(10) NOT NULL CHECK (size_code IN ('S', 'M', 'L')),
    size_label  VARCHAR(30) NOT NULL,
    price_delta NUMERIC(10, 2) NOT NULL DEFAULT 0.00 CHECK (price_delta >= 0),
    is_default  BOOLEAN NOT NULL DEFAULT FALSE,
    UNIQUE (item_id, size_code)
);

CREATE TABLE orders (
    order_id           SERIAL PRIMARY KEY,
    order_code         VARCHAR(20) NOT NULL UNIQUE,
    table_id           INT NOT NULL REFERENCES cafe_table(table_id) ON DELETE RESTRICT,
    guest_session_id   VARCHAR(64) NOT NULL,
    guest_label        VARCHAR(40),
    handled_by_user_id INT REFERENCES staff_user(user_id) ON DELETE SET NULL,
    order_type         VARCHAR(20) NOT NULL DEFAULT 'DINE_IN',
    status             order_status NOT NULL DEFAULT 'UNDER_REVIEW',
    total_amount       NUMERIC(10, 2) NOT NULL CHECK (total_amount >= 0),
    customer_note      TEXT,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    paid_at            TIMESTAMPTZ,
    preparing_at       TIMESTAMPTZ,
    ready_at           TIMESTAMPTZ,
    served_at          TIMESTAMPTZ,
    expires_at         TIMESTAMPTZ NOT NULL
);

CREATE TABLE order_item (
    order_item_id       SERIAL PRIMARY KEY,
    order_id            INT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    item_id             INT NOT NULL REFERENCES menu_item(item_id) ON DELETE RESTRICT,
    quantity            INT NOT NULL CHECK (quantity > 0),
    selected_size       VARCHAR(20),
    unit_price          NUMERIC(10, 2) NOT NULL CHECK (unit_price >= 0),
    removed_ingredients JSONB NOT NULL DEFAULT '[]'::jsonb,
    selected_add_ons    JSONB NOT NULL DEFAULT '[]'::jsonb
);

CREATE TABLE payment (
    payment_id   SERIAL PRIMARY KEY,
    order_id     INT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    masked_card  VARCHAR(25) NOT NULL,
    amount       NUMERIC(10, 2) NOT NULL CHECK (amount >= 0),
    tx_status    VARCHAR(30) NOT NULL,
    paid_at      TIMESTAMPTZ
);

CREATE TABLE ai_chat_log (
    log_id             SERIAL PRIMARY KEY,
    table_id           INT REFERENCES cafe_table(table_id) ON DELETE SET NULL,
    guest_session_id   VARCHAR(64),
    selected_allergens JSONB NOT NULL DEFAULT '[]'::jsonb,
    user_query         TEXT NOT NULL,
    ai_response        TEXT NOT NULL,
    allergen_checked   BOOLEAN NOT NULL DEFAULT FALSE,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_cafe_table_status ON cafe_table(status);
CREATE INDEX idx_cafe_table_qr_token ON cafe_table(qr_token);
CREATE INDEX idx_cafe_table_fallback_code ON cafe_table(fallback_code);
CREATE INDEX idx_menu_item_category_available ON menu_item(category, is_available);
CREATE INDEX idx_menu_item_allergen_allergen ON menu_item_allergen(allergen_id);
CREATE INDEX idx_menu_item_size_item_id ON menu_item_size(item_id);
CREATE INDEX idx_orders_table_status ON orders(table_id, status);
CREATE INDEX idx_orders_guest_session ON orders(guest_session_id, status, expires_at);
CREATE UNIQUE INDEX uq_orders_one_open_cart ON orders(guest_session_id) WHERE status = 'UNDER_REVIEW';
CREATE INDEX idx_orders_status_created_at ON orders(status, created_at);
CREATE INDEX idx_orders_expires_at ON orders(expires_at) WHERE status = 'UNDER_REVIEW';
CREATE INDEX idx_order_item_order_id ON order_item(order_id);
CREATE UNIQUE INDEX uq_payment_one_approved ON payment(order_id) WHERE tx_status = 'APPROVED';
CREATE INDEX idx_ai_chat_log_table_id ON ai_chat_log(table_id, created_at DESC);

INSERT INTO cafe_table (table_number, qr_token, fallback_code, capacity, status, zone, is_active) VALUES
('T01', 'QR_T01_4821', '4821', 2, 'VACANT', 'Main seating', TRUE),
('T02', 'QR_T02_7394', '7394', 2, 'VACANT', 'Main seating', TRUE),
('T03', 'QR_T03_2615', '2615', 4, 'VACANT', 'Main seating', TRUE),
('T04', 'QR_T04_8503', '8503', 4, 'VACANT', 'Main seating', TRUE),
('T05', 'QR_T05_3149', '3149', 4, 'VACANT', 'Main seating', TRUE),
('T06', 'QR_T06_6927', '6927', 2, 'VACANT', 'Main seating', TRUE),
('T07', 'QR_T07_5482', '5482', 4, 'VACANT', 'Main seating', TRUE),
('T08', 'QR_T08_9036', '9036', 4, 'VACANT', 'Main seating', TRUE),
('T09', 'QR_T09_1764', '1764', 2, 'VACANT', 'Main seating', TRUE),
('T10', 'QR_T10_6258', '6258', 4, 'VACANT', 'Main seating', TRUE),
('T11', 'QR_T11_3910', '3910', 4, 'VACANT', 'Main seating', TRUE),
('T12', 'QR_T12_8472', '8472', 4, 'VACANT', 'Main seating', TRUE);

INSERT INTO staff_user (full_name, email, password_hash, role) VALUES
('Gurbuz Cem',      'Gcem@smartcafe.com',      '$2b$10$QiDQ9weDZWuuB8Ozl0PIGuQrJjQbCUA0XNIwKYNEkgW7bK5jCohs2', 'MANAGER'),
('Metehan Aksu',    'Maksu@smartcafe.com',     '$2b$10$TkBr6rCpl3DCEgpfp9kU5u6BGqDZb3ZQdRHTcbvfyZycZJHGcY3i2', 'BARISTA'),
('Safiye Atasalan', 'Satasalan@smartcafe.com', '$2b$10$YbjN1gAJTlYkkD5tTx28K.ipWtcNwUfHy0eG960JhOItcNLW5YUT6', 'WAITER'),
('Mehmet Efe',      'Mefe@smartcafe.com',      '$2b$10$qbubi14lmEabeIqvcdDXJOkwhuDOgu15t03zTe8PP6yNKYbbGf3lW', 'WAITER'),
('Yigit Duzgun',    'Yduzgun@smartcafe.com',   '$2b$10$cIWQyNiEsU7nr9k.DJMEfujOyY1LdK.NDg.IpeLipnl3cCDwF97fO', 'WAITER');

INSERT INTO allergen (name, badge_code, severity_note) VALUES
('Tree Nuts',             'TREE_NUTS', 'High risk for individuals with tree nut allergies.'),
('Peanuts',               'PEANUTS',   'High risk for individuals with peanut allergies.'),
('Dairy & Milk Products', 'DAIRY',     'Contains milk, cream, butter, or cheese.'),
('Gluten',                'GLUTEN',    'Contains wheat or gluten-bearing grains.'),
('Soy',                   'SOY',       'Contains soy milk, soy sauce, or soy lecithin.'),
('Eggs',                  'EGGS',      'Contains whole egg or egg-based ingredients.');

INSERT INTO menu_add_on (name, addon_group, extra_price, is_available) VALUES
('Almond Milk',         'Milk options', 45.00, TRUE),
('Oat Milk',            'Milk options', 45.00, TRUE),
('Extra Espresso Shot', 'Coffee',       50.00, TRUE),
('Vanilla Syrup',       'Syrups',       35.00, TRUE);

INSERT INTO menu_item (name, category, price, description, calories, ingredients, removable_ingredients, stock_quantity, low_stock_threshold, is_available) VALUES

('Espresso', 'Hot Coffee', 120.00,
 'Rich single-origin shot with velvety crema.', 5,
 'Finely ground roasted coffee beans, hot filtered water.',
 '[]'::jsonb, 40, 5, TRUE),
('Classic Latte', 'Hot Coffee', 180.00,
 'Double espresso shot balanced with steamed milk and light foam.', 170,
 'Double espresso shot, steamed cow milk, light milk foam.',
 '["Milk Foam"]'::jsonb, 28, 5, TRUE),
('Cappuccino', 'Hot Coffee', 180.00,
 'Espresso with silky steamed milk, thick foam, and optional cinnamon.', 150,
 'Espresso, steamed cow milk, thick milk foam, optional cinnamon.',
 '["Cinnamon", "Milk Foam"]'::jsonb, 24, 5, TRUE),
('Americano', 'Hot Coffee', 155.00,
 'Smooth espresso diluted with hot filtered water.', 10,
 'Espresso, hot filtered water.',
 '[]'::jsonb, 35, 5, TRUE),
('Iced Oat Latte', 'Iced Drinks', 210.00,
 'Cold-brewed espresso poured over creamy oat milk and ice.', 140,
 'Cold-brewed espresso, oat milk, ice cubes.',
 '["Ice"]'::jsonb, 18, 5, TRUE),
('Iced Caramel Macchiato', 'Iced Drinks', 220.00,
 'Chilled milk layered with vanilla, espresso, and caramel drizzle.', 220,
 'Cold cow milk, vanilla flavoring, espresso, caramel drizzle, ice cubes.',
 '["Ice", "Caramel Drizzle"]'::jsonb, 16, 5, TRUE),
('Matcha Latte', 'Hot Coffee', 225.00,
 'Ceremonial Japanese matcha whisked with steamed milk.', 160,
 'Japanese matcha green tea powder, steamed cow milk, hot water.',
 '["Milk Foam"]'::jsonb, 14, 5, TRUE),
('Iced Soy Latte', 'Iced Drinks', 205.00,
 'Refreshing iced espresso blended with smooth soy milk.', 130,
 'Espresso, soy milk, ice cubes.',
 '["Ice"]'::jsonb, 15, 5, TRUE),
('Lemonade & Mint', 'Iced Drinks', 150.00,
 'Freshly squeezed lemonade infused with garden mint over ice.', 110,
 'Freshly squeezed lemon juice, water, sugar syrup, fresh mint leaves, ice cubes.',
 '["Ice", "Mint Leaves", "Sugar Syrup"]'::jsonb, 20, 5, TRUE),

('San Sebastian Cheesecake', 'Desserts', 275.00,
 'Caramelized Basque-style cheesecake with a creamy center, served with warm milk chocolate sauce.', 390,
 'Cream cheese, fresh heavy cream, eggs, granulated sugar, wheat flour, vanilla extract, milk chocolate sauce (cocoa, milk powder, sugar, soy lecithin).',
 '["Chocolate Sauce"]'::jsonb, 3, 5, TRUE),
('Almond Croissant', 'Bakery', 195.00,
 'Flaky butter croissant filled with almond cream, toasted slices, and a dusting of powdered sugar.', 340,
 'Wheat flour, butter, almond flour, sliced almonds, yeast, sugar, eggs, powdered sugar.',
 '["Sliced Almonds"]'::jsonb, 0, 5, FALSE),
('Chia Pudding', 'Desserts', 200.00,
 'Coconut milk chia pudding topped with fresh seasonal berries.', 210,
 'Chia seeds, coconut milk, maple syrup, strawberries, blueberries.',
 '["Strawberries", "Blueberries"]'::jsonb, 9, 5, TRUE),
('Hazelnut Brownie', 'Desserts', 240.00,
 'Fudgy dark chocolate brownie studded with roasted hazelnuts.', 360,
 'Dark chocolate (cocoa mass, soy lecithin, sugar), butter, eggs, wheat flour, roasted hazelnuts.',
 '["Roasted Hazelnuts"]'::jsonb, 7, 5, TRUE),
('Cinnamon Roll', 'Bakery', 175.00,
 'Warm brioche swirl layered with brown sugar and cinnamon, finished with a smooth vanilla glaze.', 290,
 'Wheat flour, butter, milk, eggs, brown sugar, ground cinnamon, vanilla glaze.',
 '["Cinnamon"]'::jsonb, 4, 5, TRUE),
('Peanut Butter Cookie', 'Bakery', 165.00,
 'Soft-baked bakery cookie made with roasted peanut butter.', 310,
 'Wheat flour, roasted peanut butter, butter, brown sugar, eggs, baking soda.',
 '[]'::jsonb, 14, 5, TRUE),
('Peanut Butter Oat Bar', 'Desserts', 185.00,
 'No-bake rolled oat and roasted peanut butter energy bar.', 280,
 'Gluten-free rolled oats, roasted peanut butter, sea salt.',
 '[]'::jsonb, 12, 5, TRUE),

('Cheese Toastie', 'Savory & Snacks', 210.00,
 'Toasted sourdough bread melted with rich cheddar cheese.', 380,
 'Sourdough bread, cheddar cheese, butter.',
 '["Butter"]'::jsonb, 12, 5, TRUE),
('Basil Mozzarella Sandwich', 'Savory & Snacks', 250.00,
 'Artisan ciabatta with fresh mozzarella, tomatoes, and basil pesto.', 420,
 'Ciabatta bread (wheat flour, olive oil, yeast, salt), fresh mozzarella cheese, tomatoes, basil pesto (fresh basil, olive oil, pine nuts, parmesan cheese).',
 '["Tomatoes", "Pesto Sauce"]'::jsonb, 10, 5, TRUE),
('Soy Glazed Veggie Wrap', 'Savory & Snacks', 240.00,
 'Grilled seasonal vegetables, mushrooms, and crisp lettuce tossed in soy-sesame glaze in a tortilla.', 310,
 'Wheat tortilla wrap, zucchini, carrots, red bell pepper, mushrooms, lettuce, soy sauce, sesame oil.',
 '[]'::jsonb, 11, 5, TRUE);

INSERT INTO menu_item_allergen (item_id, allergen_id, contains_trace)
SELECT m.item_id, a.allergen_id, FALSE
FROM menu_item m
JOIN allergen a ON (
    (m.name IN ('Classic Latte', 'Cappuccino', 'Iced Caramel Macchiato', 'Matcha Latte', 'San Sebastian Cheesecake', 'Almond Croissant', 'Hazelnut Brownie', 'Cinnamon Roll', 'Peanut Butter Cookie', 'Cheese Toastie', 'Basil Mozzarella Sandwich') AND a.badge_code = 'DAIRY')
    OR
    (m.name IN ('San Sebastian Cheesecake', 'Almond Croissant', 'Hazelnut Brownie', 'Cinnamon Roll', 'Peanut Butter Cookie', 'Cheese Toastie', 'Basil Mozzarella Sandwich', 'Soy Glazed Veggie Wrap') AND a.badge_code = 'GLUTEN')
    OR
    (m.name IN ('San Sebastian Cheesecake', 'Almond Croissant', 'Hazelnut Brownie', 'Cinnamon Roll', 'Peanut Butter Cookie') AND a.badge_code = 'EGGS')
    OR
    (m.name IN ('Almond Croissant', 'Hazelnut Brownie', 'Basil Mozzarella Sandwich') AND a.badge_code = 'TREE_NUTS')
    OR
    (m.name IN ('Iced Soy Latte', 'San Sebastian Cheesecake', 'Hazelnut Brownie', 'Soy Glazed Veggie Wrap') AND a.badge_code = 'SOY')
    OR
    (m.name IN ('Peanut Butter Cookie', 'Peanut Butter Oat Bar') AND a.badge_code = 'PEANUTS')
);

INSERT INTO menu_item_add_on (item_id, addon_id)
SELECT m.item_id, ad.addon_id
FROM menu_item m
JOIN menu_add_on ad ON (
    (m.category IN ('Hot Coffee', 'Iced Drinks') AND m.name <> 'Lemonade & Mint' AND ad.name = 'Extra Espresso Shot')
    OR
    (m.name IN ('Classic Latte', 'Cappuccino', 'Iced Caramel Macchiato', 'Matcha Latte') AND ad.name IN ('Almond Milk', 'Oat Milk', 'Vanilla Syrup'))
    OR
    (m.name IN ('Iced Oat Latte', 'Iced Soy Latte', 'Americano', 'Espresso') AND ad.name = 'Vanilla Syrup')
);

INSERT INTO menu_item_size (item_id, size_code, size_label, price_delta, is_default)
SELECT m.item_id, v.size_code, v.size_label, v.price_delta, v.is_default
FROM menu_item m
CROSS JOIN (VALUES
    ('S', 'Small',   0.00, TRUE),
    ('M', 'Medium', 20.00, FALSE),
    ('L', 'Large',  40.00, FALSE)
) AS v(size_code, size_label, price_delta, is_default)
WHERE m.name IN (
    'Classic Latte',
    'Cappuccino',
    'Americano',
    'Iced Oat Latte',
    'Iced Caramel Macchiato',
    'Matcha Latte',
    'Iced Soy Latte'
);

INSERT INTO menu_item_size (item_id, size_code, size_label, price_delta, is_default)
SELECT m.item_id, v.size_code, v.size_label, v.price_delta, v.is_default
FROM menu_item m
CROSS JOIN (VALUES
    ('S', 'Single',  0.00, TRUE),
    ('M', 'Double', 35.00, FALSE)
) AS v(size_code, size_label, price_delta, is_default)
WHERE m.name = 'Espresso';
UPDATE menu_item SET image_url = CASE name
    WHEN 'Espresso' THEN '/images/menu/espresso.jpeg'
    WHEN 'Classic Latte' THEN '/images/menu/cafe_latte.jpeg'
    WHEN 'Cappuccino' THEN '/images/menu/cappucino.jpeg'
    WHEN 'Americano' THEN '/images/menu/americano.jpeg'
    WHEN 'Iced Oat Latte' THEN '/images/menu/iced_oat_latte.jpeg'
    WHEN 'Iced Caramel Macchiato' THEN '/images/menu/caramel_machiatto.jpeg'
    WHEN 'Matcha Latte' THEN '/images/menu/matcha_latte.jpeg'
    WHEN 'Iced Soy Latte' THEN '/images/menu/iced_soy_latte.jpeg'
    WHEN 'Lemonade & Mint' THEN '/images/menu/lemonade_mint.jpeg'
    WHEN 'San Sebastian Cheesecake' THEN '/images/menu/san_sebastian_cheesecake.jpeg'
    WHEN 'Almond Croissant' THEN '/images/menu/almond_croissant.jpeg'
    WHEN 'Chia Pudding' THEN '/images/menu/chia_pudding.jpeg'
    WHEN 'Hazelnut Brownie' THEN '/images/menu/hazelnut_brownie.jpeg'
    WHEN 'Cinnamon Roll' THEN '/images/menu/cinnamon_roll.jpeg'
    WHEN 'Peanut Butter Cookie' THEN '/images/menu/peanut_butter_cookie.jpeg'
    WHEN 'Peanut Butter Oat Bar' THEN '/images/menu/peanut_butter_oat_bar.jpeg'
    WHEN 'Cheese Toastie' THEN '/images/menu/cheese_toastie.jpeg'
    WHEN 'Basil Mozzarella Sandwich' THEN '/images/menu/fresh_basil_mozzarella_sandwich.jpeg'
    WHEN 'Soy Glazed Veggie Wrap' THEN '/images/menu/soy_glazed_veggie_wrap.jpeg'
END;
