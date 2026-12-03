# Python: biến, kiểu dữ liệu và toán tử

## 1. Biến

**Biến** là một cái tên trỏ tới một giá trị. Tạo biến bằng dấu `=` (phép **gán**): tên bên trái, giá trị bên phải. Không cần khai báo kiểu trước.

```python
ten = "Mèo"
tuoi = 3
print(ten, tuoi)
tuoi = tuoi + 1
print(ten, tuoi)
```

Kết quả:

```text
Mèo 3
Mèo 4
```

Dấu `=` **không** phải so sánh bằng nhau như trong toán học: nó nghĩa là "tính vế phải rồi gắn tên vế trái vào kết quả". Vì vậy `tuoi = tuoi + 1` hợp lệ: lấy `tuoi` cũ, cộng 1, rồi gắn tên `tuoi` vào kết quả mới.

### Quy tắc đặt tên

- Gồm chữ cái, chữ số và dấu gạch dưới `_`; **không** bắt đầu bằng chữ số.
- Phân biệt hoa/thường: `diem` và `Diem` là hai biến khác nhau.
- Không trùng từ khoá của Python (`if`, `for`, `while`, `def`, `class`, `True`, `None`...).
- Quy ước: tên thường viết thường, nối bằng gạch dưới (`so_luong`, `tong_diem`). Nên đặt tên có nghĩa.

Gán nhiều biến một lúc:

```python
x, y = 3, 4
a = b = 0
print(x, y, a, b)
x, y = y, x
print(x, y)
```

Kết quả:

```text
3 4 0 0
4 3
```

Dòng `x, y = y, x` hoán đổi hai biến mà không cần biến tạm.

## 2. Các kiểu dữ liệu cơ bản

| Kiểu | Ý nghĩa | Ví dụ |
|---|---|---|
| `int` | số nguyên (không giới hạn độ lớn) | `42`, `-7` |
| `float` | số thực | `3.14`, `2.0` |
| `str` | chuỗi ký tự | `"xin chào"` |
| `bool` | đúng/sai | `True`, `False` |
| `NoneType` | "không có gì" | `None` |

Hàm `type()` cho biết kiểu:

```python
print(type(42))
print(type(3.14))
print(type("chữ"))
print(type(True))
print(type(None))
```

Kết quả:

```text
<class 'int'>
<class 'float'>
<class 'str'>
<class 'bool'>
<class 'NoneType'>
```

Số nguyên Python **không bị tràn**:

```python
print(2 ** 100)
```

Kết quả:

```text
1267650600228229401496703205376
```

Có thể viết số lớn cho dễ đọc bằng dấu gạch dưới: `1_000_000`.

## 3. Toán tử số học

| Toán tử | Ý nghĩa | Ví dụ | Kết quả |
|---|---|---|---|
| `+` `-` `*` | cộng, trừ, nhân | `7 * 3` | `21` |
| `/` | chia (luôn ra `float`) | `7 / 2` | `3.5` |
| `//` | chia lấy phần nguyên (làm tròn xuống) | `7 // 2` | `3` |
| `%` | chia lấy dư | `7 % 2` | `1` |
| `**` | luỹ thừa | `2 ** 10` | `1024` |

```python
print(7 / 2)
print(8 / 2)
print(7 // 2)
print(-7 // 2)
print(7 % 3)
print(2 ** 10)
print(10 % 2 == 0)
```

Kết quả:

```text
3.5
4.0
3
-4
1
1024
True
```

Chú ý `8 / 2` ra `4.0` (số thực), và `-7 // 2` ra `-4` vì làm tròn **xuống** (về phía âm vô cực).

Thứ tự ưu tiên giống toán: `**`, rồi `* / // %`, rồi `+ -`. Dùng ngoặc để chủ động.

**Gán rút gọn:** `x += 5` nghĩa là `x = x + 5`; tương tự `-=`, `*=`, `/=`, `//=`, `%=`, `**=`.

```python
diem = 10
diem += 5
diem *= 2
print(diem)
```

Kết quả:

```text
30
```

### Số thực và sai số

Máy lưu số thực dạng nhị phân nên có sai số nhỏ:

```python
print(0.1 + 0.2)
print(round(0.1 + 0.2, 2))
```

Kết quả:

```text
0.30000000000000004
0.3
```

Đừng so sánh hai số thực bằng `==`; hãy so với một sai số nhỏ, hoặc làm tròn bằng `round(x, số_chữ_số)`.

## 4. Chuỗi

Chuỗi viết trong `"..."` hoặc `'...'`. Chuỗi nhiều dòng dùng ba nháy `"""..."""`.

```python
ten = "Catnip"
print(len(ten))
print(ten + " Engine")
print(ten * 3)
print(ten[0], ten[-1])
print(ten[1:4])
print(ten.upper())
```

Kết quả:

```text
6
Catnip Engine
CatnipCatnipCatnip
C p
atn
CATNIP
```

- `len(s)`: độ dài. `+` nối chuỗi, `*` lặp chuỗi.
- **Chỉ số tính từ 0**; số âm đếm từ cuối (`-1` là ký tự cuối).
- **Cắt lát** `s[a:b]` lấy từ vị trí `a` đến trước `b`. Bỏ `a` thì từ đầu, bỏ `b` thì tới cuối.
- Chuỗi **bất biến**: không sửa từng ký tự được (`ten[0] = "c"` báo lỗi); phải tạo chuỗi mới.

