import 'dart:math';

import 'products.dart';

/// Generates 90 complete days of fictional receipt history.
/// The product seed represents current stock after previous sales and restocks.
List<Map<String, dynamic>> seedSales(List<Product> products, DateTime now) {
  final random = Random(20261217);
  final today = DateTime(now.year, now.month, now.day);
  final orders = <Map<String, dynamic>>[];
  for (var daysAgo = 90; daysAgo >= 1; daysAgo--) {
    final day = DateTime(today.year, today.month, today.day - daysAgo);
    final dailyOrders = 5 + random.nextInt(8);
    for (var index = 0; index < dailyOrders; index++) {
      final date = DateTime(day.year, day.month, day.day, 7, 0).add(
        Duration(minutes: (index * 780 ~/ dailyOrders) + random.nextInt(30)),
      );
      final quantities = <int, int>{};
      final selections = 1 + random.nextInt(6);
      for (var item = 0; item < selections; item++) {
        final productIndex = random.nextInt(products.length);
        quantities.update(
          productIndex,
          (qty) => qty + 1 + random.nextInt(3),
          ifAbsent: () => 1 + random.nextInt(3),
        );
      }
      final lines = quantities.entries.map((entry) {
        final product = products[entry.key];
        return {
          'name': product.name,
          'price': product.price,
          'qty': entry.value,
        };
      }).toList();
      final total = lines.fold<int>(
        0,
        (sum, line) => sum + (line['price'] as int) * (line['qty'] as int),
      );
      orders.add({
        'id':
            'HD-MAU-${date.year}${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}-${index + 1}',
        'date': date.toIso8601String(),
        'method': random.nextInt(10) < 6 ? 'Tiền mặt' : 'Chuyển khoản',
        'total': total,
        'count': quantities.values.fold<int>(0, (sum, qty) => sum + qty),
        'lines': lines,
      });
    }
  }
  return orders.reversed.toList();
}
