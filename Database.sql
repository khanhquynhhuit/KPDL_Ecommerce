create Database KPDL
go
use KPDL
go
-- 1. BẢNG KHÁCH HÀNG
CREATE TABLE Customers (
    customer_id VARCHAR(50) PRIMARY KEY,
    full_name NVARCHAR(100), 
    gender VARCHAR(10), 
    date_of_birth DATE,
    created_at DATETIME DEFAULT GETDATE(),
    username VARCHAR(50) UNIQUE,
    password VARCHAR(255)
);


-- 2. BẢNG SẢN PHẨM
CREATE TABLE Products (
    product_id VARCHAR(50) PRIMARY KEY,
    product_name NVARCHAR(100),
    category_name VARCHAR(50), 
    price DECIMAL(10, 2),
    imgPath varchar(50)
);

-- 3. BẢNG HÓA ĐƠN
CREATE TABLE Orders (
    order_id VARCHAR(50) PRIMARY KEY,
    customer_id VARCHAR(50) FOREIGN KEY REFERENCES Customers(customer_id),
    order_date DATETIME DEFAULT GETDATE()
);

-- 4. BẢNG CHI TIẾT HÓA ĐƠN
CREATE TABLE Order_Details (
    order_id VARCHAR(50) FOREIGN KEY REFERENCES Orders(order_id),
    product_id VARCHAR(50) FOREIGN KEY REFERENCES Products(product_id),
    quantity INT,
    price_at_purchase DECIMAL(10, 2),
    PRIMARY KEY (order_id, product_id)
);
go
CREATE OR ALTER FUNCTION dbo.fn_GetCustomerFeaturesById (@CustomerId VARCHAR(50))
RETURNS TABLE
AS
RETURN 
(
    WITH CustomerBase AS (
        -- Bước 1: Lấy thông tin cơ bản, ĐÃ LỌC THEO CUSTOMER_ID
        SELECT 
            c.customer_id,
            DATEDIFF(YEAR, c.date_of_birth, GETDATE()) AS age,
            CASE WHEN c.gender = 'Female' THEN 0 ELSE 1 END AS gender_encoded,
            MAX(o.order_date) AS last_date,
            COUNT(DISTINCT o.order_id) AS frequency
        FROM Customers c
        LEFT JOIN Orders o ON c.customer_id = o.customer_id
        WHERE c.customer_id = @CustomerId  -- <--- Thêm điều kiện lọc ở đây
        GROUP BY c.customer_id, c.date_of_birth, c.gender
    ),
    CategorySpending AS (
        -- Bước 2: Tính chi tiêu, ĐÃ LỌC THEO CUSTOMER_ID
        SELECT 
            o.customer_id,
            SUM(od.quantity * od.price_at_purchase) AS total_amount,
            SUM(CASE WHEN p.category_name IN ('Clothing', 'Shoes') THEN od.quantity * od.price_at_purchase ELSE 0 END) AS fashion_spend,
            SUM(CASE WHEN p.category_name IN ('Books', 'Souvenir') THEN od.quantity * od.price_at_purchase ELSE 0 END) AS lifestyle_spend,
            SUM(CASE WHEN p.category_name = 'Technology' THEN od.quantity * od.price_at_purchase ELSE 0 END) AS tech_spend,
            SUM(CASE WHEN p.category_name = 'Food & Beverage' THEN od.quantity * od.price_at_purchase ELSE 0 END) AS food_spend,
            SUM(CASE WHEN p.category_name = 'Cosmetics' THEN od.quantity * od.price_at_purchase ELSE 0 END) AS beauty_spend
        FROM Orders o
        JOIN Order_Details od ON o.order_id = od.order_id
        JOIN Products p ON od.product_id = p.product_id
        WHERE o.customer_id = @CustomerId -- <--- Thêm điều kiện lọc ở đây
        GROUP BY o.customer_id
    )

    -- Bước 3: Ghép dữ liệu và tính toán đầu ra
    SELECT 
        cb.customer_id,
        cb.age,
        cb.gender_encoded,
        cs.total_amount,
        cb.frequency,
        DATEDIFF(DAY, cb.last_date, GETDATE()) AS days_since,
        
        COALESCE(cs.fashion_spend / NULLIF(cs.total_amount, 0), 0) AS Fashion,
        COALESCE(cs.lifestyle_spend / NULLIF(cs.total_amount, 0), 0) AS Lifestyle,
        COALESCE(cs.tech_spend / NULLIF(cs.total_amount, 0), 0) AS Tech,
        COALESCE(cs.food_spend / NULLIF(cs.total_amount, 0), 0) AS Food,
        COALESCE(cs.beauty_spend / NULLIF(cs.total_amount, 0), 0) AS Beauty

    FROM CustomerBase cb
    JOIN CategorySpending cs ON cb.customer_id = cs.customer_id
);
GO

