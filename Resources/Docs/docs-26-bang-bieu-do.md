# Dự án "Bảng, biểu đồ"

Loại dự án này là một bảng tính kiểu Excel ngay trong Catnip: nhiều trang, công thức, định dạng, biểu đồ, nhập/xuất CSV và Excel. Dữ liệu lưu trong file `sheet.cnsheet` (JSON) ở thư mục dự án, nên xem được trong app Tệp và đẩy lên GitHub như file thường.

## Thao tác cơ bản

- **Chạm** một ô để chọn, **chạm lần nữa** (hoặc gõ) để sửa. Thanh công thức nằm phía trên lưới.
- **Kéo** để chọn vùng; kéo chấm ở góc vùng chọn để mở rộng.
- **Chạm tiêu đề cột/hàng** để chọn cả cột/hàng, chạm lần hai để mở menu (chèn, xoá, ẩn, tự vừa độ rộng, sắp xếp, lọc). Kéo mép tiêu đề để đổi độ rộng/cao.
- **Chụm hai ngón** để thu phóng. Nhấn giữ ô để mở menu sao chép/cắt/dán/điền.
- **Hoàn tác / làm lại** bằng nút ↶ ↷ (tối đa 80 bước).
- Thanh dưới cùng là các trang; nhấn giữ một trang để đổi tên, nhân bản, dời hoặc xoá.

## Công thức

Bắt đầu bằng `=`. Ví dụ:

```
=SUM(B2:B7)
=AVERAGE(B2:B7)
=IF(B2>100, "Đạt", "Chưa")
=VLOOKUP("Hà Nội", A2:D7, 2, FALSE)
=SUMIF(A2:A7, "Hà Nội", B2:B7)
=Doanh số!B2 * 1.1
=TEXT(B2, "#,##0.00")
```

- Tham chiếu: `A1`, `$A$1`, vùng `A1:C5`, cả cột `A:A`, trang khác `Trang2!A1` hoặc `'Tên có dấu cách'!A1`.
- Khi nhập tên hàm, thanh phím phía trên bàn phím gợi ý tên hàm và hiện chữ ký (tham số hiện tại in đậm). Nút **ƒx** mở danh sách hàm theo nhóm.
- Khi đang gõ công thức, **chạm một ô** để chèn tham chiếu của ô đó.
- Lỗi hiển thị như Excel: `#DIV/0!`, `#REF!`, `#NAME?`, `#VALUE!`, `#N/A`, `#CYCLE!` (vòng tham chiếu).
- Hàm có sẵn (~150): toán học, logic, thống kê (COUNTIF/SUMIFS/AVERAGEIFS, MEDIAN, STDEV, hồi quy SLOPE/INTERCEPT/FORECAST…), chữ, ngày giờ, tra cứu (VLOOKUP, HLOOKUP, INDEX, MATCH, XLOOKUP) và tài chính (PMT, FV, PV, NPV, IRR).
- Dán/điền công thức tự dịch tham chiếu tương đối. Chèn hoặc xoá hàng/cột tự sửa công thức, ô gộp, định dạng có điều kiện và vùng biểu đồ **trong cùng trang** (tham chiếu từ trang khác chưa được sửa).

## Định dạng

Đậm, nghiêng, gạch chân, gạch ngang, cỡ chữ, màu chữ, màu nền, căn ngang/dọc, ngắt dòng, viền, gộp ô, kiểu số (số, phần trăm, tiền USD/EUR/VND, ngày, giờ, khoa học, văn bản) và số chữ số thập phân. **Cố định hàng/cột**, ẩn hàng/cột, ẩn đường lưới.

**Định dạng có điều kiện** (⋯ → Định dạng có điều kiện): so sánh, nằm giữa, chứa chữ, ô trống, giá trị trùng, N lớn/nhỏ nhất, thang màu 2–3 màu và thanh dữ liệu.

## Dữ liệu

Sắp xếp A→Z / Z→A (tự nhận hàng tiêu đề), lọc cột, tìm và thay thế, điền xuống/sang phải (sao chép hoặc chuỗi số, ngày, `Q1→Q2`), dán đặc biệt (giá trị, định dạng, hoán vị), thống kê mô tả vùng chọn, và **bảng tổng hợp (Pivot)** tạo ra một trang mới kèm biểu đồ (tĩnh, không tự cập nhật).

## Biểu đồ

Chọn vùng rồi chọn "Thêm biểu đồ từ vùng chọn". Các loại: cột, thanh ngang, đường, vùng, tròn, vành khuyên, phân tán (XY), bong bóng, radar, histogram, kết hợp cột + đường, thác nước, đồng hồ đo.

- Chạm biểu đồ để chọn, kéo để dời, kéo góc để đổi cỡ, nhấn giữ để mở menu (sửa, xoá, xuất ảnh PNG).
- Trong màn hình sửa: vùng dữ liệu (nhiều khối cách nhau bằng dấu phẩy, ví dụ `A1:A7,E1:E7`), hàng đầu là tên chuỗi, cột đầu là nhãn, mỗi hàng là một chuỗi, xếp chồng/100%, đường xu hướng, đường cong mượt, nhãn giá trị, chú giải (vị trí), tên trục, thang log, min/max, bảng màu.
- Biểu đồ tự cập nhật khi dữ liệu đổi.

## Nhập và xuất

⋯ → Nhập / xuất:

- Nhập: CSV, TSV (tự nhận dấu phân cách), JSON (mảng đối tượng hoặc mảng mảng), Excel `.xlsx` (công thức, gộp ô, độ rộng cột).
- Xuất trang: CSV, TSV, Markdown, HTML, JSON, PDF (kèm biểu đồ). Xuất cả sổ: Excel `.xlsx` (giữ công thức, định dạng, gộp ô, cố định hàng/cột).

## Giới hạn hiện tại

- Tối đa 5000 hàng × 200 cột mỗi trang.
- File `.xlsx` xuất ra chưa chứa biểu đồ và định dạng có điều kiện.
- Bảng tổng hợp là kết quả tĩnh. Không có macro, mảng động (`FILTER`, `SORT`…) hay ảnh trong ô.
