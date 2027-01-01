CREATE DATABASE IF NOT EXISTS ashmoun CHARACTER SET utf8mb4;
USE ashmoun;
CREATE TABLE categories (id INT AUTO_INCREMENT PRIMARY KEY, name VARCHAR(100), icon VARCHAR(20), delivery TINYINT DEFAULT 1);
CREATE TABLE shops (id INT AUTO_INCREMENT PRIMARY KEY, category_id INT, owner_uid VARCHAR(128), name VARCHAR(200), description TEXT, phone VARCHAR(30), image_url TEXT, delivery TINYINT DEFAULT 1, is_open TINYINT DEFAULT 1, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);
CREATE TABLE products (id INT AUTO_INCREMENT PRIMARY KEY, shop_id INT, name VARCHAR(200), price DECIMAL(10,2), image_url TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(shop_id));
CREATE TABLE reviews (id INT AUTO_INCREMENT PRIMARY KEY, shop_id INT, customer_name VARCHAR(100), stars INT, comment TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(shop_id));
CREATE TABLE orders (id INT AUTO_INCREMENT PRIMARY KEY, shop_id INT, customer_name VARCHAR(100), customer_phone VARCHAR(30), address TEXT, order_text TEXT, status VARCHAR(30) DEFAULT 'pending', total DECIMAL(10,2) NULL, commission DECIMAL(10,2) DEFAULT 0, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(shop_id), INDEX(status));
CREATE TABLE order_locations (order_id INT PRIMARY KEY, lat DOUBLE, lng DOUBLE, updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP);
INSERT INTO categories (name,icon,delivery) VALUES ('سوبر ماركت','🛒',1),('صيدلية','💊',1),('مطاعم','🍔',1),('تدريب','🎓',0),('رياضة','🏋️',0),('خدمات','🔧',0);
