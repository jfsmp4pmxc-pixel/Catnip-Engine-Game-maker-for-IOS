# C2o: rẽ nhánh, vòng lặp, hàm, drive và đối tượng

## 1. Rẽ nhánh `if`

```2o
global {}
var {
    db int hp = 50;
}
entry {
    if (hp > 75) { msg "ổn\n", green; }
    else if (hp > 1 and hp < 75) { msg "cẩn thận\n", yellow; }
    else { msg "thua\n", red; }
}
```

Kết quả:

```text
cẩn thận
```

Điều kiện luôn đặt trong ngoặc `( )`, thân trong `{ }`. Giá trị "đúng" là `true`, số khác 0 và chuỗi/giá trị khác `nil`; "sai" là `false`, `0` và `nil`.

## 2. Vòng lặp `while`

```2o
global {}
var {}
entry {
    i = 1;
    tong = 0;
    while (i <= 5) {
        tong = tong + i;
        i = i + 1;
    }
    msg "tổng 1..5 = " + tong + "\n";
}
```

Kết quả:

```text
tổng 1..5 = 15
```

Ba dạng:

| Viết | Ý nghĩa |
|---|---|
| `while (điều_kiện) { }` | lặp tới khi điều kiện sai |
| `while () { }` | lặp mãi, thoát bằng `break` |
| `while (true) { }` | lặp mãi, **không** dùng `break` (báo lỗi); thoát bằng `exit` hoặc `return` |

`break` thoát vòng lặp, `continue` nhảy sang lượt kế.

```2o
global {}
var {}
entry {
    i = 0;
    while () {
        i = i + 1;
        if (i % 2 == 0) { continue; }
        if (i > 7) { break; }
        msg i; msg " ";
    }
    msg "\n";
}
```

Kết quả:

```text
1 3 5 7 
```

## 3. Hàm

Hàm đặt ngoài `entry`, bằng `define`. Có thể ghi kiểu hàm và kiểu tham số, hoặc viết gọn không kiểu.

```2o
global {}
var {}

define int nhan(int a, int b) { return a * b; }
define void chao(string ten) { msg "Chào " + ten + "\n"; }
define binh_phuong(x) { return x * x; }

define giai_thua(n) {
    if (n <= 1) { return 1; }
    return n * giai_thua(n - 1);
}

entry {
    chao("Lan");
    msg nhan(6, 7); msg "\n";
    msg binh_phuong(9); msg "\n";
    msg giai_thua(10); msg "\n";
}
```

Kết quả:

```text
Chào Lan
42
81
3628800
```

- Kiểu hàm và kiểu tham số hiện chỉ là chú thích (được kiểm là kiểu hợp lệ); hàm `void` không được `return` giá trị.
- Hàm gọi được chính nó (**đệ quy**), như `giai_thua`.
- Biến tạo trong hàm là biến cục bộ, hết hàm là mất.

## 4. Drive (mảng)

`drive` là dãy giá trị, chỉ số **tính từ 1**.

```2o
global {}
var {
    db drive qua = "táo", "xoài", "cam";
}
entry {
    msg qua; msg "\n";
    drive(qua).add("chanh", 2);
    msg qua; msg "\n";
    drive(qua).rm("táo");
    msg qua; msg "\n";
    drive(qua).rm(1);
    msg qua; msg "\n";
    qua[1] = "nho";
    msg qua[1]; msg "\n";
    msg "số phần tử: " + element qua + "\n";
}
```

Kết quả:

```text
[táo, xoài, cam]
[táo, chanh, xoài, cam]
[chanh, xoài, cam]
[xoài, cam]
nho
số phần tử: 2
```

| Thao tác | Ý nghĩa |
|---|---|
| `drive(a).add(x)` | thêm vào cuối |
| `drive(a).add(x, k)` | thêm vào vị trí `k` |
| `drive(a).rm(giá_trị)` | xoá theo giá trị |
| `drive(a).rm(k)` | xoá phần tử số `k` |
| `a[k]` | đọc; `a[k] = x` để gán |
| `element a` | số phần tử |

Duyệt drive bằng `while`:

```2o
global {}
var {
    db drive diem = 8, 6, 9, 7;
}
entry {
    i = 1;
    tong = 0;
    while (i <= element diem) {
        tong = tong + diem[i];
        i = i + 1;
    }
    msg "tổng = " + tong + "\n";
}
```

Kết quả:

```text
tổng = 30
```

## 5. Class và đối tượng

**class** gồm trường (có kiểu) và phương thức; `public`/`private` áp cho cả hai. Tạo đối tượng bằng `obj ten = TenClass new();`.

```2o
class Nguoi {
    public {
        string ten = "Jack";
        int tuoi = 20;
    }
    public define int SinhNhat() {
        tuoi = tuoi + 1;
        return tuoi;
    }
    public define void DatTen(string t) {
        ten = t;
    }
    private {
        string bi_mat = "thích mèo";
    }
}

entry {
    obj a = Nguoi new();
    obj b = Nguoi new();
    a.SinhNhat();
    msg a.tuoi + " " + b.tuoi + "\n";
    b.DatTen("Mike");
    msg a.ten + " " + b.ten + "\n";
    msg a.bi_mat + "\n";
}
```

Kết quả:

```text
21 20
Jack Mike
thích mèo
```

Quy tắc:

- Trong phương thức dùng thẳng tên trường (`tuoi = tuoi + 1`).
- Trường `private` chỉ dùng được trong `entry` và trong phương thức của class; hàm thường đụng vào sẽ báo lỗi lúc biên dịch.
- Chỉ `entry` và phương thức của class được **sửa** trường.
- Gọi `SinhNhat();` không có đối tượng đứng trước thì gọi trên **mọi** đối tượng có phương thức đó.
- `new()` chưa nhận đối số, chưa có kế thừa.
- Có kiểu cũ `obj Ten { public {...} private {...} }`: một đối tượng duy nhất tạo sẵn, dùng như `Ten.truong`.

## Bài tập

1. In bảng cửu chương 7 bằng `while`.
2. Viết hàm `la_nguyen_to(n)` rồi in các số nguyên tố nhỏ hơn 50.
3. Viết class `Xe` có trường `toc_do` và phương thức `Tang()`; tạo hai xe và tăng tốc chỉ một xe.

Chương sau: nhập dữ liệu, `system.*`, `#import` và thư viện.
