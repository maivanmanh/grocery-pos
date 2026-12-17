import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'products.dart';
import 'sales_seed.dart';

const green = Color(0xff176b52);
const bg = Color(0xfff4f6f3);
String money(int amount) =>
    '${amount.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')} đ';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  if (!prefs.containsKey('pos.v1')) {
    final products = seedProducts();
    await prefs.setString(
      'pos.v1',
      jsonEncode({
        'products': products.map((p) => p.toJson()).toList(),
        'orders': seedSales(products, DateTime.now()),
      }),
    );
  }
  runApp(PosApp(prefs: prefs));
}

class PosApp extends StatelessWidget {
  const PosApp({super.key, required this.prefs});
  final SharedPreferences prefs;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Tạp hóa POS',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: bg,
      useMaterial3: true,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
      ),
    ),
    home: PosScreen(prefs: prefs),
  );
}

class PosScreen extends StatefulWidget {
  const PosScreen({super.key, required this.prefs});
  final SharedPreferences prefs;
  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  late List<Product> products;
  List<Map<String, dynamic>> orders = [];
  final cart = <int, int>{};
  final search = TextEditingController();
  final searchFocus = FocusNode();
  String category = 'Tất cả';
  int page = 0;
  bool saving = false;
  bool compactCart = false;
  int get total => cart.entries.fold(
    0,
    (sum, item) => sum + product(item.key).price * item.value,
  );
  int get count => cart.values.fold(0, (a, b) => a + b);
  Product product(int id) => products.firstWhere((p) => p.id == id);
  @override
  void initState() {
    super.initState();
    final saved = widget.prefs.getString('pos.v1');
    if (saved == null) {
      products = seedProducts();
      orders = seedSales(products, DateTime.now());
    } else {
      final data = jsonDecode(saved);
      products = (data['products'] as List)
          .map((p) => Product.fromJson(Map<String, dynamic>.from(p)))
          .toList();
      orders = (data['orders'] as List)
          .map((o) => Map<String, dynamic>.from(o))
          .toList();
    }
  }

