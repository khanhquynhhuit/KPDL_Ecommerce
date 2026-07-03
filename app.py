from flask import Flask, render_template, request, session, redirect, url_for, jsonify
from predict import authenticate_user, predict_customer_cluster, get_promotions_by_cluster, get_products_by_category
from predict import register_user, save_order, get_order_history
import uuid

app = Flask(__name__)
app.secret_key = "secret123"


# ================== DASHBOARD ==================
@app.route('/dashboard')
def dashboard():
    customer_id = session.get('customer_id')
    username = session.get('username')
    full_name = session.get('fullname')

    if not customer_id:
        return redirect('/')

    cluster = predict_customer_cluster(customer_id)
    promo = get_promotions_by_cluster(cluster)

    products = get_products_by_category(promo['suggested_category'])
    all_products = get_products_by_category("All")

    cart = session.get('cart', [])
    cart_count = sum(i['quantity'] for i in cart)
    session['voucher_code'] = promo['voucher_code']
    return render_template(
        "dashboard.html",
        customer_id=customer_id,
        full_name=full_name,
        username=username,
        promo=promo,
        products=products,
        all_products=all_products,
        cart_count=cart_count
    )


# ================== CART ==================
@app.route('/cart')
def view_cart():
    cart = session.get('cart', [])

    total = 0
    for item in cart:
        price = item.get('discounted_price', item['price'])
        total += price * item['quantity']

    return render_template(
        "cart.html",
        cart=cart,
        total=round(total, 2)
    )


@app.route('/add_to_cart', methods=['POST'])
def add_to_cart():
    product_id = request.form['id']
    product_name = request.form['name']
    price = float(request.form['price'])
    imgPath = request.form['imgPath']
    category = request.form['category']

    cart = session.get('cart', [])

    for item in cart:
        if item['id'] == product_id:
            item['quantity'] += 1
            session['cart'] = cart
            return jsonify({"status": "success", "cart_count": sum(i['quantity'] for i in cart)})

    cart.append({
        "id": product_id,
        "name": product_name,
        "price": price,
        "imgPath": imgPath,
        "category": category,
        "quantity": 1
    })

    session['cart'] = cart

    return jsonify({
        "status": "success",
        "cart_count": sum(i['quantity'] for i in cart)
    })


@app.route('/remove_from_cart/<int:index>')
def remove_from_cart(index):
    cart = session.get('cart', [])

    if 0 <= index < len(cart):
        cart.pop(index)

    session['cart'] = cart
    return redirect(url_for('view_cart'))


# ================== INCREASE / DECREASE ==================
@app.route('/increase/<int:index>', methods=['POST'])
def increase(index):
    cart = session.get('cart', [])

    if 0 <= index < len(cart):
        cart[index]['quantity'] += 1

    session['cart'] = cart

    total = sum(item.get('discounted_price', item['price']) * item['quantity'] for item in cart)

    return jsonify({
        "quantity": cart[index]['quantity'],
        "item_total": cart[index].get('discounted_price', cart[index]['price']) * cart[index]['quantity'],
        "cart_total": round(total, 2)
    })


@app.route('/decrease/<int:index>', methods=['POST'])
def decrease(index):
    cart = session.get('cart', [])

    if 0 <= index < len(cart):
        cart[index]['quantity'] -= 1

        if cart[index]['quantity'] <= 0:
            cart.pop(index)
            session['cart'] = cart

            total = sum(item.get('discounted_price', item['price']) * item['quantity'] for item in cart)

            return jsonify({
                "removed": True,
                "cart_total": round(total, 2)
            })

    session['cart'] = cart

    total = sum(item.get('discounted_price', item['price']) * item['quantity'] for item in cart)

    return jsonify({
        "quantity": cart[index]['quantity'],
        "item_total": cart[index].get('discounted_price', cart[index]['price']) * cart[index]['quantity'],
        "cart_total": round(total, 2)
    })


# ================== APPLY VOUCHER ==================
@app.route('/apply_voucher', methods=['POST'])
def apply_voucher():
    data = request.get_json()
    code = data.get("code")

    customer_id = session.get("customer_id")
    cart = session.get("cart", [])

    cluster = predict_customer_cluster(customer_id)
    promo = get_promotions_by_cluster(cluster)

    if code != promo["voucher_code"]:
        return {"valid": False, "message": "Sai mã"}

    discount = promo["discount_percent"]
    category = promo["suggested_category"]

    updated_items = []
    total = 0

    for i, item in enumerate(cart):
        item_total = item['price'] * item['quantity']

        if item['category'] == category:
            discount_amount = item_total * (discount / 100)
            new_total = item_total - discount_amount

            cart[i]['discounted_price'] = new_total / item['quantity']
            cart[i]['discount_applied'] = True
        else:
            discount_amount = 0
            new_total = item_total

            cart[i]['discounted_price'] = item['price']
            cart[i]['discount_applied'] = False

        total += new_total

        updated_items.append({
            "new_total": round(new_total, 2),
            "discount": round(discount_amount, 2),
            "applied": item['category'] == category
        })

    session['cart'] = cart
    session['voucher_applied'] = True
    session['discount'] = discount

    return {
        "valid": True,
        "new_total": round(total, 2),
        "discount": discount,
        "items": updated_items
    }


# ================== CHECKOUT ==================
@app.route('/checkout')
def checkout():
    customer_id = session.get('customer_id')
    cart = session.get('cart', [])

    if not cart:
        return redirect('/cart')

    # 👉 đảm bảo lưu giá đã giảm
    for item in cart:
        if 'discounted_price' in item:
            item['price'] = item['discounted_price']

    save_order(customer_id, cart)

    session['cart'] = []
    session.pop('discount', None)
    session.pop('voucher_applied', None)

    return redirect('/history')


# ================== HISTORY ==================
@app.route('/history')
def history():
    customer_id = session.get('customer_id')
    orders = get_order_history(customer_id)

    return render_template("history.html", orders=orders)


# ================== AUTH ==================
@app.route('/')
def home():
    return render_template("login.html")


@app.route('/signup')
def signup():
    return render_template("signup.html")


@app.route('/do_register', methods=['POST'])
def do_register():
    customer_id = "CUST-" + str(uuid.uuid4())[:8]

    full_name = request.form['full_name']
    gender = request.form['gender']
    dob = request.form['dob']
    username = request.form['username']
    password = request.form['password']

    success = register_user(customer_id, full_name, gender, dob, username, password)

    if success:
        return "Đăng ký thành công! <a href='/'>Đăng nhập</a>"
    else:
        return "Đăng ký thất bại!"


@app.route('/login', methods=['POST'])
def login():
    username = request.form['username']
    password = request.form['password']

    customer = authenticate_user(username, password)

    if not customer:
        return "Sai tài khoản!"

    session['customer_id'] = customer[0]
    session['username'] = username
    session['fullname'] = customer[1]

    return redirect('/dashboard')


@app.route('/logout', methods=['POST'])
def logout():
    session.clear()
    return redirect('/')


# ================== RUN ==================
if __name__ == "__main__":
    app.run(debug=True)