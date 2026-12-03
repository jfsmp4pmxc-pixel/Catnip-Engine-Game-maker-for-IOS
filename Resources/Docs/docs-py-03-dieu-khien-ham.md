# Python: rẽ nhánh, vòng lặp và hàm

## 1. Khối lệnh và thụt lề

Python gom lệnh thành **khối** bằng thụt lề (thường 4 dấu cách). Dòng kết thúc bằng dấu `:` báo hiệu sắp có một khối thụt vào bên dưới. Mọi dòng trong cùng khối phải thụt đều nhau.

## 2. Rẽ nhánh `if`

```python
diem = 7.5
if diem >= 8:
    print("Giỏi")
elif diem >= 6.5:
    print("Khá")
elif diem >= 5:
    print("Trung bình")
else:
    print("Yếu")
```

Kết quả:

```text
Khá
```

Python kiểm tra từng điều kiện từ trên xuống và chạy khối đầu tiên đúng; `elif` là "nếu không thì nếu", `else` là phần còn lại. `elif` và `else` đều tuỳ chọn.

**Giá trị đúng/sai:** `0`, `""`, `None`, `[]` coi là sai; còn lại đúng. Nên có thể viết `if ten:` để kiểm tra chuỗi không rỗng.

Biểu thức điều kiện một dòng:

```python
tuoi = 20
nhom = "người lớn" if tuoi >= 18 else "trẻ em"
print(nhom)
```

Kết quả:

```text
người lớn
```

## 3. Vòng lặp `for`

`for` duyệt qua từng phần tử của một dãy. `range(n)` sinh các số `0..n-1`.

```python
for i in range(5):
    print(i, end=" ")
print()
for i in range(1, 6):
    print(i, end=" ")
print()
for i in range(10, 0, -3):
    print(i, end=" ")
print()
for ch in "mèo":
    print(ch)
```

Kết quả:

```text
0 1 2 3 4 
1 2 3 4 5 
10 7 4 1 
m
è
o
```

`range(bắt_đầu, kết_thúc, bước)`: kết thúc **không** được tính, bước có thể âm.

```python
tong = 0
for i in range(1, 101):
    tong += i
print("Tổng 1..100 =", tong)
```

Kết quả:

```text
Tổng 1..100 = 5050
```

## 4. Vòng lặp `while`

Lặp khi điều kiện còn đúng:

```python
n = 1
while n < 100:
    n *= 2
print(n)
```

Kết quả:

```text
128
```

Cẩn thận vòng lặp vô hạn: đảm bảo trong khối có gì đó làm điều kiện cuối cùng sai (hoặc dùng `break`).

## 5. `break`, `continue`, `else` của vòng lặp

- `break` thoát hẳn vòng lặp; `continue` bỏ qua lượt hiện tại.
- Khối `else` đặt sau vòng lặp chạy nếu vòng lặp **không** bị `break`.

```python
for i in range(1, 10):
    if i % 2 == 0:
        continue
    if i > 7:
        break
    print(i, end=" ")
print()

for n in range(2, 8):
    for d in range(2, n):
        if n % d == 0:
            break
    else:
        print(n, "là số nguyên tố")
```

Kết quả:

```text
1 3 5 7 
2 là số nguyên tố
3 là số nguyên tố
5 là số nguyên tố
7 là số nguyên tố
```

Một mẫu thường gặp là vòng lặp nhập đến khi đúng:

```python
while True:
    s = input("Nhập số dương: ")
    if s.isdigit() and int(s) > 0:
        break
    print("Chưa đúng, nhập lại")
print("Bạn nhập", s)
```

Với đầu vào (ba dòng):

```input
abc
-5
12
```

Kết quả:

```text
Nhập số dương: Chưa đúng, nhập lại
Nhập số dương: Chưa đúng, nhập lại
Nhập số dương: Bạn nhập 12
```

## 6. Hàm

**Hàm** là một khối lệnh có tên, dùng lại được. Định nghĩa bằng `def`, trả giá trị bằng `return`.

```python
def chao(ten):
    print("Xin chào,", ten)

def binh_phuong(x):
    return x * x

chao("Lan")
print(binh_phuong(9))
kq = binh_phuong(4) + binh_phuong(3)
print(kq)
```

Kết quả:

```text
Xin chào, Lan
81
25
```

