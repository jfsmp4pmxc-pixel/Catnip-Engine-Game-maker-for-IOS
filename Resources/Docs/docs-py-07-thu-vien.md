# Python: thư viện chuẩn

Python nổi tiếng với câu "pin kèm theo": cài Python là có sẵn **thư viện chuẩn** với hàng trăm module hữu ích. Dùng bằng `import`. Mọi ví dụ trong chương này chạy được trong Catnip.

> **Về thư viện bên ngoài (numpy, Pillow, pygame...)**: bản Python trong Catnip hiện chỉ có thư viện chuẩn, chưa có `pip` và `site-packages`. `import numpy` sẽ báo `ModuleNotFoundError`. Phần đồ hoạ (pygame) nằm trong kế hoạch. Đừng lo: thư viện chuẩn đủ để viết rất nhiều chương trình hữu ích.

## 1. `math`: toán học

```python
import math

print(math.sqrt(16))
print(math.pi)
print(math.floor(3.7), math.ceil(3.2))
print(math.gcd(12, 18))
print(round(math.sin(math.radians(30)), 3))
print(math.factorial(10))
print(math.hypot(3, 4))
```

Kết quả:

```text
4.0
3.141592653589793
3 4
6
0.5
3628800
5.0
```

Một số hàm thường dùng: `sqrt`, `pow`, `log`, `log10`, `exp`, `sin/cos/tan` (góc tính bằng radian), `floor`, `ceil`, `fabs`, `isclose` (so sánh số thực có sai số).

Hàm dựng sẵn không cần import: `abs`, `round`, `min`, `max`, `sum`, `divmod`, `pow`.

```python
import math
print(abs(-5), round(2.675, 2), min(3, 1, 2), max([4, 9, 2]))
print(divmod(17, 5), pow(2, 5))
print(math.isclose(0.1 + 0.2, 0.3))
```

Kết quả:

```text
5 2.67 1 9
(3, 2) 32
True
```

(`round(2.675, 2)` ra `2.67` vì 2.675 không biểu diễn chính xác bằng nhị phân, như đã nói ở chương 2.)

## 2. `random`: ngẫu nhiên

```python
import random

random.seed(42)
print(random.randint(1, 6))
print(random.randint(1, 6))
ds = ["a", "b", "c", "d"]
print(random.choice(ds))
random.shuffle(ds)
print(sorted(ds))
print(0 <= random.random() < 1)
```

Kết quả:

```text
6
1
a
['a', 'b', 'c', 'd']
True
```

`random.seed(n)` đặt "hạt giống" để dãy số lặp lại giống hệt (tiện kiểm thử). Bỏ dòng này thì mỗi lần chạy mỗi khác. `randint(a, b)` gồm cả hai đầu; `choice` chọn một; `shuffle` xáo trộn tại chỗ; `sample(ds, k)` chọn `k` phần tử không trùng; `uniform(a, b)` số thực.

## 3. `datetime`: ngày giờ

```python
from datetime import date, datetime, timedelta

d = date(2026, 12, 25)
print(d)
print(d.year, d.month, d.day)
print(d.strftime("%d/%m/%Y"))
print((d - date(2026, 12, 1)).days)
print(d + timedelta(days=10))
print(d.weekday())
print(datetime(2026, 1, 2, 15, 30).strftime("%H:%M ngày %d-%m"))
print(date.fromisoformat("2027-03-08"))
```

Kết quả:

```text
2026-12-25
2026 12 25
25/12/2026
24
2027-01-04
4
15:30 ngày 02-01
2027-03-08
```

`weekday()`: thứ Hai là 0 … Chủ nhật là 6 (25/12/2026 là thứ Sáu → 4). Lấy thời điểm hiện tại: `datetime.now()` và `date.today()`.

Mã định dạng hay dùng trong `strftime`: `%Y` năm, `%m` tháng, `%d` ngày, `%H` giờ, `%M` phút, `%S` giây.

## 4. `collections`: thêm cấu trúc dữ liệu

```python
from collections import Counter, defaultdict, deque

dem = Counter("mèo và chó và mèo".split())
print(dem)
print(dem.most_common(1))

nhom = defaultdict(list)
for ten, lop in [("An", "9A"), ("Bình", "9B"), ("Chi", "9A")]:
    nhom[lop].append(ten)
print(dict(nhom))

hang = deque([1, 2, 3])
hang.append(4)
print(hang.popleft(), list(hang))
```

Kết quả:

```text
Counter({'mèo': 2, 'và': 2, 'chó': 1})
[('mèo', 2)]
{'9A': ['An', 'Chi'], '9B': ['Bình']}
1 [2, 3, 4]
```

- `Counter` đếm số lần xuất hiện.
- `defaultdict(list)`: tự tạo list rỗng cho khoá chưa có.
- `deque`: hàng đợi thêm/bớt hai đầu nhanh.

## 5. `itertools` và `functools`

```python
from itertools import permutations, combinations, product, islice
from functools import reduce

print(list(permutations([1, 2, 3], 2)))
print(list(combinations("abc", 2)))
print(list(product([0, 1], repeat=2)))
print(reduce(lambda a, b: a * b, range(1, 6)))
print(list(islice((x * x for x in range(100)), 5)))
```

Kết quả:

