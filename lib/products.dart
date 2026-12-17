class Product {
  Product(
    this.id,
    this.name,
    this.category,
    this.price,
    this.stock,
    this.barcode,
  );
  final int id;
  final String name, category, barcode;
  final int price, stock;

  Product copyWith({int? stock}) =>
      Product(id, name, category, price, stock ?? this.stock, barcode);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'price': price,
    'stock': stock,
    'barcode': barcode,
  };
  factory Product.fromJson(Map<String, dynamic> json) => Product(
    json['id'],
    json['name'],
    json['category'],
    json['price'],
    json['stock'],
    json['barcode'],
  );
}

String demoBarcode(int id) {
  final base = '200${id.toString().padLeft(9, '0')}';
  final sum = List.generate(
    12,
    (i) => int.parse(base[i]) * (i.isEven ? 1 : 3),
  ).reduce((a, b) => a + b);
  return '$base${(10 - sum % 10) % 10}';
}

const categories = [
  'Đồ uống',
  'Mì & thực phẩm',
  'Bánh kẹo',
  'Gia vị',
  'Gia dụng',
  'Chăm sóc cá nhân',
];

List<Product> seedProducts() {
  const items = <(String, int, int)>[
    ('Coca-Cola 330ml', 10000, 48),
    ('Pepsi 330ml', 10000, 36),
    ('7UP 330ml', 10000, 24),
    ('Sting dâu 330ml', 12000, 30),
    ('Aquafina 500ml', 6000, 60),
    ('Lavie 500ml', 6000, 48),
    ('Trà xanh C2 455ml', 11000, 24),
    ('Trà Ô Long Tea+ 450ml', 12000, 24),
    ('Sữa Vinamilk 180ml', 8000, 40),
    ('Nước dừa Cocoxim 330ml', 18000, 18),
    ('Mì Hảo Hảo tôm chua cay', 4500, 90),
    ('Mì Omachi xốt bò', 8500, 40),
    ('Mì Kokomi 90', 5000, 50),
    ('Mì 3 Miền', 3500, 60),
    ('Phở Vifon bò', 8500, 25),
    ('Miến Phú Hương', 10000, 20),
    ('Cháo Gấu Đỏ', 5500, 30),
    ('Bún gạo khô 400g', 25000, 15),
    ('Cá hộp 3 Cô Gái 155g', 22000, 24),
    ('Xúc xích tiệt trùng 40g', 7500, 32),
    ('Oreo vani 119g', 18000, 20),
    ('Choco Pie 6 cái', 35000, 15),
    ('Bánh AFC rau cải', 12000, 25),
    ('Snack Oishi tôm', 6000, 42),
    ('Snack Poca khoai tây', 12000, 22),
    ('Kẹo Alpenliebe', 10000, 20),
    ('Bánh gạo One One', 24000, 18),
    ('KitKat 4 thanh', 18000, 16),
    ('Nước mắm Nam Ngư 500ml', 28000, 20),
    ('Dầu ăn Tường An 1L', 49000, 14),
    ('Đường Biên Hòa 1kg', 27000, 20),
    ('Muối i-ốt 500g', 8000, 30),
    ('Hạt nêm Knorr 400g', 42000, 12),
    ('Bột ngọt Ajinomoto 400g', 35000, 15),
    ('Tương ớt Chin-su 250g', 16000, 25),
    ('Nước tương Maggi 300ml', 22000, 18),
    ('Nước rửa chén Sunlight 750g', 32000, 18),
    ('Bột giặt OMO 400g', 24000, 20),
    ('Nước xả Comfort 800ml', 65000, 8),
    ('Khăn giấy hộp 180 tờ', 26000, 16),
    ('Giấy vệ sinh 10 cuộn', 54000, 10),
    ('Túi rác đen 1kg', 38000, 12),
    ('Miếng rửa chén 3 cái', 12000, 25),
    ('Nước lau sàn 1L', 35000, 9),
    ('Kem đánh răng P/S 180g', 35000, 15),
    ('Bàn chải Colgate', 18000, 20),
    ('Dầu gội Clear 170ml', 49000, 10),
    ('Xà phòng Lifebuoy 90g', 13000, 25),
    ('Sữa tắm Dove 180g', 55000, 8),
    ('Bông tăm 100 cây', 10000, 20),
  ];
  return List.generate(items.length, (i) {
    final (name, price, stock) = items[i];
    final category = i < 10
        ? 0
        : i < 20
        ? 1
        : i < 28
        ? 2
        : i < 36
        ? 3
        : i < 44
        ? 4
        : 5;
    return Product(
      i + 1,
      name,
      categories[category],
      price,
      stock,
      demoBarcode(i + 1),
    );
  });
}
