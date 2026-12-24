# 5. Class, switch, kiểu dữ liệu

Chương này giới thiệu những phần mới của 2oLang: **class**, **switch** và **kiểu dữ liệu** có khai báo. Mọi ví dụ đã được biên dịch và chạy thử.

## Class và new

`class` gom trường (biến) và phương thức (hàm). Khối `public { }` / `private { }` / `protected { }` chia quyền truy cập. `Tên new()` tạo đối tượng, đặt vào biến kiểu `obj`.

```2o
class Nguoi {
    public {
        string ten = "Jack";
        int tuoi = 20;
    }
    private {
        string bi_mat = "bi mat";
    }
    public define int SinhNhat() {
        tuoi = tuoi + 1;
        return tuoi;
    }
    public define void DatTen(string t) {
        ten = t;
    }
    public define string TietLo() {
        return bi_mat;
    }
}

entry {
    obj a = Nguoi new();
    obj b = Nguoi new();
    msg a.SinhNhat();
    msg "\n";
    b.DatTen("Mike");
    msg a.ten + " " + b.ten + "\n";
    msg a.TietLo() + "\n";
}
```

Kết quả:

```text
21
Jack Mike
bi mat
```

- `private` chỉ dùng được bên trong chính class; phải đọc qua phương thức như `TietLo()`.
- `protected` giống private nhưng nhóm con (`group`) trong class cũng dùng được.
- Trong phương thức, `this` là đối tượng hiện tại; trường của class dùng được không cần `this.`.
- `group Ten { ... }` trong class gom các phương thức thành nhóm lồng nhau, gọi bằng `obj.Nhom.ham()`.

## Kiểu dữ liệu, global, switch

Kiểu có sẵn: `int`, `short`, `char`, `long`, `float`, `double`, `bool`, `string`, `void`. Biến khai báo kiểu thì được kiểm tra khoảng giá trị khi gán. Hàm có thể ghi kiểu trả về (`define int nhan(...)`); cách viết cũ không kiểu vẫn dùng được. `switch` cho phép nhiều giá trị trong một `case` và có `default`; `continue` / `break` dùng được bên trong.

```2o
global {
    short s = 100;
    long big = 1000000000;
    bool ok = true;
}

define void in(string str) { msg str + "\n"; }
define int nhan(int a, int b) { return a * b; }

entry {
    s = s + 100;
    ok = 3 > 4;
    msg nhan(6, 7);
    msg " ";
    msg s;
    msg " ";
    msg ok;
    msg "\n";
    i = 0;
    while (i < 5) {
        i = i + 1;
        switch (i) {
            case 1, 2 { msg "thap "; }
            case 3 { continue; }
            default { msg "khac "; }
        }
    }
    in("xong");
}
```

Kết quả:

```text
42 200 false
thap thap khac khac xong
```

## Hàm tiện ích mới

- `delay_us / delay_ms / delay_s / delay_min / delay_h(n)`: ngủ.
- `time_us / time_ms / time_s()`: thời gian hiện tại.
- `alloc / free / peek / poke`: cấp phát và đọc ghi bộ nhớ thô (dùng cẩn thận).
- `system.file.read / write / append / exists / delete / size`: thao tác file (dùng đường dẫn đầy đủ).
