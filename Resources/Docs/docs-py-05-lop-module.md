# Python: lớp, đối tượng và module

## 1. Lớp và đối tượng

**Lớp** (class) là bản thiết kế; **đối tượng** (object) là một thực thể tạo từ bản thiết kế đó. Mỗi đối tượng gói **dữ liệu** (thuộc tính) và **hành động** (phương thức) đi cùng nhau.

```python
class Meo:
    def __init__(self, ten, tuoi):
        self.ten = ten
        self.tuoi = tuoi

    def keu(self):
        print(f"{self.ten} kêu: meo!")

    def sinh_nhat(self):
        self.tuoi += 1

tom = Meo("Tom", 2)
mimi = Meo("Mimi", 5)
tom.keu()
tom.sinh_nhat()
print(tom.tuoi, mimi.tuoi)
```

Kết quả:

```text
Tom kêu: meo!
3 5
```

- `__init__` là **hàm khởi tạo**, tự chạy khi gọi `Meo(...)`.
- `self` là chính đối tượng đang xét; luôn là tham số đầu tiên của phương thức.
- `self.ten = ten` tạo thuộc tính riêng cho từng đối tượng.

### In đẹp: `__str__`

```python
class Diem:
    def __init__(self, x, y):
        self.x = x
        self.y = y

    def __str__(self):
        return f"({self.x}, {self.y})"

    def __add__(self, other):
        return Diem(self.x + other.x, self.y + other.y)

p = Diem(1, 2) + Diem(3, 4)
print(p)
```

Kết quả:

```text
(4, 6)
```

Các phương thức có dạng `__ten__` gọi là phương thức "đặc biệt": `__str__` cho `print`, `__add__` cho phép `+`, `__len__` cho `len()`, `__eq__` cho `==`...

### Thuộc tính của lớp

Thuộc tính đặt ngoài `__init__` thuộc về cả lớp, dùng chung:

```python
class Dem:
    so_luong = 0

    def __init__(self):
        Dem.so_luong += 1

Dem(); Dem(); Dem()
print(Dem.so_luong)
```

Kết quả:

```text
3
```

## 2. Kế thừa

Lớp con **kế thừa** mọi thứ của lớp cha, rồi thêm hoặc **ghi đè** theo ý mình.

```python
class DongVat:
    def __init__(self, ten):
        self.ten = ten

    def keu(self):
        print("...")

class Cho(DongVat):
    def keu(self):
        print(f"{self.ten}: gâu gâu")

class Meo(DongVat):
    def __init__(self, ten, mau):
        super().__init__(ten)
        self.mau = mau

    def keu(self):
        print(f"{self.ten} ({self.mau}): meo")

for con in [Cho("Lu"), Meo("Tom", "xám"), DongVat("Lạ")]:
    con.keu()
```

Kết quả:

```text
Lu: gâu gâu
Tom (xám): meo
...
```

`super()` gọi phương thức của lớp cha. Vòng `for` cuối gọi cùng tên `keu()` trên các loại khác nhau và mỗi loại làm theo cách của nó: gọi là **đa hình**.

## 3. Dataclass cho lớp chủ yếu chứa dữ liệu

```python
from dataclasses import dataclass

@dataclass
class SanPham:
    ten: str
    gia: int
    so_luong: int = 1

sp = SanPham("bút", 5000, 3)
print(sp)
print(sp.gia * sp.so_luong)
```

Kết quả:

```text
SanPham(ten='bút', gia=5000, so_luong=3)
15000
```

Python tự sinh `__init__`, `__repr__` và so sánh `==`.

## 4. Module: chia chương trình ra nhiều file

Mỗi file `.py` là một **module**. Chia chương trình thành nhiều file giúp mã gọn, dễ tìm. Trong dự án Catnip, đặt các file `.py` cùng thư mục với `main.py`.

Giả sử có hai file:

`toan.py`:

```python
PI = 3.14159

def dien_tich_tron(r):
    return PI * r * r

def chan(n):
    return n % 2 == 0
```

`main.py`:

```python
import toan

print(toan.dien_tich_tron(2))
print(toan.chan(7))
```

Cách `import` khác:

| Viết | Cách dùng |
|---|---|
| `import toan` | `toan.dien_tich_tron(2)` |
| `import toan as t` | `t.dien_tich_tron(2)` |
| `from toan import dien_tich_tron` | `dien_tich_tron(2)` |
| `from toan import *` | dùng mọi tên trực tiếp (hạn chế: dễ trùng tên) |

Khi một file được nạp lần đầu, Python chạy nó từ trên xuống. Mẫu `if __name__ == "__main__":` để file vừa dùng làm module, vừa chạy trực tiếp được:

```python
def chao():
    print("Xin chào")

if __name__ == "__main__":
    chao()
```

Kết quả:

```text
Xin chào
```

Khối dưới `if __name__ == "__main__":` chỉ chạy khi file này là file chính (bấm Chạy), không chạy khi nó bị `import`.

### Gói (package)

Một thư mục chứa các module và một file `__init__.py` là một **gói**: `import tro_choi.nhan_vat`. Với chương trình nhỏ thì vài file `.py` ngang hàng là đủ.

## Lỗi thường gặp

| Triệu chứng | Nguyên nhân |
|---|---|
| `ModuleNotFoundError: No module named 'toan'` | File `toan.py` không nằm cùng thư mục `main.py`, hoặc gõ sai tên. |
| `TypeError: __init__() missing ... argument` | Tạo đối tượng thiếu đối số. |
| `AttributeError: 'Meo' object has no attribute 'x'` | Truy cập thuộc tính chưa tạo (quên `self.`). |
| Quên `self` ở phương thức | `TypeError: ... takes 0 positional arguments but 1 was given`. |
| Hai module `import` lẫn nhau | Lỗi nạp vòng; tách phần dùng chung ra module thứ ba. |

## Bài tập

1. Viết lớp `HinhChuNhat` (dài, rộng) có phương thức `dien_tich()` và `chu_vi()`.
2. Viết lớp `TaiKhoan` có `nap(x)`, `rut(x)` (không cho rút quá số dư), và `__str__`.
3. Tạo lớp `HinhVuong` kế thừa `HinhChuNhat`.
4. Tách các hàm toán học ra file `toan.py`, import vào `main.py`.

### Gợi ý đáp án

1. `return self.dai * self.rong` và `2 * (self.dai + self.rong)`.
2. Trong `rut`, nếu `x > self.so_du` thì `print("không đủ")` rồi `return`.
3. `super().__init__(canh, canh)`.
4. `import toan` rồi `toan.ten_ham(...)`.

## Tóm tắt

- `class`, `__init__`, `self`, phương thức, thuộc tính; phương thức đặc biệt `__str__`, `__add__`...
- Kế thừa: `class Con(Cha)`, `super()`, ghi đè phương thức.
- `@dataclass` cho lớp chứa dữ liệu.
- Module = file `.py`, nạp bằng `import`; `if __name__ == "__main__":` cho mã chạy trực tiếp.

Chương sau: File và xử lý lỗi.