- **Tham số** là tên trong ngoặc ở chỗ định nghĩa; **đối số** là giá trị truyền khi gọi.
- Hàm không có `return` (hoặc `return` trống) trả về `None`.
- Hàm phải được định nghĩa **trước** khi bị gọi (về thứ tự chạy).

### Tham số mặc định và đặt tên

```python
def luong(co_ban, thuong=0, phat=0):
    return co_ban + thuong - phat

print(luong(10))
print(luong(10, 2))
print(luong(10, phat=3))
print(luong(phat=1, co_ban=5))
```

Kết quả:

```text
10
12
7
4
```

### Trả về nhiều giá trị

```python
def chia(a, b):
    return a // b, a % b

thuong, du = chia(17, 5)
print(thuong, du)
```

Kết quả:

```text
3 2
```

Thực chất hàm trả về một bộ (tuple) và dòng gán "tháo" nó ra (chương 4).

### Phạm vi biến

Biến tạo trong hàm là **cục bộ**: ra khỏi hàm là mất. Biến ngoài hàm đọc được trong hàm, nhưng muốn **sửa** biến ngoài phải khai báo `global`.

```python
dem = 0

def tang():
    global dem
    dem += 1

def cuc_bo():
    x = 99
    return x

tang(); tang()
print(dem)
print(cuc_bo())
```

Kết quả:

```text
2
99
```

Cố gắng hạn chế `global`; nên truyền giá trị vào và `return` kết quả ra.

### Đệ quy

Hàm gọi chính nó. Luôn cần một **điều kiện dừng**.

```python
def giai_thua(n):
    if n <= 1:
        return 1
    return n * giai_thua(n - 1)

print(giai_thua(5))
print(giai_thua(20))
```

Kết quả:

```text
120
2432902008176640000
```

### Tham số không định số lượng, lambda

```python
def tong(*so):
    return sum(so)

print(tong(1, 2, 3, 4))

nhan_doi = lambda x: x * 2
print(nhan_doi(21))
print(sorted(["cam", "an", "bưởi"], key=len))
```

Kết quả:

```text
10
42
['an', 'cam', 'bưởi']
```

`*so` gom mọi đối số thừa thành một bộ. `lambda` là hàm nhỏ một biểu thức, hay dùng làm `key`.

## Lỗi thường gặp

| Triệu chứng | Nguyên nhân |
|---|---|
| `IndentationError: expected an indented block` | Sau `:` quên thụt lề. |
| `UnboundLocalError` | Gán biến cùng tên với biến ngoài trong hàm mà chưa `global`. |
| `TypeError: ... missing 1 required positional argument` | Gọi hàm thiếu đối số. |
| Hàm in ra `None` | Dùng `print` trong hàm nhưng lại `print(ham())`, hoặc quên `return`. |
| `RecursionError` | Đệ quy không có điều kiện dừng (giới hạn mặc định khoảng 1000 tầng). |

## Bài tập

1. In bảng cửu chương của số người dùng nhập.
2. Viết hàm `la_nguyen_to(n)` trả `True/False`, rồi in các số nguyên tố nhỏ hơn 50.
3. Trò chơi đoán số: máy chọn số cố định 7, người chơi đoán đến khi đúng, báo "cao/thấp".
4. Viết hàm `so_lon_nhat(a, b, c)` không dùng `max`.
5. Viết hàm đệ quy `fib(n)` và in 10 số Fibonacci đầu.

### Gợi ý đáp án

1. `for i in range(1, 11): print(f"{n} x {i} = {n*i}")`.
2. Dùng vòng `for d in range(2, n)` kiểm `n % d == 0`; `n < 2` là không nguyên tố.
3. `while True:` với `if doan == 7: break`.
4. So sánh lần lượt bằng `if`.
5. `fib(0)=0`, `fib(1)=1`, còn lại `fib(n-1)+fib(n-2)`.

## Tóm tắt

- Khối lệnh = thụt lề sau dấu `:`.
- `if/elif/else`, `for ... in range(...)`, `while`, `break`, `continue`.
- `def ten(tham_so): ... return`, tham số mặc định, đối số đặt tên, `*args`, `lambda`.
- Biến trong hàm là cục bộ; dùng `global` khi thật cần.

Chương sau: Cấu trúc dữ liệu (list, tuple, dict, set).