-- 1. Clothing (Quần áo)
INSERT INTO Products (product_id, product_name, category_name, price, imgPath) VALUES
('CLO-001', N'Áo thun cotton nam', 'Clothing', 15.50, 'img/CLO-001.jpg'),
('CLO-002', N'Quần jean nữ ống rộng', 'Clothing', 25.00, 'img/CLO-002.jpg'),
('CLO-003', N'Áo sơ mi lụa công sở', 'Clothing', 30.00, 'img/CLO-003.jpg'),
('CLO-004', N'Đầm dự tiệc dáng chữ A', 'Clothing', 45.00, 'img/CLO-004.jpg'),
('CLO-005', N'Áo khoác phao mùa đông', 'Clothing', 55.00, 'img/CLO-005.jpg'),
('CLO-006', N'Quần short thể thao nam', 'Clothing', 12.00, 'img/CLO-006.jpg'),
('CLO-007', N'Áo hoodie nỉ ngoại', 'Clothing', 28.00, 'img/CLO-007.jpg'),
('CLO-008', N'Đồ bơi nam', 'Clothing', 22.00, 'img/CLO-008.jpg'),
('CLO-009', N'Áo len cổ lọ', 'Clothing', 35.00, 'img/CLO-009.jpg'),
('CLO-010', N'Bộ đồ ngủ cotton', 'Clothing', 18.00, 'img/CLO-010.jpg');

-- 2. Shoes (Giày dép)
INSERT INTO Products (product_id, product_name, category_name, price, imgPath) VALUES
('SHO-001', N'Giày thể thao chạy bộ', 'Shoes', 60.00, 'img/SHO-001.jpg'),
('SHO-002', N'Giày cao gót mũi nhọn', 'Shoes', 40.00, 'img/SHO-002.jpg'),
('SHO-003', N'Giày lười da bò', 'Shoes', 50.00, 'img/SHO-003.jpg'),
('SHO-004', N'Dép sandal quai chéo', 'Shoes', 25.00, 'img/SHO-004.jpg'),
('SHO-005', N'Giày bốt da cổ thấp', 'Shoes', 65.00, 'img/SHO-005.jpg'),
('SHO-006', N'Giày tây công sở nam', 'Shoes', 75.00, 'img/SHO-006.jpg'),
('SHO-007', N'Dép lê đi trong nhà', 'Shoes', 8.00, 'img/SHO-007.jpg'),
('SHO-008', N'Giày đá bóng sân cỏ nhân tạo', 'Shoes', 55.00, 'img/SHO-008.jpg'),
('SHO-009', N'Giày leo núi chống nước', 'Shoes', 85.00, 'img/SHO-009.jpg'),
('SHO-010', N'Dép sục siêu nhẹ', 'Shoes', 30.00, 'img/SHO-010.jpg');

-- 3. Books (Sách)
INSERT INTO Products (product_id, product_name, category_name, price, imgPath) VALUES
('BOK-001', N'Đắc Nhân Tâm', 'Books', 12.00, 'img/BOK-001.jpg'),
('BOK-002', N'Nhà giả kim', 'Books', 10.00, 'img/BOK-002.jpg'),
('BOK-003', N'Lập trình Python cơ bản', 'Books', 25.00, 'img/BOK-003.jpg'),
('BOK-004', N'Conan tập 1', 'Books', 5.00, 'img/BOK-004.jpg'),
('BOK-005', N'Toán lớp 12', 'Books', 4.50, 'img/BOK-005.jpg'),
('BOK-006', N'Món ngon mỗi ngày', 'Books', 15.00, 'img/BOK-006.jpg'),
('BOK-007', N'IELTS 18', 'Books', 30.00, 'img/BOK-007.jpg'),
('BOK-008', N'Việt Nam sử lược', 'Books', 18.00, 'img/BOK-008.jpg'),
('BOK-009', N'Dế mèn phiêu lưu ký', 'Books', 8.00, 'img/BOK-009.jpg'),
('BOK-010', N'Tạp chí thời trang', 'Books', 6.00, 'img/BOK-010.jpg');
SELECT TOP 12 product_name, price, imgPath
                FROM Products where category_name = 'Books'
