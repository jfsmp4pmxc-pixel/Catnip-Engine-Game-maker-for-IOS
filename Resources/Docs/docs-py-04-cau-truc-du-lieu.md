# Python: cấu trúc dữ liệu

Bốn kiểu chứa dữ liệu dựng sẵn: **list** (danh sách), **tuple** (bộ), **dict** (từ điển), **set** (tập hợp).

## 1. List

List là dãy phần tử có thứ tự, **sửa được**, viết trong `[ ]`.

```python
mon = ["toán", "văn", "anh"]
print(mon)
print(mon[0], mon[-1])
mon.append("lý")
mon.insert(1, "sử")
print(mon)
mon.remove("văn")
print(mon.pop())
print(mon, len(mon))
mon[0] = "TOÁN"
print(mon)
```

Kết quả:

```text
['toán', 'văn', 'anh']
toán anh
['toán', 'sử', 'văn', 'anh', 'lý']
lý
['toán', 'sử', 'anh'] 3
['TOÁN', 'sử', 'anh']
```

| Thao tác | Ý nghĩa |
|---|---|
| `a.append(x)` | thêm cuối |
| `a.insert(i, x)` | chèn vào vị trí `i` |
| `a.remove(x)` | xoá phần tử đầu tiên bằng `x` |
| `a.pop()` / `a.pop(i)` | lấy ra (và xoá) phần tử cuối / thứ `i` |
| `a.extend(b)` | nối list `b` vào cuối |
| `a.sort()` | sắp xếp tại chỗ |
| `a.reverse()` | đảo ngược |
| `a.index(x)`, `a.count(x)` | vị trí đầu tiên, số lần xuất hiện |
| `x in a` | có chứa không |

Cắt lát giống chuỗi:

```python
so = [10, 20, 30, 40, 50]
print(so[1:4])
print(so[:2])
print(so[::2])
print(so[::-1])
print(sum(so), min(so), max(so))
```

Kết quả:

```text
[20, 30, 40]
[10, 20]
[10, 30, 50]
[50, 40, 30, 20, 10]
150 10 50
```

### Duyệt list

```python
ten = ["An", "Bình", "Chi"]
for t in ten:
    print(t)
for i, t in enumerate(ten, start=1):
    print(i, t)
for t, d in zip(ten, [8, 9, 7]):
    print(t, d)
```

Kết quả:

```text
An
Bình
Chi
1 An
2 Bình
3 Chi
An 8
Bình 9
Chi 7
```

### Sắp xếp

`sorted(a)` trả list mới; `a.sort()` sửa tại chỗ. Tuỳ chọn `reverse=True` và `key=hàm`.

```python
a = [5, 2, 9, 1]
print(sorted(a))
print(sorted(a, reverse=True))
print(a)
t = ["cam", "an", "bưởi"]
print(sorted(t, key=len))
```

Kết quả:

```text
[1, 2, 5, 9]
[9, 5, 2, 1]
[5, 2, 9, 1]
['an', 'cam', 'bưởi']
```

### List comprehension

Cách ngắn gọn để tạo list mới:

```python
print([x * x for x in range(1, 6)])
print([x for x in range(20) if x % 3 == 0])
print([c.upper() for c in "mèo"])
```

Kết quả:

```text
[1, 4, 9, 16, 25]
[0, 3, 6, 9, 12, 15, 18]
['M', 'È', 'O']
```

### Sao chép list: cẩn thận!

`b = a` **không** sao chép, mà hai tên cùng trỏ một list:

```python
a = [1, 2, 3]
b = a
b.append(4)
print(a)
c = a.copy()
c.append(5)
print(a, c)
```

Kết quả:

```text
[1, 2, 3, 4]
[1, 2, 3, 4] [1, 2, 3, 4, 5]
```

List lồng nhau (ma trận):

```python
luoi = [[1, 2, 3], [4, 5, 6]]
print(luoi[1][2])
for hang in luoi:
    print(hang)
```

Kết quả:

```text
6
[1, 2, 3]
[4, 5, 6]
```

Dòng đầu `6` là `luoi[1][2]` (hàng 1, cột 2); hai dòng sau là từng hàng.

## 2. Tuple

Giống list nhưng **bất biến** (không sửa được), viết trong `( )`. Hợp để biểu diễn tập giá trị cố định như toạ độ.

```python
diem = (3, 4)
x, y = diem
print(x, y, diem[0])
print(len(diem), diem + (5,))
mot = (7,)
print(type(mot), type((7)))
```

Kết quả:

```text
3 4 3
2 (3, 4, 5)
<class 'tuple'> <class 'int'>
```

