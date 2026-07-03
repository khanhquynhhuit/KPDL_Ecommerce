import pandas as pd
import joblib
import urllib
from sqlalchemy import create_engine, text
import uuid
from dotenv import load_dotenv
import os
# ==========================================
# 1. CẤU HÌNH KẾT NỐI DATABASE (WINDOWS AUTHENTICATION)
# ==========================================

load_dotenv()
DB_SERVER = os.getenv('DB_SERVER')
DB_NAME = os.getenv('DB_NAME')

DB_driver = os.getenv('Driver')

params = urllib.parse.quote_plus(
    f'DRIVER={{ODBC Driver {DB_driver} for SQL Server}};'
    f'SERVER={DB_SERVER};'
    f'DATABASE={DB_NAME};'
    f'Trusted_Connection=yes;'
    f'TrustServerCertificate=yes;'
)
engine = create_engine(f'mssql+pyodbc:///?odbc_connect={params}')

# ==========================================
# 2. LOAD MODEL & SCALER
# ==========================================
print("Đang tải hệ thống AI...")
try:
    scaler = joblib.load('saved_models/mall_scaler.pkl')
    kmeans = joblib.load('saved_models/kmeans_mall_model.pkl')
    print("Tải mô hình thành công!\n")
except FileNotFoundError:
    print("Lỗi: Không tìm thấy file model. Vui lòng kiểm tra lại đường dẫn 'saved_models/'")
    exit()

# ==========================================
# 3. HÀM XÁC THỰC NGƯỜI DÙNG (LOGIN)
# ==========================================
def authenticate_user(username, password):
    """
    Kiểm tra tài khoản/mật khẩu. Trả về customer_id nếu đúng, ngược lại trả về None.
    """
    query = text("""
        SELECT customer_id, full_name
        FROM Customers 
        WHERE username = :user AND password = :pass
    """)
    
    try:
        with engine.connect() as conn:
            # fetchone() sẽ lấy dòng đầu tiên tìm thấy
            result = conn.execute(query, {"user": username, "pass": password}).fetchone()
            
            if result:
                return result  # result[0] chính là customer_id
            else:
                return None
    except Exception as e:
        print(f"-> Lỗi kết nối Database khi đăng nhập: {e}")
        return None

# ==========================================
# 4. HÀM DỰ ĐOÁN CLUSTER
# ==========================================
def predict_customer_cluster(customer_id):
    print(f"\n[{customer_id}] Đang trích xuất dữ liệu từ Database...")
    query = text("SELECT * FROM dbo.fn_GetCustomerFeaturesById(:cust_id)")
    
    try:
        with engine.connect() as conn:
            df_customer = pd.read_sql(query, conn, params={"cust_id": customer_id})
            
        if df_customer.empty:
            print(f"-> Cảnh báo: Khách hàng '{customer_id}' chưa có lịch sử mua hàng.")
            return -1 
            
        df_features = df_customer.drop(columns=['customer_id'])
        X_scaled = scaler.transform(df_features)
        
        predicted_cluster = int(kmeans.predict(X_scaled)[0])
        print(f"-> THÀNH CÔNG: Khách hàng {customer_id} được xếp vào Cụm số {predicted_cluster}")
        
        return predicted_cluster

    except Exception as e:
        print(f"-> Lỗi SQL hoặc Model: {e}")
        return None
    
    # ==========================================
# 8. ĐĂNG KÝ USER
# ==========================================
def register_user(customer_id, full_name, gender, dob, username, password):
    try:
        query = text("""
            INSERT INTO Customers (customer_id, full_name, gender, date_of_birth, username, password)
            VALUES (:cid, :name, :gender, :dob, :user, :pass)
        """)

        with engine.connect() as conn:
            conn.execute(query, {
                "cid": customer_id,
                "name": full_name,
                "gender": gender,
                "dob": dob,
                "user": username,
                "pass": password
            })
            conn.commit()

        return True

    except Exception as e:
        print("Lỗi đăng ký:", e)
        return False
# ==========================================
# 7. LẤY SẢN PHẨM THEO CATEGORY
# ==========================================
def get_products_by_category(category_name):
    try:
        if category_name == "All":
            query = text("""
                SELECT product_id, product_name, price, imgPath, category_name
                FROM Products
                ORDER BY NEWID()
            """)
            params = {}
        else:
            query = text("""
                SELECT product_id, product_name, price, imgPath, category_name
                FROM Products
                WHERE category_name = :category
                ORDER BY NEWID()
            """)
            params = {"category": category_name}

        with engine.connect() as conn:
            result = conn.execute(query, params).fetchall()

        return result

    except Exception as e:
        print(f"Lỗi lấy sản phẩm: {e}")
        return []
    
    