  @override
  void dispose() {
    search.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  Future<bool> persist(
    List<Product> next,
    List<Map<String, dynamic>> nextOrders,
  ) async {
    try {
      return await widget.prefs.setString(
        'pos.v1',
        jsonEncode({
          'products': next.map((p) => p.toJson()).toList(),
          'orders': nextOrders,
        }),
      );
    } catch (_) {
      return false;
    }
  }

  void notice(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  void add(Product p) {
    if (saving) return;
    if ((cart[p.id] ?? 0) >= p.stock) {
      notice('Không đủ tồn kho: ${p.name}');
      return;
    }
    setState(() => cart[p.id] = (cart[p.id] ?? 0) + 1);
  }

  void scan(String code) {
    final matches = products.where((p) => p.barcode == code.trim());
    if (matches.isEmpty) {
      notice('Không tìm thấy mã vạch $code. Kiểm tra danh mục sản phẩm.');
      return;
    }
    add(matches.first);
    search.clear();
    setState(() {});
    if (mounted) searchFocus.requestFocus();
  }

  Future<void> camera() async {
    final result = await openScanner(context);
    if (result != null && mounted) scan(result);
  }

  Future<void> checkout() async {
    if (cart.isEmpty || saving) return;
    final method = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Thanh toán đơn hàng'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              money(total),
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: green,
              ),
            ),
            Text('$count sản phẩm'),
            const SizedBox(height: 24),
            ListTile(
              leading: const Icon(Icons.payments_outlined),
              title: const Text('Tiền mặt'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, 'Tiền mặt'),
            ),
            ListTile(
              leading: const Icon(Icons.account_balance_outlined),
              title: const Text('Chuyển khoản'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, 'Chuyển khoản'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
        ],
      ),
    );
    if (method == null || !mounted) return;
    setState(() => saving = true);
    final order = <String, dynamic>{
      'id': 'HD${DateTime.now().millisecondsSinceEpoch}',
      'date': DateTime.now().toIso8601String(),
      'method': method,
      'total': total,
      'count': count,
      'lines': cart.entries
          .map(
            (e) => {
              'name': product(e.key).name,
              'price': product(e.key).price,
              'qty': e.value,
            },
          )
          .toList(),
    };
    final next = products
        .map((p) => p.copyWith(stock: p.stock - (cart[p.id] ?? 0)))
        .toList();
    final nextOrders = [order, ...orders];
    final ok = await persist(next, nextOrders);
    if (!mounted) return;
    setState(() {
      saving = false;
      if (ok) {
        products = next;
        orders = nextOrders;
        cart.clear();
      }
    });
    if (ok) {
      notice('Thanh toán thành công');
      receipt(order);
    } else {
      notice('Không thể lưu đơn hàng. Vui lòng thử lại.');
    }
  }

  void receipt(Map<String, dynamic> order) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chi tiết hóa đơn'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(order['id']),
                Text(
                  '${order['date'].toString().substring(0, 16).replaceAll('T', ' ')} · ${order['method']}',
                ),
                const Divider(height: 28),
                for (final line in order['lines'])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('${line['name']} × ${line['qty']}'),
                        ),
                        Text(
                          money((line['price'] as int) * (line['qty'] as int)),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 28),
                Text(
                  'Tổng cộng  ${money(order['total'])}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  Future<void> editProduct([Product? p]) async {
    final name = TextEditingController(text: p?.name ?? '');
    final code = TextEditingController(text: p?.barcode ?? '');
    final price = TextEditingController(text: p?.price.toString() ?? '');
    final stock = TextEditingController(text: p?.stock.toString() ?? '0');
    var group = p?.category ?? categories.first;
    final form = GlobalKey<FormState>();
    final route = DialogRoute<Product>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(p == null ? 'Thêm sản phẩm' : 'Chỉnh sửa sản phẩm'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  TextFormField(
                    controller: name,
                    decoration: const InputDecoration(
                      labelText: 'Tên sản phẩm',
                    ),
                    validator: (v) => v!.trim().isEmpty ? 'Nhập tên' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: code,
                    decoration: InputDecoration(
                      labelText: 'Mã vạch',
                      suffixIcon: IconButton(
                        tooltip: 'Quét mã vạch bằng camera',
                        icon: const Icon(Icons.qr_code_scanner, color: green),
                        onPressed: () async {
                          final value = await openScanner(context);
                          if (value != null && context.mounted) {
                            code.text = value;
                          }
                        },
                      ),
                    ),
                    validator: (v) =>
                        v!.trim().isEmpty ||
                            products.any(
                              (x) => x.id != p?.id && x.barcode == v.trim(),
                            )
                        ? 'Mã trống hoặc đã tồn tại'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: group,
                    decoration: const InputDecoration(labelText: 'Danh mục'),
                    items: categories
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) => group = v!,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Giá bán (đ)'),
                    validator: (v) => (int.tryParse(v!) ?? 0) <= 0
                        ? 'Nhập giá lớn hơn 0'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: stock,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Tồn kho'),
                    validator: (v) =>
                        (int.tryParse(v!) ?? -1) < (cart[p?.id] ?? 0)
                        ? 'Tồn kho không hợp lệ hoặc nhỏ hơn số lượng trong giỏ'
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                final id =
                    p?.id ??
                    products.fold(0, (max, x) => x.id > max ? x.id : max) + 1;
                Navigator.pop(
                  context,
                  Product(
                    id,
                    name.text.trim(),
                    group,
                    int.parse(price.text),
                    int.parse(stock.text),
                    code.text.trim(),
                  ),
                );
              }
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    final result = await Navigator.of(context).push(route);
    await route.completed;
    name.dispose();
    code.dispose();
    price.dispose();
    stock.dispose();
    if (result == null || !mounted) return;
    setState(() => saving = true);
    final next = p == null
        ? [...products, result]
        : products.map((x) => x.id == p.id ? result : x).toList();
    final ok = await persist(next, orders);
    if (!mounted) return;
    setState(() {
      saving = false;
      if (ok) products = next;
    });
    notice(ok ? 'Đã lưu sản phẩm' : 'Không thể lưu sản phẩm');
  }

  IconData groupIcon(String group) => switch (group) {
    'Đồ uống' => Icons.local_drink_outlined,
    'Mì & thực phẩm' => Icons.ramen_dining,
    'Bánh kẹo' => Icons.cookie_outlined,
    'Gia vị' => Icons.soup_kitchen_outlined,
    'Gia dụng' => Icons.cleaning_services_outlined,
    _ => Icons.spa_outlined,
  };
  Color groupColor(String group) => [
    const Color(0xffdcece3),
    const Color(0xfffae6cf),
    const Color(0xfff5e0e7),
    const Color(0xfff5eed1),
    const Color(0xffdfeaf6),
    const Color(0xffe9e2f6),
  ][categories.indexOf(group)];
  Widget heading(String title, String subtitle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
        ),
      ),
      const SizedBox(height: 4),
      Text(subtitle, style: const TextStyle(color: Colors.black54)),
    ],
  );
  List<Product> get filtered {
    final q = search.text.trim().toLowerCase();
    return products
        .where(
          (p) =>
              (category == 'Tất cả' || p.category == category) &&
              (p.name.toLowerCase().contains(q) || p.barcode.contains(q)),
        )
        .toList();
  }

  Widget catalog() => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading('Bán hàng', 'Chọn sản phẩm hoặc quét mã vạch để tạo đơn'),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: search,
                focusNode: searchFocus,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                onSubmitted: scan,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Tìm tên hoặc nhập mã vạch, Enter',
                ),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: saving ? null : camera,
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Quét'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final c in ['Tất cả', ...categories])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(c),
                    selected: category == c,
                    onSelected: (_) => setState(() => category = c),
                    showCheckmark: false,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '${filtered.length} sản phẩm',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Colors.black54,
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('Không tìm thấy sản phẩm'))
              : GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    mainAxisExtent: 164,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, i) {
                    final p = filtered[i];
                    return Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: saving ? null : () => add(p),
                        child: Padding(
                          padding: const EdgeInsets.all(13),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      color: groupColor(p.category),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.all(12),
                                    child: Icon(
                                      groupIcon(p.category),
                                      color: green,
                                      size: 24,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    'Kho ${p.stock}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: p.stock < 10
                                          ? Colors.deepOrange
                                          : Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 9),
                              Expanded(
                                child: Text(
                                  p.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      money(p.price),
                                      style: const TextStyle(
                                        color: green,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.add_circle,
                                    color: green,
                                    size: 23,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    ),
  );
  Widget basket() => Container(
    color: Colors.white,
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (compactCart)
              IconButton(
                onPressed: () => setState(() => compactCart = false),
                icon: const Icon(Icons.arrow_back),
              )
            else
              const Icon(Icons.shopping_bag_outlined, color: green),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Đơn hàng',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
              ),
            ),
            TextButton(
              onPressed: cart.isEmpty || saving
                  ? null
                  : () => setState(cart.clear),
              child: const Text('Xóa giỏ'),
            ),
          ],
        ),
        const Divider(height: 26),
        Expanded(
          child: cart.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.shopping_cart_outlined,
                        size: 52,
                        color: Colors.black26,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Giỏ hàng đang trống',
                        style: TextStyle(color: Colors.black54),
                      ),
                    ],
                  ),
                )
              : ListView(
                  children: [
                    for (final e in cart.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product(e.key).name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Row(
                              children: [
                                IconButton(
                                  onPressed: saving
                                      ? null
                                      : () => setState(() {
                                          if (e.value == 1) {
                                            cart.remove(e.key);
                                          } else {
                                            cart[e.key] = e.value - 1;
                                          }
                                        }),
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                                Text('${e.value}'),
                                IconButton(
                                  onPressed: saving
                                      ? null
                                      : () => add(product(e.key)),
                                  icon: const Icon(Icons.add_circle_outline),
                                ),
                                const Spacer(),
                                Text(
                                  money(product(e.key).price * e.value),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 1),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const Divider(height: 24),
        Row(children: [const Text('Số lượng'), const Spacer(), Text('$count')]),
        const SizedBox(height: 12),
        Row(
          children: [
            const Text(
              'Tổng cộng',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  money(total),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: green,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton.icon(
            onPressed: cart.isEmpty || saving ? null : checkout,
            icon: const Icon(Icons.payments_outlined),
            label: const Text('Thanh toán', style: TextStyle(fontSize: 16)),
          ),
        ),
      ],
    ),
  );
  Widget inventory() => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          'Sản phẩm',
          '${products.length} mặt hàng · Quản lý giá bán, mã vạch và tồn kho',
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Tìm sản phẩm',
                ),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              onPressed: saving ? null : () => editProduct(),
              icon: const Icon(Icons.add),
              label: const Text('Thêm sản phẩm'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Card(
            color: Colors.white,
            child: ListView.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final p = filtered[i];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: groupColor(p.category),
                    child: Icon(groupIcon(p.category), color: green),
                  ),
                  title: Text(p.name),
                  subtitle: Text('${p.barcode} · ${p.category}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            money(p.price),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text('Kho: ${p.stock}'),
                        ],
                      ),
                      IconButton(
                        onPressed: saving ? null : () => editProduct(p),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    ),
  );
  Widget history() => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading('Lịch sử bán hàng', 'Theo dõi giao dịch đã hoàn tất'),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            metric(
              'Doanh thu',
              money(orders.fold<int>(0, (s, o) => s + (o['total'] as int))),
            ),
            metric('Đơn hàng', '${orders.length}'),
            metric(
              'Sản phẩm đã bán',
              '${orders.fold<int>(0, (s, o) => s + (o['count'] as int))}',
            ),
          ],
        ),
        const SizedBox(height: 20),
        Expanded(
          child: orders.isEmpty
              ? const Center(child: Text('Chưa có giao dịch'))
              : Card(
                  child: ListView.separated(
                    itemCount: orders.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final o = orders[i];
                      return ListTile(
                        leading: const Icon(Icons.receipt_long, color: green),
                        title: Text(o['id']),
                        subtitle: Text(
                          '${o['date'].toString().substring(0, 16).replaceAll('T', ' ')} · ${o['method']}',
                        ),
                        trailing: Text(
                          money(o['total']),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onTap: () => receipt(o),
                      );
                    },
                  ),
                ),
        ),
      ],
    ),
  );
  Widget metric(String label, String value) => Container(
    width: 200,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.black54)),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: green,
          ),
        ),
      ],
    ),
  );
  void select(int index) => setState(() {
    page = index;
    compactCart = false;
    category = 'Tất cả';
    search.clear();
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 980;
      final destinations = [
        const NavigationRailDestination(
          icon: Icon(Icons.point_of_sale_outlined),
          label: Text('Bán hàng'),
        ),
        const NavigationRailDestination(
          icon: Icon(Icons.inventory_2_outlined),
          label: Text('Sản phẩm'),
        ),
        const NavigationRailDestination(
          icon: Icon(Icons.receipt_long_outlined),
          label: Text('Lịch sử'),
        ),
      ];
      return Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: green,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.storefront, color: Colors.white),
              ),
              const SizedBox(width: 10),
              const Text(
                'Tạp hóa POS',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          actions: [
            if (wide)
              const Padding(
                padding: EdgeInsets.only(right: 24),
                child: Row(
                  children: [
                    Icon(Icons.circle, color: green, size: 9),
                    SizedBox(width: 8),
                    Text('Cửa hàng đang mở'),
                  ],
                ),
              ),
          ],
        ),
        body: Row(
          children: [
            if (wide)
              NavigationRail(
                backgroundColor: Colors.white,
                selectedIndex: page,
                onDestinationSelected: saving ? null : select,
                labelType: NavigationRailLabelType.all,
                destinations: destinations,
              ),
            Expanded(
              child: switch (page) {
                0 => !wide && compactCart ? basket() : catalog(),
                1 => inventory(),
                _ => history(),
              },
            ),
            if (wide && page == 0) SizedBox(width: 340, child: basket()),
          ],
        ),
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: page,
                onDestinationSelected: saving ? null : select,
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.point_of_sale_outlined),
                    label: 'Bán hàng',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.inventory_2_outlined),
                    label: 'Sản phẩm',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.receipt_long_outlined),
                    label: 'Lịch sử',
                  ),
                ],
              ),
        floatingActionButton: !wide && page == 0 && !compactCart
            ? FloatingActionButton.extended(
                onPressed: () => setState(() => compactCart = !compactCart),
                icon: const Icon(Icons.shopping_cart),
                label: Text('$count · ${money(total)}'),
              )
            : null,
      );
    },
  );
}

Future<String?> openScanner(BuildContext context) => Navigator.of(context)
    .push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const ScanScreen(),
      ),
    );

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  bool found = false;

  void finish([String? value]) {
    if (!mounted || found || ModalRoute.of(context)?.isCurrent != true) return;
    found = true;
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          fit: BoxFit.cover,
          onDetect: (capture) {
            for (final barcode in capture.barcodes) {
              final value = barcode.rawValue;
              if (value != null && value.isNotEmpty) {
                finish(value);
                return;
              }
            }
          },
          errorBuilder: (context, error) => const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Không thể mở camera. Hãy cấp quyền camera hoặc đóng để nhập mã vạch trực tiếp.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: IconButton(
                tooltip: 'Đóng camera',
                onPressed: finish,
                icon: const Icon(Icons.close, color: Colors.white),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  minimumSize: const Size(48, 48),
                ),
              ),
            ),
          ),
        ),
        const IgnorePointer(
          child: SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.all(24),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.all(Radius.circular(24)),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Text(
                      'Đưa mã vạch vào khung hình camera',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