-- 4. Souvenir
INSERT INTO Products (product_id, product_name, category_name, price, imgPath) VALUES
('SOU-001', N'Móc khóa danh lam', 'Souvenir', 3.00, 'img/SOU-001.jpg'),
('SOU-002', N'Quả cầu tuyết', 'Souvenir', 15.00, 'img/SOU-002.jpg'),
('SOU-003', N'Tượng gỗ mini', 'Souvenir', 20.00, 'img/SOU-003.jpg'),
('SOU-004', N'Nón lá mini', 'Souvenir', 5.00, 'img/SOU-004.jpg'),
('SOU-005', N'Nam châm tủ lạnh', 'Souvenir', 4.00, 'img/SOU-005.jpg'),
('SOU-006', N'Cốc sứ', 'Souvenir', 10.00, 'img/SOU-006.jpg'),
('SOU-007', N'Quạt giấy', 'Souvenir', 8.00, 'img/SOU-007.jpg'),
('SOU-008', N'Postcard', 'Souvenir', 2.00, 'img/SOU-008.jpg'),
('SOU-009', N'Tranh cát', 'Souvenir', 12.00, 'img/SOU-009.jpg'),
('SOU-010', N'Mô hình xích lô', 'Souvenir', 18.00, 'img/SOU-010.jpg');

-- 5. Technology
INSERT INTO Products (product_id, product_name, category_name, price, imgPath) VALUES
('TEC-001', N'Smartphone 256GB', 'Technology', 850.00, 'img/TEC-001.jpg'),
('TEC-002', N'Laptop 15.6 inch', 'Technology', 1200.00, 'img/TEC-002.jpg'),
('TEC-003', N'Tai nghe Bluetooth', 'Technology', 150.00, 'img/TEC-003.jpg'),
('TEC-004', N'Smartwatch', 'Technology', 200.00, 'img/TEC-004.jpg'),
('TEC-005', N'Bàn phím cơ', 'Technology', 80.00, 'img/TEC-005.jpg'),
('TEC-006', N'Chuột Bluetooth', 'Technology', 45.00, 'img/TEC-006.jpg'),
('TEC-007', N'Sạc dự phòng', 'Technology', 30.00, 'img/TEC-007.jpg'),
('TEC-008', N'Màn hình 24 inch', 'Technology', 180.00, 'img/TEC-008.jpg'),
('TEC-009', N'Loa Bluetooth', 'Technology', 95.00, 'img/TEC-009.jpg'),
('TEC-010', N'Cáp sạc nhanh', 'Technology', 15.00, 'img/TEC-010.jpg');

-- 6. Food & Beverage
INSERT INTO Products (product_id, product_name, category_name, price, imgPath) VALUES
('FNB-001', N'Cà phê lon', 'Food & Beverage', 2.50, 'img/FNB-001.jpg'),
('FNB-002', N'Nước ngọt chanh', 'Food & Beverage', 1.50, 'img/FNB-002.jpg'),
('FNB-003', N'Bánh quy bơ', 'Food & Beverage', 12.00, 'img/FNB-003.jpg'),
('FNB-004', N'Mì ăn liền', 'Food & Beverage', 20.00, 'img/FNB-004.jpg'),
('FNB-005', N'Sữa tươi', 'Food & Beverage', 4.00, 'img/FNB-005.jpg'),
('FNB-006', N'Trà sữa', 'Food & Beverage', 3.00, 'img/FNB-006.jpg'),
('FNB-007', N'Bánh mì', 'Food & Beverage', 2.00, 'img/FNB-007.jpg'),
('FNB-008', N'Mít sấy', 'Food & Beverage', 5.00, 'img/FNB-008.jpg'),
('FNB-009', N'Xúc xích', 'Food & Beverage', 4.50, 'img/FNB-009.jpg'),
('FNB-010', N'Nước ép táo', 'Food & Beverage', 3.50, 'img/FNB-010.jpg');

-- 7. Cosmetics
INSERT INTO Products (product_id, product_name, category_name, price, imgPath) VALUES
('COS-001', N'Son lì', 'Cosmetics', 25.00, 'img/COS-001.jpg'),
('COS-002', N'Kem chống nắng', 'Cosmetics', 35.00, 'img/COS-002.jpg'),
('COS-003', N'Tẩy trang', 'Cosmetics', 18.00, 'img/COS-003.jpg'),
('COS-004', N'Sữa rửa mặt', 'Cosmetics', 15.00, 'img/COS-004.jpg'),
('COS-005', N'Toner', 'Cosmetics', 22.00, 'img/COS-005.jpg'),
('COS-006', N'Serum Vitamin C', 'Cosmetics', 45.00, 'img/COS-006.jpg'),
('COS-007', N'Kem dưỡng', 'Cosmetics', 40.00, 'img/COS-007.jpg'),
('COS-008', N'Mặt nạ giấy', 'Cosmetics', 10.00, 'img/COS-008.jpg'),
('COS-009', N'Phấn phủ', 'Cosmetics', 28.00, 'img/COS-009.jpg'),
('COS-010', N'Chì kẻ mày', 'Cosmetics', 12.00, 'img/COS-010.jpg');

-- =================================================================
-- 1. THÊM 5 KHÁCH HÀNG (CUSTOMERS) ĐẠI DIỆN CHO 5 CLUSTER
-- =================================================================
INSERT INTO Customers (customer_id, full_name, gender, date_of_birth, created_at, username, password) VALUES

