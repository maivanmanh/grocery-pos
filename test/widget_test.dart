import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_pos/products.dart';
import 'package:grocery_pos/sales_seed.dart';
import 'package:grocery_pos/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('50 unique valid sample barcodes', () {
    final products = seedProducts();
    expect(products.length, 50);
    expect(products.map((p) => p.barcode).toSet().length, 50);
    for (final p in products) {
      final digits = p.barcode.split('').map(int.parse).toList();
      expect(digits.length, 13);
      expect(
        List.generate(
              13,
              (i) => digits[i] * (i.isEven ? 1 : 3),
            ).reduce((a, b) => a + b) %
            10,
        0,
      );
    }
  });
  test('90 days of coherent seeded receipts', () {
    final orders = seedSales(seedProducts(), DateTime(2026, 12, 17));
    expect(
      orders.map((o) => (o['date'] as String).substring(0, 10)).toSet().length,
      90,
    );
    expect(orders.map((o) => o['id']).toSet().length, orders.length);
    expect(orders.first['date'], startsWith('2026-12-16'));
    expect(orders.last['date'], startsWith('2026-09-18'));
    for (final order in orders) {
      final lines = order['lines'] as List;
      expect(
        order['total'],
        lines.fold<int>(
          0,
          (sum, l) => sum + (l['price'] as int) * (l['qty'] as int),
        ),
      );
      expect(
        order['count'],
        lines.fold<int>(0, (sum, l) => sum + (l['qty'] as int)),
      );
    }
  });
  testWidgets('POS catalog is displayed', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(PosApp(prefs: prefs));
    await tester.pumpAndSettle();
    expect(find.text('50 sản phẩm'), findsOneWidget);
    expect(find.text('Coca-Cola 330ml'), findsOneWidget);
  });
  testWidgets('barcode sale deducts inventory and persists receipt', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(PosApp(prefs: prefs));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), demoBarcode(1));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thanh toán'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tiền mặt'));
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết hóa đơn'), findsOneWidget);
    final data = jsonDecode(prefs.getString('pos.v1')!);
    expect(data['products'][0]['stock'], 47);
    expect(data['orders'][0]['total'], 10000);
    expect(data['orders'].length, greaterThan(450));
  });
}