```text
[(1, 2), (1, 3), (2, 1), (2, 3), (3, 1), (3, 2)]
[('a', 'b'), ('a', 'c'), ('b', 'c')]
[(0, 0), (0, 1), (1, 0), (1, 1)]
120
[0, 1, 4, 9, 16]
```

## 6. `re`: biểu thức chính quy

Tìm và thay mẫu chữ phức tạp.

```python
import re

s = "Liên hệ: 0901234567 hoặc 0987654321, email an@mail.com"
print(re.findall(r"\d{10}", s))
print(re.search(r"\w+@\w+\.com", s).group())
print(re.sub(r"\d", "#", "mã 123"))
print(bool(re.fullmatch(r"[A-Z]\d{3}", "B042")))
```

Kết quả:

```text
['0901234567', '0987654321']
an@mail.com
mã ###
True
```

Ký hiệu hay dùng: `\d` chữ số, `\w` chữ/số/gạch dưới, `\s` khoảng trắng, `.` ký tự bất kỳ, `*` `+` `?` lặp, `{n}` đúng n lần, `[abc]` một trong các ký tự, `^` `$` đầu/cuối. Đặt chuỗi mẫu dạng `r"..."` (chuỗi thô) để không phải gấp đôi dấu `\`.

## 7. `time`: đo thời gian và dừng

```python
import time

t0 = time.perf_counter()
time.sleep(0.1)
print(time.perf_counter() - t0 >= 0.1)
```

Kết quả:

```text
True
```

`time.sleep(giây)` tạm dừng; `perf_counter()` đo khoảng thời gian rất chính xác.

## 8. `sys` và `os`: hệ thống

```python
import os
import sys

print(sys.version_info[:2] >= (3, 8))
print(os.path.basename("/a/b/c.txt"))
print(os.path.splitext("anh.png"))
print(os.getcwd() != "")
```

Kết quả:

```text
True
c.txt
('anh', '.png')
True
```

`sys.argv` là danh sách đối số dòng lệnh (trong Catnip chỉ có tên file). `sys.exit()` thoát chương trình. Với đường dẫn, `pathlib` (chương 6) tiện hơn `os.path`.

## 9. Một chương trình hoàn chỉnh: sổ chi tiêu

Gom lại kiến thức: hàm, dict, file JSON, bắt lỗi, `datetime`.

```python
import json
from datetime import date
from pathlib import Path

FILE = Path("chi_tieu.json")

def doc():
    try:
        return json.loads(FILE.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return []

def ghi(ds):
    FILE.write_text(json.dumps(ds, ensure_ascii=False, indent=1), encoding="utf-8")

def them(ds, mo_ta, so_tien):
    ds.append({"ngay": date(2026, 12, 3).isoformat(), "mo_ta": mo_ta, "tien": so_tien})

ds = doc()
them(ds, "cà phê", 35000)
them(ds, "sách", 120000)
ghi(ds)

ds = doc()
tong = sum(m["tien"] for m in ds)
for m in ds:
    print(f'{m["ngay"]}  {m["mo_ta"]:<8} {m["tien"]:>8,}')
print("Tổng:", f"{tong:,}")
```

Kết quả:

```text
2026-12-03  cà phê     35,000
2026-12-03  sách      120,000
Tổng: 155,000
```

Mỗi lần chạy lại, dữ liệu cũ được đọc từ `chi_tieu.json` rồi thêm vào. (Ở ví dụ này ngày được cố định để kết quả ổn định; thực tế dùng `date.today()`.) Định dạng `:,` thêm dấu phân cách hàng nghìn.

## Lỗi thường gặp

| Triệu chứng | Nguyên nhân |
|---|---|
| `ModuleNotFoundError: No module named 'numpy'` | Chưa có thư viện bên ngoài trong Catnip. |
| Đặt tên file trùng module chuẩn (`random.py`, `math.py`) | File của bạn che mất module chuẩn: đổi tên. |
| `re` không khớp | Quên chuỗi thô `r"..."`, hoặc nhầm `match` (chỉ khớp ở đầu) với `search`. |

## Bài tập

1. Viết chương trình tính số ngày từ hôm nay đến Tết (một ngày cố định bạn chọn).
2. Mô phỏng tung xúc xắc 1000 lần với `random`, dùng `Counter` thống kê mỗi mặt.
3. Dùng `re.findall` để lấy mọi số trong một câu và in tổng.
4. Thêm chức năng xoá khoản chi và thống kê theo tháng cho sổ chi tiêu.

### Gợi ý đáp án

1. `(date(2027, 2, 6) - date.today()).days`.
2. `Counter(random.randint(1, 6) for _ in range(1000))`.
3. `sum(int(x) for x in re.findall(r"\d+", cau))`.
4. Lọc list bằng comprehension; nhóm tháng bằng `defaultdict(int)`.

## Tóm tắt

- Thư viện chuẩn có sẵn: `math`, `random`, `datetime`, `collections`, `itertools`, `re`, `time`, `json`, `pathlib`...
- Thư viện bên ngoài (numpy, Pillow) chưa có trong Catnip.
- Kết hợp hàm, dict, file, lỗi để viết chương trình hoàn chỉnh.

Chúc mừng: bạn đã đi hết giáo trình Python cơ bản. Hãy thử viết một chương trình nhỏ của riêng mình!