Tuple một phần tử phải có dấu phẩy: `(7,)`.

## 3. Dict

Dict lưu cặp **khoá → giá trị**, tra cứu rất nhanh theo khoá. Viết trong `{ }`.

```python
hs = {"ten": "Lan", "tuoi": 15}
print(hs["ten"])
hs["lop"] = "9A"
hs["tuoi"] += 1
print(hs)
print(hs.get("diem"), hs.get("diem", 0))
del hs["lop"]
print("ten" in hs, len(hs))
```

Kết quả:

```text
Lan
{'ten': 'Lan', 'tuoi': 16, 'lop': '9A'}
None 0
True 2
```

Truy cập khoá không tồn tại bằng `[ ]` gây `KeyError`; dùng `.get(khoá, mặc_định)` để an toàn.

```python
gia = {"cam": 12, "táo": 8, "nho": 20}
for k in gia:
    print(k, gia[k])
for k, v in gia.items():
    print(f"{k}: {v}k")
print(list(gia.keys()))
print(list(gia.values()))
print({k: v * 2 for k, v in gia.items()})
```

Kết quả:

```text
cam 12
táo 8
nho 20
cam: 12k
táo: 8k
nho: 20k
['cam', 'táo', 'nho']
[12, 8, 20]
{'cam': 24, 'táo': 16, 'nho': 40}
```

Dict giữ nguyên thứ tự chèn. Khoá phải là kiểu bất biến (chuỗi, số, tuple).

Ví dụ đếm từ, mẫu rất hay gặp:

```python
cau = "mèo và chó và mèo"
dem = {}
for tu in cau.split():
    dem[tu] = dem.get(tu, 0) + 1
print(dem)
```

Kết quả:

```text
{'mèo': 2, 'và': 2, 'chó': 1}
```

## 4. Set

Set là tập hợp **không trùng, không thứ tự**. Viết `{ }` (set rỗng phải là `set()`).

```python
a = {1, 2, 3, 3, 2}
b = {3, 4}
print(len(a), 2 in a)
print(a | b)
print(a & b)
print(a - b)
print(sorted(set("banana")))
print(list(dict.fromkeys([3, 1, 3, 2, 1])))
```

Kết quả:

```text
3 True
{1, 2, 3, 4}
{3}
{1, 2}
['a', 'b', 'n']
[3, 1, 2]
```

`|` hợp, `&` giao, `-` hiệu. Thứ tự in của set không đảm bảo nên khi cần ổn định hãy `sorted(...)`. Dòng cuối là mẹo loại trùng nhưng giữ thứ tự.

## 5. Chọn kiểu nào?

| Cần | Dùng |
|---|---|
| dãy có thứ tự, hay thêm bớt | list |
| bộ cố định (toạ độ, cặp giá trị) | tuple |
| tra cứu theo tên/khoá | dict |
| loại trùng, kiểm tra "có không" nhanh | set |

## Lỗi thường gặp

| Triệu chứng | Nguyên nhân |
|---|---|
| `IndexError: list index out of range` | Chỉ số vượt phạm vi (chỉ số hợp lệ 0..len-1). |
| `KeyError: 'x'` | Tra khoá không có: dùng `.get`. |
| `TypeError: 'tuple' object does not support item assignment` | Sửa tuple. |
| Sửa list khi đang duyệt chính nó | Duyệt bản sao: `for x in a.copy():`. |

## Bài tập

1. Nhập một dãy số cách nhau dấu cách, in tổng, lớn nhất, nhỏ nhất, trung bình.
2. Loại phần tử trùng khỏi một list nhưng giữ thứ tự.
3. Đếm số lần mỗi chữ cái trong một câu, in theo thứ tự chữ cái.
4. Dùng dict làm danh bạ: thêm, tra, xoá một tên.
5. Dùng list comprehension tạo list bình phương các số chẵn từ 1 đến 20.

### Gợi ý đáp án

1. `so = [float(x) for x in input().split()]`.
2. `list(dict.fromkeys(a))`.
3. Dùng dict đếm như ví dụ, rồi `for k in sorted(dem):`.
4. `ds[ten] = sdt`, `ds.get(ten)`, `del ds[ten]`.
5. `[x*x for x in range(1, 21) if x % 2 == 0]`.

## Tóm tắt

- list `[ ]` sửa được; tuple `( )` bất biến; dict `{k: v}` tra theo khoá; set `{ }` không trùng.
- Cắt lát `a[i:j:bước]`, `enumerate`, `zip`, `sorted(key=...)`, comprehension.
- `b = a` chỉ tạo thêm tên; dùng `.copy()` để sao chép.

Chương sau: Lớp và module.
