# Python: file và xử lý lỗi

## 1. Đọc và ghi file

Mở file bằng `open(tên, chế_độ, encoding="utf-8")`. Tên tương đối được tìm trong **thư mục dự án** (thư mục làm việc của chương trình). Luôn dùng `with`: file tự đóng khi hết khối, kể cả khi có lỗi. Nên luôn ghi rõ `encoding="utf-8"` để chữ tiếng Việt không bị hỏng.

| Chế độ | Ý nghĩa |
|---|---|
| `"r"` | đọc (mặc định); file phải có sẵn |
| `"w"` | ghi, **xoá nội dung cũ** (tạo mới nếu chưa có) |
| `"a"` | ghi nối vào cuối |

```python
with open("ghi_chu.txt", "w", encoding="utf-8") as f:
    f.write("Dòng một\n")
    f.write("Dòng hai\n")
    print("Dòng ba", file=f)

with open("ghi_chu.txt", encoding="utf-8") as f:
    noi_dung = f.read()
print(noi_dung)
print(len(noi_dung))
```

Kết quả:

```text
Dòng một
Dòng hai
Dòng ba

26
```

`print(noi_dung)` thêm một dòng trống vì nội dung đã kết thúc bằng `\n`. Đọc từng dòng:

```python
with open("ghi_chu.txt", encoding="utf-8") as f:
    for dong in f:
        print(dong.strip())

with open("ghi_chu.txt", encoding="utf-8") as f:
    ds = f.readlines()
print(len(ds), ds[0])
```

Kết quả:

```text
Dòng một
Dòng hai
Dòng ba
3 Dòng một

```

Duyệt `for dong in f` đọc từng dòng, tiết kiệm bộ nhớ với file lớn. Mỗi dòng còn ký tự `\n` ở cuối nên hay dùng `.strip()`.

Mở rộng file (nối thêm):

```python
with open("log.txt", "w", encoding="utf-8") as f:
    f.write("bắt đầu\n")
with open("log.txt", "a", encoding="utf-8") as f:
    f.write("thêm một dòng\n")
print(open("log.txt", encoding="utf-8").read())
```

Kết quả:

```text
bắt đầu
thêm một dòng

```

## 2. Đường dẫn và thư mục với `pathlib`

```python
from pathlib import Path

Path("du_lieu").mkdir(exist_ok=True)
p = Path("du_lieu") / "a.txt"
p.write_text("xin chào", encoding="utf-8")
print(p.exists(), p.suffix, p.stem)
print(p.read_text(encoding="utf-8"))
print([x.name for x in Path("du_lieu").iterdir()])
p.unlink()
```

Kết quả:

```text
True .txt a
xin chào
['a.txt']
```

`/` ghép đường dẫn, đúng trên mọi hệ điều hành. Các thao tác thường dùng: `exists()`, `is_file()`, `is_dir()`, `mkdir()`, `iterdir()`, `unlink()` (xoá file), `read_text()`, `write_text()`.

## 3. Lưu dữ liệu có cấu trúc: JSON

JSON là định dạng văn bản phổ biến để lưu list/dict.

```python
import json

du_lieu = {"ten": "Lan", "diem": [8, 9.5], "dat": True}
with open("hs.json", "w", encoding="utf-8") as f:
    json.dump(du_lieu, f, ensure_ascii=False, indent=2)

with open("hs.json", encoding="utf-8") as f:
    doc = json.load(f)
print(doc["ten"], doc["diem"])
print(json.dumps({"a": 1}))
```

Kết quả:

```text
Lan [8, 9.5]
{"a": 1}
```

`ensure_ascii=False` giữ nguyên chữ tiếng Việt trong file; `indent` cho file dễ đọc.

## 4. Lỗi và ngoại lệ

Khi có chuyện bất thường lúc chạy, Python **ném ngoại lệ** (exception) và dừng chương trình, trừ khi bạn bắt nó bằng `try/except`.

```python
try:
    so = int("abc")
    print("không tới đây")
except ValueError:
    print("Không phải số!")
print("chương trình vẫn chạy")
```

Kết quả:

```text
Không phải số!
chương trình vẫn chạy
```

Cấu trúc đầy đủ:

```python
def chia(a, b):
    try:
        kq = a / b
    except ZeroDivisionError:
        print("Không chia cho 0")
        return None
    except TypeError as e:
        print("Sai kiểu:", e)
        return None
    else:
        print("chia được")
        return kq
    finally:
        print("xong")

print(chia(6, 3))
print(chia(1, 0))
print(chia("a", 2))
```

