CREATE DATABASE IF NOT EXISTS ashmoun CHARACTER SET utf8mb4;
USE ashmoun;
-- delivery = 1: قسم توصيل (طلب + تتبع). delivery = 0: حجز/استفسار ومكالمة فقط.
CREATE TABLE categories (id INT AUTO_INCREMENT PRIMARY KEY, name VARCHAR(100), icon VARCHAR(40), delivery TINYINT DEFAULT 1);
CREATE TABLE shops (id INT AUTO_INCREMENT PRIMARY KEY, category_id INT, owner_uid VARCHAR(128), name VARCHAR(200), description TEXT, phone VARCHAR(30), image_url TEXT, delivery TINYINT DEFAULT 1, is_open TINYINT DEFAULT 1, area VARCHAR(150), eta_minutes INT NULL, delivery_fee DECIMAL(10,2) NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);
CREATE TABLE products (id INT AUTO_INCREMENT PRIMARY KEY, shop_id INT, name VARCHAR(200), price DECIMAL(10,2), image_url TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(shop_id));
CREATE TABLE reviews (id INT AUTO_INCREMENT PRIMARY KEY, shop_id INT, customer_name VARCHAR(100), stars INT, comment TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(shop_id));
-- type: order (توصيل) / booking (حجز). العنوان للتوصيل، والميعاد المفضل للحجز.
CREATE TABLE orders (id INT AUTO_INCREMENT PRIMARY KEY, shop_id INT, type VARCHAR(20) DEFAULT 'order', delivery TINYINT DEFAULT 1, customer_name VARCHAR(100), customer_phone VARCHAR(30), address TEXT, preferred_time VARCHAR(150), order_text TEXT, note TEXT, status VARCHAR(30) DEFAULT 'pending', reject_reason VARCHAR(30) NULL, total DECIMAL(10,2) NULL, commission DECIMAL(10,2) DEFAULT 0, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(shop_id), INDEX(status));
CREATE TABLE order_items (id INT AUTO_INCREMENT PRIMARY KEY, order_id INT, product_id INT, product_name VARCHAR(200), price DECIMAL(10,2), quantity INT, line_total DECIMAL(10,2), INDEX(order_id));
-- مواقع التتبع لطلبات التوصيل فقط.
CREATE TABLE order_locations (order_id INT PRIMARY KEY, lat DOUBLE, lng DOUBLE, updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP);
INSERT INTO categories (name,icon,delivery) VALUES
 ('سوبر ماركت','cart',1),('صيدلية','pharmacy',1),('مطاعم','restaurant',1),
 ('رياضة وجيم','gym',0),('حلاقة وتجميل','barber',0),('سباكة','plumber',0),
 ('كهرباء','electrician',0),('تدريب وكورسات','training',0);
-- رقم المحل للمكالمة بييجي من shops.phone، والطلب المرفوض (reject_reason = not_available/closed/other) عمولته صفر.
-- حالات التوصيل: pending/accepted/preparing/out_for_delivery/delivered/rejected
-- حالات الحجز:   pending/accepted/completed/rejected
