# C2o: biến, kiểu dữ liệu và toán tử

## 1. Biến là gì?

**Biến** là một ô nhớ có tên, chứa một giá trị. Trong C2o có hai chỗ khai báo biến:

```2o
global {
    int diem = 0;            // toàn cục: KHÔNG dùng db
}
var {
    db int tuoi = 20;        // của file này: BẮT BUỘC db
    db string ten = "Lan";
}
entry {
    msg ten + " " + tuoi + "\n";
    diem = diem + 5;
    msg diem; msg "\n";
}
```

Kết quả:

```text
Lan 20
5
```

- Trong `global` viết `kiểu tên = giá trị;`.
- Trong `var` thêm `db` phía trước.
- Bên trong `entry` và hàm **bỏ cả `db` lẫn kiểu**: `x = 10;` tự tạo biến cục bộ `x`.
- Nếu tên đã có (khai báo ở `var`/`global`) thì phép gán sửa chính biến đó.

## 2. Các kiểu dữ liệu

| Kiểu | Chứa | Ví dụ |
|---|---|---|
| `int` | số nguyên 32 bit | `-5`, `100` |
| `short` | số nguyên −32768..32767 | `1000` |
| `char` | số nguyên −128..127 | `65` |
| `long` | số nguyên lớn (63 bit trên arm64) | `1000000000` |
| `float`, `double` | số thực | `3.14` |
| `bool` | `true` hoặc `false` | `true` |
| `string` | chuỗi chữ | `"xin chào"` |
| `drive` | dãy giá trị (mảng) | xem chương 3 |

`nil` nghĩa là "không có giá trị", gán được cho mọi kiểu.

Khai báo có kiểu số thì **được kiểm tra mỗi lần gán**: ghi thẳng giá trị sai kiểu hoặc ngoài khoảng thì báo lỗi lúc biên dịch; giá trị tính ra lúc chạy mà vượt khoảng thì chương trình dừng kèm thông báo.

```2o
global {
    short s = 100;
    bool ok = true;
    double d = 2;
}
var {}
entry {
    s = s + 100;
    msg s; msg "\n";
    ok = 3 > 4;
    msg ok; msg "\n";
    msg d; msg "\n";
}
```

Kết quả:

```text
200
false
2.0
```

Biến `double` luôn in có phần thập phân (`2.0`). Lưu ý: số thực gán vào biến nguyên bị **cắt phần lẻ**; số nguyên gán vào biến `float`/`double` thành số thực.

## 3. Toán tử số học

| Toán tử | Ý nghĩa |
|---|---|
| `+ - * /` | cộng, trừ, nhân, chia |
| `%` | chia lấy dư |
| `a^b` | luỹ thừa |

Phép chia: chia hết thì ra số nguyên, không thì ra số thực. Chia cho 0 báo lỗi lúc chạy.

```2o
global {}
var {}
entry {
    msg 7 + 3; msg "\n";
    msg 7 / 2; msg "\n";
    msg 8 / 2; msg "\n";
    msg 7 % 3; msg "\n";
    msg 2^10; msg "\n";
    msg (1 + 2) * 3; msg "\n";
}
```

Kết quả:

```text
10
3.5
4
1
1024
9
```

Thứ tự ưu tiên giống toán học: `^`, rồi `* / %`, rồi `+ -`. Dùng ngoặc `( )` để chủ động.

Số nguyên tràn khỏi phạm vi 63 bit thì tự chuyển sang số thực, và số thực từ `1e15` trở lên in dạng khoa học.

## 4. So sánh và logic

`== != < > <= >=` cho kết quả `bool`. Kết hợp điều kiện bằng `and`, `or`, `not` (hoặc `!`); chúng **tính tắt**: nếu đã biết kết quả thì không tính vế còn lại.

```2o
global {}
var {}
entry {
    a = 7;
    msg a > 3; msg "\n";
    msg a == 8; msg "\n";
    msg a > 3 and a < 10; msg "\n";
    msg a < 3 or a > 5; msg "\n";
    msg not (a == 7); msg "\n";
}
```

Kết quả:

```text
true
false
true
true
false
```

## 5. Chuỗi

Nối chuỗi bằng `+`. Với số thì `+` đứng cạnh chuỗi sẽ tự chuyển số thành chữ.

```2o
global {}
var {
    db string ho = "Nguyễn";
    db string ten = "An";
}
entry {
    msg "Tên: " + ho + " " + ten + "\n";
    msg "Dài: " + len ten + "\n";
    msg "Ký tự đầu: " + ten[1] + "\n";
}
```

Kết quả:

```text
Tên: Nguyễn An
Dài: 2
Ký tự đầu: A
```

- `len x` cho độ dài chuỗi (đếm theo ký tự UTF-8, nên tiếng Việt có dấu đếm đúng).
- Chỉ số chuỗi và drive **tính từ 1**.

## 6. Số ngẫu nhiên

`random(a to b)` cho số nguyên ngẫu nhiên trong đoạn `[a, b]` (gồm cả hai đầu). `random()` cho số thực trong `[0, 1)`.

```2o
global {}
var {}
entry {
    x = random(1 to 6);
    if (x >= 1 and x <= 6) { msg "xúc xắc hợp lệ\n"; }
}
```

Kết quả:

```text
xúc xắc hợp lệ
```

## Bài tập

1. Tính chu vi và diện tích hình tròn bán kính 5 (π = 3.14159) bằng `double`.
2. Đổi 1234 giây ra "phút:giây" bằng `/` và `%`.
3. Viết biểu thức logic kiểm tra một số nằm trong đoạn [10, 20].

Chương sau: rẽ nhánh, vòng lặp, hàm, drive và đối tượng.
