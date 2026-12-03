# C2o: nhập dữ liệu, lệnh hệ thống và thư viện

## 1. Nhập một dòng

`ten = input;` đọc một dòng người dùng gõ (gõ vào ô nhập của terminal rồi Enter) và trả về chuỗi.

```2o
global {}
var {}
entry {
    msg "Tên bạn? ";
    ten = input;
    msg "Chào " + ten + "!\n";
}
```

Với đầu vào `Lan`:

```input
Lan
```

Kết quả:

```text
Tên bạn? Chào Lan!
```

(Dòng bạn gõ do terminal hiện, không phải chương trình in nên không nằm trong kết quả này.) Các cách viết tương đương: `input ten;`, `input = ten;`.

## 2. Nhận biết lệnh

`if (input "help")` đọc một dòng rồi so với chuỗi, ra `true` nếu giống.

Trong một chuỗi `if / else if / else` mà mọi điều kiện đều có dạng `input "..."`, cả chuỗi chỉ đọc **một** dòng rồi so lần lượt, nên rất hợp để làm menu lệnh:

```2o
global {}
var {}
entry {
    msg "> ";
    if (input "start") { msg "bắt đầu\n"; }
    else if (input "help") { msg "trợ giúp\n"; }
    else { msg "lệnh lạ\n"; }
}
```

Với đầu vào:

```input
help
```

Kết quả:

```text
> trợ giúp
```

Các lệnh `if` **rời nhau** thì mỗi cái đọc một dòng riêng; hãy chú ý khi viết.

## 3. So sánh số

`input` đứng trước phép so sánh thì đọc một dòng rồi so: `if (input > 10)`. Khi so với số, dòng nhập dạng số (`15`, `-3`, `2.5`) được so theo giá trị số; nếu không phải số thì phép so cho `false` (riêng `!=` cho `true`).

## 4. Đọc nhiều dòng tới hết dữ liệu

`input ten;` dùng được trong vòng lặp. Khi hết dữ liệu (Ctrl+D hoặc đóng luồng nhập), `ten` nhận `nil`:

```2o
global {}
var {}
entry {
    dem = 0;
    while () {
        input dong;
        if (dong == nil) { break; }
        dem = dem + 1;
        msg dem + ": " + dong + "\n";
    }
    msg "tổng " + dem + " dòng\n";
}
```

Với đầu vào:

```input
một
hai
ba
```

Kết quả:

```text
1: một
2: hai
3: ba
tổng 3 dòng
```

Lưu ý: `input ten;` với `ten` là biến luôn nghĩa là đọc **vào** `ten`. Muốn so với chuỗi thì viết `input "help"`.

> Trong Catnip, terminal chỉ nhập theo dòng; kiểu `if (input alt + f4)` (chờ một phím) cần terminal thật nên chưa dùng được.

## 5. Lệnh hệ thống `system.*`

Nhóm lệnh làm việc với console. Lệnh không tham số viết liền, không cần ngoặc.

| Lệnh | Tác dụng |
|---|---|
| `system.console.clear` | dọn màn hình |
| `system.console.save` / `load` | lưu / in lại nhật ký đầu ra |
| `system.console.size` | `[số dòng, số cột]`; `.y` là dòng, `.x` là cột |
| `system.cursor.pos` | vị trí con trỏ `[y, x]` (tính từ 1) |
| `system.cursor.move(y, x)` | đặt con trỏ |
| `system.cursor.hide` / `show` | ẩn / hiện con trỏ |

Ví dụ vẽ chữ giữa màn hình (chạy trong terminal của Catnip để thấy hiệu ứng):

```2o
system.console.clear
system.cursor.move(system.console.size.y / 2, 10)
msg "GIỮA MÀN HÌNH\n", cyan;
```

`save`/`load` làm việc trên **nhật ký** những gì `msg` đã in (tối đa 1 MB gần nhất). `system` là từ khoá, không đặt tên biến hay hàm là `system`.

## 6. Nạp file và thư viện

### `#import "file.2o"`

Nạp file `.2o` khác của dự án. Đường dẫn tính từ thư mục file đang import. File được import chỉ cần `var` và `define`; khối `entry` trong đó bị bỏ qua.

Thứ tự tìm biến khi gặp một tên: biến cục bộ/tham số, `var` của file đang chạy, `global`, rồi `var` của các file đã import. Hai file import cùng khai báo một tên thì báo lỗi "mơ hồ".

### `#import <Tên>`

Nạp thư viện chuẩn. Có sẵn `CioStyle` (hàm `printf(s)`):

```2o
#import <CioStyle>
global {}
var {}
entry {
    printf("xin chào\n");
    printf("lần hai\n");
}
```

Kết quả:

```text
xin chào
lần hai
```

Thư viện khác lấy từ kho `Twoo-Studio/2oLang_Objs`: vào **Cài đặt → C2o (.2o) → Cập nhật thư viện .2o**; file tải về lưu trong app và `#import <Tên>` tự tìm.

## 7. Cập nhật trình biên dịch (module)

Trình biên dịch C2o có sẵn trong app. Để cập nhật mà không cài lại app, dùng **Cài đặt → C2o (.2o) → Cập nhật trình biên dịch (module)**: app tải `libcatnip2o.dylib` mới (build bằng workflow "Build 2oLang module" của repo) và dùng nó thay bản nhúng. **Gỡ module** để quay về bản nhúng. Nếu iOS từ chối nạp dylib ngoài, app báo lý do và vẫn dùng bản nhúng.

## Bài tập

1. Viết chương trình hỏi tuổi và in "đủ tuổi" nếu ≥ 18 (dùng `ten = input;` rồi so sánh).
2. Làm menu 3 lệnh `start`, `help`, `quit` bằng chuỗi `if / else if`.
3. Đọc nhiều dòng và in tổng số dòng.
