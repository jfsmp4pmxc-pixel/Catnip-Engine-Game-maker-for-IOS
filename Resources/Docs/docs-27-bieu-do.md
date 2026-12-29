# Dự án "Biểu đồ"

Màn hình chia hai phần: **biểu đồ lớn ở trên** (vuốt ngang để đổi biểu đồ) và **bảng dữ liệu ở dưới**. Sửa số trong bảng, biểu đồ cập nhật ngay. Bảng dùng chung bộ máy với dự án Bảng tính nên có đủ công thức, định dạng, nhập CSV/Excel (xem chương 26).

## Tạo biểu đồ

1. Nhập dữ liệu vào bảng: hàng đầu là tên chuỗi, cột đầu là nhãn (ví dụ tháng).
2. Kéo chọn vùng dữ liệu.
3. Bấm **＋** trên thanh trên và chọn loại biểu đồ. Hộp thoại sửa biểu đồ mở ra.

Các loại: cột, thanh ngang, đường, vùng, tròn, vành khuyên, phân tán (XY), bong bóng, radar, histogram, kết hợp cột + đường, thác nước, đồng hồ đo.

## Sửa biểu đồ

Nút **thanh trượt** trên thanh trên mở menu của biểu đồ đang xem: sửa chi tiết, màu nền, nhân bản, dời trái/phải, xuất ảnh PNG, xoá.

Trong màn hình sửa:

- Vùng dữ liệu: nhiều khối cách nhau bằng dấu phẩy, ví dụ `A1:A7,E1:E7`; có thể lấy từ trang khác.
- Hàng đầu là tên chuỗi, cột đầu là nhãn, mỗi hàng là một chuỗi.
- Xếp chồng, xếp chồng 100%, đường xu hướng, đường cong mượt, điểm đánh dấu.
- Nhãn giá trị, chú giải (vị trí), tên trục X/Y, thang log, min/max trục.
- Bảng màu (6 bảng), cỡ tiêu đề, lỗ giữa của vành khuyên, số khoảng của histogram, giá trị tối đa của đồng hồ.

## Xuất

Menu **⋯ → Xuất**: biểu đồ hiện tại thành ảnh PNG, tất cả biểu đồ thành PNG hoặc một file PDF (mỗi trang một biểu đồ), dữ liệu thành CSV hoặc Excel.

**⋯ → Ẩn bảng dữ liệu** phóng biểu đồ ra toàn màn hình để trình bày.

## Lưu ý

Dữ liệu và biểu đồ lưu chung trong `sheet.cnsheet`. Dự án Bảng tính cũ có biểu đồ vẫn mở và hiện biểu đồ bình thường.