Kết quả:

```text
chia được
xong
2.0
Không chia cho 0
xong
None
Sai kiểu: unsupported operand type(s) for /: 'str' and 'int'
xong
None
```

- `except Loại:` chỉ bắt loại lỗi đó; `as e` lấy thông tin lỗi.
- `else:` chạy khi **không** có lỗi; `finally:` **luôn** chạy (hay dùng để dọn dẹp).
- Chỉ bắt đúng loại lỗi bạn dự tính; tránh `except:` trống vì nó nuốt cả những lỗi bạn không ngờ.

### Một số ngoại lệ hay gặp

| Ngoại lệ | Khi nào |
|---|---|
| `ValueError` | giá trị sai: `int("abc")` |
| `TypeError` | kiểu sai: `"a" + 1` |
| `ZeroDivisionError` | chia cho 0 |
| `IndexError` | chỉ số ngoài phạm vi list |
| `KeyError` | khoá không có trong dict |
| `FileNotFoundError` | mở file không tồn tại |
| `NameError` | dùng tên chưa có |

### Tự ném lỗi bằng `raise`

```python
def dat_tuoi(t):
    if t < 0:
        raise ValueError("tuổi không âm")
    return t

try:
    dat_tuoi(-1)
except ValueError as e:
    print("Lỗi:", e)
```

Kết quả:

```text
Lỗi: tuổi không âm
```

### Nhập số an toàn

```python
def nhap_so(loi_nhac):
    while True:
        try:
            return int(input(loi_nhac))
        except ValueError:
            print("Hãy nhập số nguyên.")

n = nhap_so("n = ")
print(n * 2)
```

Với đầu vào (hai dòng):

```input
x
21
```

Kết quả:

```text
n = Hãy nhập số nguyên.
n = 42
```

### Mở file có thể không tồn tại

```python
try:
    with open("khong_co.txt", encoding="utf-8") as f:
        print(f.read())
except FileNotFoundError:
    print("Chưa có file, bỏ qua")
```

Kết quả:

```text
Chưa có file, bỏ qua
```

## 5. Đọc thông báo lỗi (traceback)

Khi lỗi không được bắt, Python in **traceback**: danh sách các lời gọi dẫn tới lỗi, và dòng cuối là loại lỗi cùng lý do.

```text
Traceback (most recent call last):
  File "main.py", line 6, in <module>
    print(chia(1, 0))
  File "main.py", line 2, in chia
    return a / b
ZeroDivisionError: division by zero
```

Cách đọc: đọc **dòng cuối** trước để biết lỗi gì, rồi nhìn dòng `File ..., line N` ngay trên nó để biết lỗi ở dòng nào của file bạn.

## Lỗi thường gặp

| Triệu chứng | Nguyên nhân |
|---|---|
| Chữ tiếng Việt thành ký tự lạ | Quên `encoding="utf-8"`. |
| Mất hết dữ liệu cũ của file | Mở bằng `"w"` thay vì `"a"`. |
| `FileNotFoundError` | Sai tên file, hoặc file nằm thư mục khác. Tên tương đối tính từ thư mục dự án. |
| `json.decoder.JSONDecodeError` | File JSON hỏng/trống. |

## Bài tập

1. Chương trình ghi chú: mỗi lần chạy hỏi một dòng và ghi nối vào `nhat_ky.txt`, rồi in toàn bộ file.
2. Đếm số dòng và số từ của một file văn bản.
3. Lưu danh bạ (dict) vào JSON; lần chạy sau đọc lại, nếu chưa có file thì bắt đầu rỗng.
4. Viết hàm `nhap_so_duong()` lặp đến khi người dùng nhập số nguyên dương.

### Gợi ý đáp án

1. Mở `"a"` để ghi, rồi mở `"r"` để đọc lại.
2. `len(noi_dung.splitlines())` và `len(noi_dung.split())`.
3. `try: json.load(...) except FileNotFoundError: ds = {}`.
4. Gộp `try/except ValueError` với điều kiện `> 0`.

## Tóm tắt

- Dùng `with open(..., encoding="utf-8")`; `r/w/a`; `pathlib.Path` cho đường dẫn; `json` cho dữ liệu cấu trúc.
- `try / except / else / finally`; `raise` để tự báo lỗi.
- Đọc traceback từ dòng cuối lên.

Chương sau: Thư viện chuẩn.