# ==========================================
# 5. TẬP LUẬT KHUYẾN MÃI (RULE ENGINE)
# ==========================================
def get_promotions_by_cluster(cluster_id):
    rules = {
        0: {
            "target": "Inactive Fashion",
            "banner_title": "Nhớ bạn quá! Tặng Deal Thời Trang Đỉnh Cao 👗",
            "message": "Đã lâu không gặp! Tặng bạn mã giảm 40% cho toàn bộ sưu tập Thời trang mới nhất kèm Freeship.",
            "voucher_code": "COMEBACK40",
            "discount_percent": 40,
            "suggested_category": "Clothing"
        },
        1: {
            "target": "Beauty Shoppers",
            "banner_title": "Rạng rỡ mỗi ngày cùng Deal Mỹ Phẩm 💄",
            "message": "Tặng ngay Set Sample dùng thử cao cấp khi mua đơn hàng Mỹ phẩm từ 50$. Mua 2 son tặng 1!",
            "voucher_code": "BEAUTYQUEEN",
            "discount_percent": 15,
            "suggested_category": "Cosmetics"
        },
        2: {
            "target": "Tech VIPs",
            "banner_title": "Đặc quyền VIP Công Nghệ 👑",
            "message": "Cảm ơn bạn đã luôn đồng hành! Tặng bạn gói Bảo hành mở rộng 1 năm và Hoàn tiền 5% cho đồ Tech.",
            "voucher_code": "VIPTECH5",
            "discount_percent": 5,
            "suggested_category": "Technology"
        },
        3: {
            "target": "Food & Lifestyle",
            "banner_title": "Deal Ngon Bổ Rẻ - Mua Nhiều Giảm Nhiều 🍔",
            "message": "Tiết kiệm hơn khi mua sắm gia đình. Giảm 20% khi mua combo Thực phẩm & Đồ dùng đời sống từ 3 món.",
            "voucher_code": "FAMILY20",
            "discount_percent": 20,
            "suggested_category": "Food & Beverage"
        },
        4: {
            "target": "Older Male Tech/Lifestyle",
            "banner_title": "Tiện Ích Thông Minh Cho Cuộc Sống 📚💻",
            "message": "Nâng cấp không gian sống! Giảm 15% cho các thiết bị Smart Home và tặng Voucher Sách cực chất.",
            "voucher_code": "SMARTLIFE15",
            "discount_percent": 15,
            "suggested_category": "Books"
        },
        -1: {
            "target": "New User / No Data",
            "banner_title": "Chào Bạn Mới! Quà Tặng Làm Quen 🎁",
            "message": "Chào mừng bạn đến với hệ thống! Nhập mã để được giảm thẳng 10$ cho đơn hàng đầu tiên.",
            "voucher_code": "NEWBIE10",
            "discount_percent": 0,
            "suggested_category": "All"
        }
    }
    return rules.get(cluster_id, rules[-1])

# ==========================================
# 6. CHẠY THỬ NGHIỆM TỔNG THỂ (MAIN)
# ==========================================
if __name__ == "__main__":
    print("="*40)
    print(" GIAO DIỆN ĐĂNG NHẬP (MÔ PHỎNG)")
    print("="*40)
    
    # Bước 1: Yêu cầu người dùng nhập tài khoản & mật khẩu
    input_user = input("Nhập tài khoản (username): ")
    input_pass = input("Nhập mật khẩu (password): ")
    
    # Bước 2: Kiểm tra database
    logged_in_customer_id = authenticate_user(input_user, input_pass)
    
    if logged_in_customer_id:
        print(f"\n✅ Đăng nhập thành công! Hệ thống nhận diện bạn là: {logged_in_customer_id}")
        
        # Bước 3: Cho AI đoán Cụm từ customer_id vừa lấy được
        cluster = predict_customer_cluster(logged_in_customer_id)
        
        # Bước 4: Nạp Cụm vào Rule Engine để lấy khuyến mãi
        if cluster is not None:
            promo_data = get_promotions_by_cluster(cluster)
            
            # Bước 5: Đóng gói và xuất ra giao diện
            print("\n" + "="*55)
            print("JSON TRẢ VỀ FRONTEND (APP/WEB DISPLAY)")
            print("="*55)
            print(f"Nhóm Khách:  {promo_data['target']}")
            print("-" * 55)
            print(f"Banner UI:   {promo_data['banner_title']}")
            print(f"Thông báo:   {promo_data['message']}")
            print(f"Mã Voucher:  [{promo_data['voucher_code']}]")
            print(f"Gợi ý mua:   Mở trang danh mục '{promo_data['suggested_category']}'")
            print("="*55)
    else:
        print("\n❌ Đăng nhập thất bại: Sai tài khoản hoặc mật khẩu. Vui lòng thử lại!")


def save_order(customer_id, cart):
    try:
        order_id = "ORD-" + str(uuid.uuid4())[:8]

        with engine.connect() as conn:

            # Orders
            conn.execute(text("""
                INSERT INTO Orders (order_id, customer_id)
                VALUES (:oid, :cid)
            """), {
                "oid": order_id,
                "cid": customer_id
            })

            # Order_Details
            for item in cart:
                conn.execute(text("""
                    INSERT INTO Order_Details (order_id, product_id, quantity, price_at_purchase)
                    VALUES (:oid, :pid, :qty, :price)
                """), {
                    "oid": order_id,
                    "pid": item['id'],
                    "qty": item['quantity'],   # 🔥 FIX Ở ĐÂY
                    "price": item['price']
                })

            conn.commit()

        return True
    except Exception as e:
        print("Lỗi save_order:", e)
        return False


def get_order_history(customer_id):
    query = text("""
    SELECT 
        o.order_id,
        o.order_date,
        p.product_name,
        od.quantity,
        od.price_at_purchase
    FROM Orders o
    JOIN Order_Details od ON o.order_id = od.order_id
    JOIN Products p ON od.product_id = p.product_id
    WHERE o.customer_id = :cid
    ORDER BY o.order_date DESC
    """)

    with engine.connect() as conn:
        rows = conn.execute(query, {"cid": customer_id}).fetchall()

    orders = {}

    for row in rows:
        order_id = row[0]

        if order_id not in orders:
            orders[order_id] = {
                "order_date": row[1],
                "items": [],
                "total": 0
            }

        item_total = row[3] * row[4]

        orders[order_id]["items"].append({
            "name": row[2],
            "quantity": row[3],
            "price": row[4],
            "total": item_total
        })

        orders[order_id]["total"] += item_total

    return orders