### Phương thức hay dùng

```python
s = "  Xin chào, Catnip!  "
print(s.strip())
print(s.lower())
print(s.replace("Catnip", "Python"))
print(s.strip().split(", "))
print("Catnip" in s)
print(s.strip().startswith("Xin"))
print("-".join(["a", "b", "c"]))
```

Kết quả:

```text
Xin chào, Catnip!
  xin chào, catnip!  
  Xin chào, Python!  
['Xin chào', 'Catnip!']
True
True
a-b-c
```

### f-string: chèn biến vào chuỗi

Đặt `f` trước dấu nháy, biểu thức trong `{ }`:

```python
ten = "Lan"
diem = 8.5
print(f"{ten} được {diem} điểm")
print(f"Gấp đôi: {diem * 2}")
print(f"Làm tròn: {3.14159:.2f}")
print(f"Rộng 6: [{42:6}] [{42:<6}] [{'ab':>6}]")
```

Kết quả:

```text
Lan được 8.5 điểm
Gấp đôi: 17.0
Làm tròn: 3.14
Rộng 6: [    42] [42    ] [    ab]
```

`:.2f` = 2 chữ số thập phân; `:6` = chiếm 6 ô; `<` căn trái, `>` căn phải.

## 5. Đổi kiểu

`input()` luôn trả về **chuỗi**. Muốn tính toán phải đổi kiểu bằng `int()`, `float()`, `str()`.

```python
tuoi = input("Tuổi: ")
print(type(tuoi))
tuoi = int(tuoi)
print("Năm sau:", tuoi + 1)
```

Với đầu vào:

```input
20
```

Kết quả:

```text
Tuổi: <class 'str'>
Năm sau: 21
```

```python
print(int("42") + 1)
print(float("3.5") * 2)
print(str(7) + "7")
print(int(3.99))
print(bool(0), bool(""), bool("a"), bool(5))
```

Kết quả:

```text
43
7.0
77
3
False False True True
```

`int(3.99)` **cắt** phần lẻ (không làm tròn). Với `bool`: `0`, `0.0`, `""` (chuỗi rỗng), `None`, danh sách rỗng... là `False`; còn lại là `True`. Đổi không được (như `int("abc")`) gây lỗi `ValueError` (chương 6 dạy cách bắt lỗi).

## 6. Bool và so sánh

So sánh: `==` `!=` `<` `>` `<=` `>=` cho `True`/`False`. Kết hợp bằng `and`, `or`, `not`. Có thể viết so sánh dây chuyền:

```python
x = 15
print(x > 10)
print(x == 15 and x % 2 == 0)
print(10 < x < 20)
print(not x > 100)
print("a" < "b")
```

Kết quả:

```text
True
False
True
True
True
```

## 7. `None`

`None` là giá trị đặc biệt nghĩa "chưa có/không có". So sánh bằng `is None`:

```python
ket_qua = None
print(ket_qua is None)
ket_qua = 5
print(ket_qua is not None)
```

Kết quả:

```text
True
True
```

## Lỗi thường gặp

| Triệu chứng | Nguyên nhân |
|---|---|
| `TypeError: can only concatenate str (not "int") to str` | Cộng chuỗi với số: dùng `str(n)` hoặc f-string. |
| `ValueError: invalid literal for int()` | `int("abc")`, hoặc `int("3.5")` (dùng `int(float("3.5"))`). |
| `NameError` | Dùng biến chưa gán, hoặc gõ sai tên. |
| `ZeroDivisionError` | Chia cho 0. |

## Bài tập

1. Hỏi bán kính, tính chu vi và diện tích hình tròn (π ≈ 3.14159), in 2 chữ số thập phân.
2. Đổi 3725 giây ra `giờ:phút:giây` bằng `//` và `%`.
3. Hoán đổi hai biến `a`, `b` không dùng biến thứ ba.
4. Cho `s = "Python rất vui"`: in độ dài, ký tự cuối, và 6 ký tự đầu.
5. Hỏi hai số, in tổng, hiệu, tích, thương (một chữ số thập phân).

### Gợi ý đáp án

1. `r = float(input())`; `print(f"{2*3.14159*r:.2f} {3.14159*r**2:.2f}")`.
2. `g = 3725 // 3600`; `p = 3725 % 3600 // 60`; `gi = 3725 % 60` → `1:2:5`.
3. `a, b = b, a`.
4. `len(s)`, `s[-1]`, `s[:6]`.
5. Nhớ dùng `float(input())` hoặc `int(input())`.

## Tóm tắt

- Biến = tên trỏ tới giá trị; kiểu cơ bản `int`, `float`, `str`, `bool`, `None`.
- Toán tử: `/` luôn ra số thực, `//` chia nguyên, `%` dư, `**` luỹ thừa.
- Chuỗi chỉ số từ 0, cắt lát `s[a:b]`, bất biến; dùng f-string để định dạng.
- `input()` ra chuỗi: đổi bằng `int()`/`float()`.

Chương sau: Rẽ nhánh, vòng lặp và hàm.
