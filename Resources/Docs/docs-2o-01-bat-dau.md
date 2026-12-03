# C2o: bắt đầu

Chương này giới thiệu C2o (2oLang trong Catnip): nó là gì, chạy ra sao và một chương trình nhỏ nhất gồm những gì. Bạn không cần biết lập trình trước. Mọi ví dụ trong giáo trình đều đã được chạy thử, phần "Kết quả" là kết quả thật.

## 1. C2o là gì?

**2oLang** là ngôn ngữ lập trình nhỏ do Twoo Studio tạo ra. Trong Catnip nó được gọi là **C2o** (Catnip 2oLang) và file có đuôi `.2o`. Điểm khác biệt của nó:

- **Biên dịch thẳng ra mã máy.** Trình biên dịch đọc file `.2o` rồi sinh mã máy, không qua C hay assembler. Trên iOS nó sinh mã **arm64** và chạy ngay trong app.
- **Không có thư viện chuẩn đồ sộ.** Bạn tự viết hàm, hoặc nạp thư viện nhỏ bằng `#import`.
- **Tiếng Anh gọn, từ khoá ngắn:** `msg` để in, `define` để định nghĩa hàm, `drive` là mảng.

Mỗi lần bấm **Chạy** trong Catnip, app biên dịch `main.2o` rồi chạy kết quả, in vào terminal. Cần app có quyền JIT (xem chương "Dự án C2o trong Catnip").

## 2. Chương trình đầu tiên

```2o
global {}
var {}
entry {
    msg "Xin chào, C2o!\n";
}
```

Kết quả:

```text
Xin chào, C2o!
```

Chương trình có ba **khối**:

| Khối | Dùng để |
|---|---|
| `global { }` | khai báo biến toàn cục (dùng được ở mọi nơi) |
| `var { }` | khai báo biến của file này |
| `entry { }` | **điểm bắt đầu**: máy chạy từ đây |

`msg` in giá trị ra màn hình. `\n` là ký tự xuống dòng; không có nó thì dòng kế tiếp dính liền. Dấu `;` kết thúc câu lệnh (có thể bỏ khi câu lệnh kết thúc bằng xuống dòng, nhưng nên viết đầy đủ cho rõ).

> Trong Catnip hãy viết đủ ba khối `global`, `var`, `entry` ở file chính, kể cả khi hai khối đầu để trống.

## 3. In nhiều thứ, in màu

```2o
global {}
var {}
entry {
    msg "Dòng 1\n";
    msg "Dòng 2\n";
    msg "Xanh lá\n", green;
    msg "Đỏ\n", red;
}
```

Kết quả:

```text
Dòng 1
Dòng 2
Xanh lá
Đỏ
```

Thêm dấu phẩy và tên màu sau giá trị để in màu: `black red green yellow blue magenta cyan white gray`. Terminal của Catnip hiện màu; khi lưu ra file thì màu bị bỏ. (Ở phần kết quả phía trên không thấy màu vì đây là văn bản thuần.)

Một số ký tự đặc biệt trong chuỗi:

| Viết | Nghĩa |
|---|---|
| `\n` | xuống dòng |
| `\t` | dấu tab |
| `\\` | một dấu `\` |
| `\"` | một dấu nháy kép |

```2o
global {}
var {}
entry {
    msg "Cột A\tCột B\n";
    msg "Anh nói: \"chào\"\n";
}
```

Kết quả:

```text
Cột A	Cột B
Anh nói: "chào"
```

## 4. Chú thích

Chú thích là chữ dành cho người đọc, máy bỏ qua:

```2o
global {}
var {}
entry {
    // chú thích một dòng
    /* chú thích
       nhiều dòng */
    msg "chỉ dòng này được in\n";
}
```

Kết quả:

```text
chỉ dòng này được in
```

## 5. Thoát chương trình

`exit;` kết thúc chương trình ngay, `exit 3;` kết thúc với mã 3. Chương trình cũng tự dừng khi chạy hết khối `entry`.

```2o
global {}
var {}
entry {
    msg "trước\n";
    exit;
    msg "không bao giờ in\n";
}
```

Kết quả:

```text
trước
```

## 6. Khi có lỗi

Trình biên dịch báo **toàn bộ lỗi** một lượt, mỗi lỗi có `file:dòng:cột`, dòng mã và dấu `^` trỏ đúng chỗ. Hãy sửa từ trên xuống, vì một lỗi đầu có thể kéo theo lỗi phụ. Khi còn lỗi, chương trình không chạy.

Quy trình làm việc gợi ý: viết ít, bấm Chạy, đọc kết quả, rồi viết tiếp. Đừng viết cả trăm dòng rồi mới chạy lần đầu.

## Bài tập

1. In tên của bạn trên dòng 1, tuổi trên dòng 2, màu vàng.
2. In hai cột cách nhau bằng tab.
3. Cố tình bỏ dấu `;` hoặc `}` rồi đọc thông báo lỗi.

Chương sau: biến, kiểu dữ liệu và toán tử.
