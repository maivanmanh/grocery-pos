# Tạp hóa POS

Ứng dụng Flutter Web quản lý bán hàng tại quầy cho cửa hàng tạp hóa.

## Chạy ứng dụng

```sh
flutter pub get
flutter run -d chrome
```

Build để triển khai lên máy chủ web:

```sh
flutter build web
```

Tệp triển khai nằm trong `build/web/`.

## Chức năng

- Bán hàng theo danh mục, tìm kiếm tên hoặc mã vạch, điều chỉnh số lượng.
- Quét mã vạch bằng camera toàn màn hình hoặc máy quét USB/Bluetooth ở chế độ bàn phím. Nút camera cạnh ô mã vạch trong form thêm/chỉnh sửa sản phẩm tự điền mã đã quét.
- Thanh toán tiền mặt hoặc ghi nhận chuyển khoản, tự động trừ tồn kho.
- Thêm và chỉnh sửa sản phẩm, giá bán, mã vạch và tồn kho.
- Lịch sử hóa đơn, tổng doanh thu và số lượng đã bán.
- 50 sản phẩm mẫu, 6 danh mục, giá bằng VND.
- Lịch sử hóa đơn giả lập trong 90 ngày hoàn chỉnh trước lần mở đầu tiên. Tồn kho mẫu là số dư hiện tại sau bán hàng và nhập hàng giả định. Các hóa đơn có tiền tố HD-MAU để nhận biết dữ liệu demo.

Để thử quét bằng bàn phím, đặt con trỏ trong ô tìm kiếm ở màn hình bán hàng, nhập mã `2000000000015` rồi Enter. Có thể sao chép mã vạch mẫu trong danh mục sản phẩm. Máy quét nên được cấu hình gửi Enter sau mã.

Mã vạch mẫu là EAN-13 nội bộ, không phải mã thương mại chính thức trên bao bì. Sửa mã trong danh mục tương ứng với mã thực tế trước khi bán hàng. Camera cần quyền truy cập và trang chạy qua localhost hoặc HTTPS.

Sản phẩm và hóa đơn được lưu trong bộ nhớ cục bộ của trình duyệt. MVP hoạt động cho một quầy, không có máy chủ đồng bộ, tài khoản người dùng hoặc tích hợp ngân hàng. Chuyển khoản là phương thức ghi nhận giao dịch thủ công.