-- Cluster 0: Khách mua thời trang, đã lâu không quay lại (Nữ, 28 tuổi)
('CUST-C0', N'Nguyễn Thị A', 'Female', '1996-05-15', DATEADD(DAY, -200, GETDATE()), 'nguyenthia', '123'),

-- Cluster 1: Khách hàng Nữ chuyên mua Mỹ phẩm (Nữ, 24 tuổi)
('CUST-C1', N'Trần B', 'Female', '2000-08-20', DATEADD(DAY, -30, GETDATE()), 'tranb', '123'),

-- Cluster 2: Khách VIP Công nghệ, mua nhiều, chi đậm (Nam, 32 tuổi)
('CUST-C2', N'Lê C', 'Male', '1992-12-01', DATEADD(DAY, -100, GETDATE()), 'lec', '123'),

-- Cluster 3: Khách hàng mua Đồ ăn và Đời sống (Nữ, 22 tuổi)
('CUST-C3', N'Phạm D', 'Female', '2002-03-10', DATEADD(DAY, -50, GETDATE()), 'phamd', '123'),

-- Cluster 4: Khách hàng Nam lớn tuổi, mua Tech/Lifestyle (Nam, 55 tuổi)
('CUST-C4', N'Hoàng F', 'Male', '1969-07-25', DATEADD(DAY, -40, GETDATE()), 'hoangf', '123');

-- =================================================================
-- 2. THÊM HÓA ĐƠN (ORDERS)
-- Dùng DATEADD để lùi ngày mua về quá khứ sao cho khớp với biến days_since
-- =================================================================
INSERT INTO Orders (order_id, customer_id, order_date) VALUES
-- Cluster 0 (Mua 1 lần từ rất lâu - 180 ngày trước)
('ORD-C0-1', 'CUST-C0', DATEADD(DAY, -180, GETDATE())),

-- Cluster 1 (Mua gần đây - 5 ngày trước)
('ORD-C1-1', 'CUST-C1', DATEADD(DAY, -5, GETDATE())),

-- Cluster 2 (VIP: Mua liên tục 3 đơn, đơn cuối cùng mới hôm qua)
('ORD-C2-1', 'CUST-C2', DATEADD(DAY, -30, GETDATE())),
('ORD-C2-2', 'CUST-C2', DATEADD(DAY, -15, GETDATE())),
('ORD-C2-3', 'CUST-C2', DATEADD(DAY, -1, GETDATE())),

-- Cluster 3 (Mua cách đây 30 ngày)
('ORD-C3-1', 'CUST-C3', DATEADD(DAY, -30, GETDATE())),

-- Cluster 4 (Mua cách đây 12 ngày)
('ORD-C4-1', 'CUST-C4', DATEADD(DAY, -12, GETDATE()));


-- =================================================================
-- 3. THÊM CHI TIẾT HÓA ĐƠN (ORDER_DETAILS) 
-- Gắn đúng sản phẩm để định hình Category Spending
-- =================================================================
INSERT INTO Order_Details (order_id, product_id, quantity, price_at_purchase) VALUES
-- Cluster 0: Mua Fashion (Áo sơ mi, đầm dự tiệc)
('ORD-C0-1', 'CLO-003', 2, 30.00),
('ORD-C0-1', 'CLO-004', 1, 45.00),

-- Cluster 1: Mua Beauty (Son, serum, kem chống nắng)
('ORD-C1-1', 'COS-001', 1, 25.00),
('ORD-C1-1', 'COS-002', 2, 35.00),
('ORD-C1-1', 'COS-006', 1, 45.00),

-- Cluster 2: Mua Tech đậm (Điện thoại, Laptop, Đồng hồ thông minh)
('ORD-C2-1', 'TEC-001', 1, 850.00), -- Điện thoại
('ORD-C2-2', 'TEC-002', 1, 1200.00), -- Laptop
('ORD-C2-3', 'TEC-004', 2, 200.00), -- 2 Đồng hồ

-- Cluster 3: Mua Food & Lifestyle (Mì, sữa, sách)
('ORD-C3-1', 'FNB-004', 2, 20.00),
('ORD-C3-1', 'FNB-005', 5, 4.00),
('ORD-C3-1', 'BOK-006', 1, 15.00),

-- Cluster 4: Mua Tech & Lifestyle (Nam lớn tuổi: Sách, mô hình, sạc dự phòng)
('ORD-C4-1', 'BOK-008', 2, 18.00), -- Sách lịch sử
('ORD-C4-1', 'SOU-010', 1, 18.00), -- Mô hình sắt
('ORD-C4-1', 'TEC-007', 1, 30.00); -- Sạc dự phòng

select * from dbo.fn_GetCustomerFeaturesById('CUST-C0')