CREATE DATABASE IF NOT EXISTS ashmoun CHARACTER SET utf8mb4;
USE ashmoun;
-- التوصيل فقط لصيدليات/مطاعم/سوبر ماركت. delivery = 0 (الافتراضي): دليل فقط
-- (تفاصيل وتقييمات ومكالمة/واتساب، بلا حجز ولا طلب ولا تتبع).
CREATE TABLE categories (id INT AUTO_INCREMENT PRIMARY KEY, name VARCHAR(100), icon VARCHAR(40), image_url TEXT, delivery TINYINT DEFAULT 0);
-- حسابات بأدوار: user عميل / owner صاحب محل (shop_id محله) / admin إدارة / delivery دليفري (is_available للاستقبال).
CREATE TABLE users (id INT AUTO_INCREMENT PRIMARY KEY, name VARCHAR(150), phone VARCHAR(30) UNIQUE, email VARCHAR(190) UNIQUE, password_hash VARCHAR(255), password_salt VARCHAR(64), role VARCHAR(20) DEFAULT 'user', shop_id INT NULL, google_id VARCHAR(80) NULL, is_active TINYINT DEFAULT 1, seed_key VARCHAR(30) NULL, is_available TINYINT DEFAULT 1, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(role), INDEX(shop_id));
CREATE TABLE shops (id INT AUTO_INCREMENT PRIMARY KEY, category_id INT, owner_id INT NULL, name VARCHAR(200), description TEXT, phone VARCHAR(30), image_url TEXT, delivery TINYINT DEFAULT 0, is_open TINYINT DEFAULT 1, opening_time VARCHAR(5) DEFAULT '09:00', closing_time VARCHAR(5) DEFAULT '23:00', area VARCHAR(150), eta_minutes INT NULL, delivery_fee DECIMAL(10,2) NULL, lat DOUBLE NULL, lng DOUBLE NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);
CREATE TABLE products (id INT AUTO_INCREMENT PRIMARY KEY, shop_id INT, name VARCHAR(200), price DECIMAL(10,2), image_url TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(shop_id));
CREATE TABLE reviews (id INT AUTO_INCREMENT PRIMARY KEY, shop_id INT, user_id INT NULL, customer_name VARCHAR(100), stars INT, comment TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(shop_id));
-- الطلبات لأقسام التوصيل الثلاثة فقط. لا توجد طلبات/حجوزات لأماكن الدليل.
CREATE TABLE orders (id INT AUTO_INCREMENT PRIMARY KEY, shop_id INT, customer_user_id INT NULL, shop_name VARCHAR(200), shop_phone VARCHAR(30), type VARCHAR(20) DEFAULT 'order', delivery TINYINT DEFAULT 1, customer_name VARCHAR(100), customer_phone VARCHAR(30), address TEXT, location_name TEXT, customer_lat DOUBLE NULL, customer_lng DOUBLE NULL, shop_lat DOUBLE NULL, shop_lng DOUBLE NULL, order_text TEXT, note TEXT, status VARCHAR(30) DEFAULT 'pending', reject_reason VARCHAR(30) NULL, total DECIMAL(10,2) NULL, commission DECIMAL(10,2) DEFAULT 0, delivery_fee DECIMAL(10,2) DEFAULT 0, delivery_user_id INT NULL, delivery_name VARCHAR(150) NULL, delivery_phone VARCHAR(30) NULL, accepted_at TIMESTAMP NULL, picked_up_at TIMESTAMP NULL, delivered_at TIMESTAMP NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(shop_id), INDEX(status), INDEX(delivery_user_id));
CREATE TABLE order_items (id INT AUTO_INCREMENT PRIMARY KEY, order_id INT, product_id INT, product_name VARCHAR(200), price DECIMAL(10,2), quantity INT, line_total DECIMAL(10,2), image_url TEXT, UNIQUE KEY uniq_order_product (order_id, product_id), INDEX(order_id));
-- إشعارات داخل التطبيق: طلب جديد لصاحب المحل وتغيّر حالة للعميل.
CREATE TABLE notifications (id INT AUTO_INCREMENT PRIMARY KEY, user_id INT NULL, phone VARCHAR(30), shop_id INT NULL, order_id INT NULL, type VARCHAR(40), title VARCHAR(200), body TEXT, status VARCHAR(30) NULL, read_at TIMESTAMP NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(user_id), INDEX(phone), INDEX(shop_id), INDEX(order_id));
-- مواقع التتبع لطلبات التوصيل فقط.
CREATE TABLE order_locations (order_id INT PRIMARY KEY, lat DOUBLE, lng DOUBLE, updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP);
INSERT INTO categories (name,icon,delivery) VALUES
 ('سوبر ماركت','cart',1),('صيدلية','pharmacy',1),('مطاعم','restaurant',1),
 ('رياضة وجيم','gym',0),('حلاقة وتجميل','barber',0),('سباكة','plumber',0),
 ('كهرباء','electrician',0),('تدريب وكورسات','training',0);
-- رقم المحل للمكالمة بييجي من shops.phone، والطلب المرفوض (reject_reason = not_available/closed/other) عمولته صفر.
-- حالات طلبات التوصيل فقط: pending/accepted/preparing/out_for_delivery/delivered/rejected
-- الدليفري يقبل الطلب أول واحد (claim ذري)، والمحل له opening_time/closing_time بتوقيت مصر.
