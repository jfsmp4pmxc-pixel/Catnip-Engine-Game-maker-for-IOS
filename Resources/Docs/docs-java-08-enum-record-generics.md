# Chương 8: Enum, record và generics

Ba công cụ giúp mô hình hoá dữ liệu gọn và an toàn kiểu: **enum** (tập giá trị cố định), **record** (lớp dữ liệu bất biến ngắn gọn) và **generics** (code dùng chung cho nhiều kiểu mà vẫn kiểm tra kiểu lúc biên dịch).

## 8.1. Enum

`enum` định nghĩa kiểu có **tập hữu hạn giá trị có tên** (hằng số):

```java
enum Huong { LEN, XUONG, TRAI, PHAI }

public class Main {
    public static void main(String[] args) {
        Huong h = Huong.TRAI;
        System.out.println(h + " " + h.name() + " " + h.ordinal());
        System.out.println(Huong.valueOf("PHAI"));
        for (Huong x : Huong.values()) System.out.print(x + " ");
        System.out.println();
        System.out.println(h == Huong.TRAI);       // so sánh enum bằng == là đúng cách

        switch (h) {
            case LEN, XUONG -> System.out.println("dọc");
            case TRAI, PHAI -> System.out.println("ngang");
        }
    }
}
```

```text
TRAI TRAI 2
PHAI
LEN XUONG TRAI PHAI 
true
ngang
```

Enum an toàn hơn dùng số "ma thuật" (0, 1, 2...) hay chuỗi: không thể truyền giá trị sai, và `switch` kiểm tra đủ trường hợp.

### Enum có trường và phương thức

Mỗi hằng là một **đối tượng**; enum có thể có trường, constructor (ngầm `private`), phương thức, và cả phương thức trừu tượng riêng cho từng hằng:

```java
enum Hanh {
    MERCURY(3.303e+23, 2.4397e6),
    EARTH(5.976e+24, 6.37814e6);

    private final double khoiLuong, banKinh;

    Hanh(double khoiLuong, double banKinh) {
        this.khoiLuong = khoiLuong;
        this.banKinh = banKinh;
    }

    double trongLucBeMat() {
        return 6.67300E-11 * khoiLuong / (banKinh * banKinh);
    }
}

enum PhepTinh {
    CONG("+") { int ap(int a, int b) { return a + b; } },
    NHAN("*") { int ap(int a, int b) { return a * b; } };

    final String kyHieu;
    PhepTinh(String k) { kyHieu = k; }
    abstract int ap(int a, int b);
}

public class Main {
    public static void main(String[] args) {
        for (Hanh h : Hanh.values())
            System.out.printf("%s: %.2f%n", h, h.trongLucBeMat());
        for (PhepTinh p : PhepTinh.values())
            System.out.println("6 " + p.kyHieu + " 7 = " + p.ap(6, 7));
    }
}
```

```text
MERCURY: 3.70
EARTH: 9.80
6 + 7 = 13
6 * 7 = 42
```

`EnumMap` và `EnumSet` là collection tối ưu cho khoá enum (Chương 9). Enum cũng là cách viết **singleton** an toàn nhất và dùng làm "máy trạng thái" (trạng thái game: `MENU`, `DANG_CHOI`, `THUA`).

## 8.2. `record` (Java 16+)

`record` là lớp **dữ liệu bất biến** viết cực ngắn. Trình biên dịch tự sinh: trường `private final`, constructor, getter (tên trùng trường, **không có** tiền tố `get`), `equals`, `hashCode`, `toString`.

```java
record Diem(int x, int y) { }

public class Main {
    public static void main(String[] args) {
        Diem a = new Diem(3, 4);
        Diem b = new Diem(3, 4);
        System.out.println(a);                 // Diem[x=3, y=4]
        System.out.println(a.x() + a.y());     // getter là x(), y()
        System.out.println(a.equals(b) + " " + (a == b));
        System.out.println(a.hashCode() == b.hashCode());
    }
}
```

```text
Diem[x=3, y=4]
7
true false
true
```

Tuỳ biến: **constructor gọn** (compact) để kiểm tra, thêm phương thức, phương thức `static`; record không kế thừa lớp khác nhưng có thể `implements` interface:

```java
record PhanSo(int tu, int mau) implements Comparable<PhanSo> {
    PhanSo {                                         // constructor gọn: kiểm tra/chuẩn hoá
        if (mau == 0) throw new IllegalArgumentException("mẫu = 0");
        if (mau < 0) { tu = -tu; mau = -mau; }
        int g = ucln(Math.abs(tu), mau);
        if (g > 1) { tu /= g; mau /= g; }
    }

    static int ucln(int a, int b) { return b == 0 ? Math.max(a, 1) : ucln(b, a % b); }

    PhanSo cong(PhanSo o) { return new PhanSo(tu * o.mau + o.tu * mau, mau * o.mau); }
    double giaTri() { return (double) tu / mau; }

    @Override public int compareTo(PhanSo o) { return Long.compare((long) tu * o.mau, (long) o.tu * mau); }
    @Override public String toString() { return tu + "/" + mau; }
}

public class Main {
    public static void main(String[] args) {
        PhanSo a = new PhanSo(1, 2), b = new PhanSo(1, 3);
        System.out.println(a.cong(b));
        System.out.println(new PhanSo(6, -8));
        System.out.println(a.compareTo(b) > 0);
        System.out.println(a.giaTri());
    }
}
```

```text
5/6
-3/4
true
0.5
```

Dùng `record` cho: toạ độ, cặp giá trị, kết quả trả về nhiều giá trị, DTO, khoá của `Map`. Lưu ý: bất biến "nông" — nếu trường là `List` có thể sửa thì nội dung vẫn sửa được.

### Record pattern (Java 21)

Bóc tách trường của record ngay trong `instanceof`/`switch`:

```java
record Diem(int x, int y) { }
record Duong(Diem dau, Diem cuoi) { }

public class Main {
    static String mota(Object o) {
        return switch (o) {
            case Diem(int x, int y) when x == 0 && y == 0 -> "gốc toạ độ";
            case Diem(int x, int y) -> "điểm " + x + "," + y;
            case Duong(Diem(var x1, var y1), Diem(var x2, var y2)) ->
                "đường dài " + Math.hypot(x2 - x1, y2 - y1);
            default -> "không rõ";
        };
    }

    public static void main(String[] args) {
        System.out.println(mota(new Diem(0, 0)));
        System.out.println(mota(new Diem(2, 5)));
        System.out.println(mota(new Duong(new Diem(0, 0), new Diem(3, 4))));
    }
}
```

```text
gốc toạ độ
điểm 2,5
đường dài 5.0
```

## 8.3. Generics — vấn đề cần giải quyết

Trước generics (Java 4), collection chứa `Object` và phải ép kiểu — lỗi kiểu chỉ lộ lúc chạy:

```java
import java.util.*;

public class Main {
    public static void main(String[] args) {
        List thoCu = new ArrayList();          // kiểu thô (raw): ĐỪNG dùng
        thoCu.add("chuỗi");
        thoCu.add(42);
        try {
            String s = (String) thoCu.get(1);  // ép sai: chỉ lộ lúc chạy
        } catch (ClassCastException e) {
            System.out.println("lỗi lúc chạy");
        }

        List<String> moi = new ArrayList<>();  // generics: nói rõ kiểu
        moi.add("chuỗi");
        // moi.add(42);                        // lỗi biên dịch ngay
        String s = moi.get(0);                 // không cần ép kiểu
        System.out.println(s);
    }
}
```

```text
lỗi lúc chạy
chuỗi
```

`List<String>` đọc là "danh sách các `String`". Tham số kiểu trong `< >` cho phép trình biên dịch kiểm tra.

## 8.4. Lớp generic

Khai báo **tham số kiểu** `<T>` trên lớp:

```java
class Hop<T> {
    private T giaTri;

    Hop(T giaTri) { this.giaTri = giaTri; }
    T lay() { return giaTri; }
    void dat(T moi) { giaTri = moi; }
}

class Cap<A, B> {                       // nhiều tham số kiểu
    final A a; final B b;
    Cap(A a, B b) { this.a = a; this.b = b; }
    @Override public String toString() { return "(" + a + ", " + b + ")"; }
}

public class Main {
    public static void main(String[] args) {
        Hop<String> h = new Hop<>("quà");     // <> : tự suy kiểu (diamond)
        System.out.println(h.lay().toUpperCase());
        Hop<Integer> n = new Hop<>(7);
        n.dat(n.lay() + 1);
        System.out.println(n.lay());
        System.out.println(new Cap<>("Lan", 19));
    }
}
```

```text
QUÀ
8
(Lan, 19)
```

Quy ước tên: `T` (Type), `E` (Element), `K`/`V` (Key/Value), `R` (Result), `N` (Number). **Kiểu tham số phải là đối tượng**: `Hop<int>` sai, dùng `Hop<Integer>` (boxing tự động).

## 8.5. Phương thức generic và ràng buộc kiểu

```java
import java.util.*;

public class Main {
    static <T> void in(T[] mang) {                      // phương thức generic
        for (T x : mang) System.out.print(x + " ");
        System.out.println();
    }

    // T phải so sánh được: ràng buộc cận trên bằng "extends"
    static <T extends Comparable<T>> T lonNhat(List<T> ds) {
        T kq = ds.get(0);
        for (T x : ds) if (x.compareTo(kq) > 0) kq = x;
        return kq;
    }

    static <T extends Number> double tong(List<T> ds) {
        double t = 0;
        for (T x : ds) t += x.doubleValue();
        return t;
    }

    public static void main(String[] args) {
        in(new Integer[]{1, 2, 3});
        in(new String[]{"a", "b"});
        System.out.println(lonNhat(List.of(3, 9, 4)));
        System.out.println(lonNhat(List.of("cam", "xoài", "ổi")));
        System.out.println(tong(List.of(1, 2.5, 3L)));
    }
}
```

```text
1 2 3 
a b 
9
ổi
6.5
```

(`"ổi"` lớn nhất vì so sánh theo mã Unicode, `ổ` đứng sau `x`.) `<T extends Comparable<T>>`: `T` phải cài đặt `Comparable<T>` — nhờ đó gọi được `compareTo`. Trình biên dịch tự suy ra `T` từ đối số nên hiếm khi phải viết `Main.<Integer>in(...)`.

## 8.6. Ký tự đại diện (wildcard)

`List<Object>` **không phải** cha của `List<String>` (generics bất biến). Khi chỉ cần *đọc* hoặc *ghi* an toàn, dùng ký tự đại diện `?`:

- `List<?>` — danh sách kiểu gì cũng được (chỉ đọc dạng `Object`).
- `List<? extends Number>` — danh sách `Number` hoặc kiểu con: **đọc** được `Number`, **không ghi** được (không biết kiểu cụ thể).
- `List<? super Integer>` — danh sách `Integer` hoặc kiểu cha: **ghi** được `Integer`, đọc ra `Object`.

Quy tắc nhớ **PECS**: *Producer Extends, Consumer Super* — thứ **sinh** dữ liệu cho bạn dùng `extends`, thứ **nhận** dữ liệu của bạn dùng `super`.

```java
import java.util.*;

public class Main {
    static double tong(List<? extends Number> ds) {          // producer: đọc ra
        double t = 0;
        for (Number n : ds) t += n.doubleValue();
        return t;
    }

    static void themSo(List<? super Integer> ds) {            // consumer: ghi vào
        for (int i = 1; i <= 3; i++) ds.add(i);
    }

    public static void main(String[] args) {
        List<Integer> a = List.of(1, 2, 3);
        List<Double> b = List.of(0.5, 1.5);
        System.out.println(tong(a) + " " + tong(b));

        List<Number> nhan = new ArrayList<>();
        themSo(nhan);
        List<Object> obj = new ArrayList<>();
        themSo(obj);
        System.out.println(nhan + " " + obj);
    }
}
```

```text
6.0 2.0
[1, 2, 3] [1, 2, 3]
```

## 8.7. Xoá kiểu (type erasure)

Generics chỉ tồn tại lúc **biên dịch**; bytecode không còn tham số kiểu (để tương thích ngược). Hệ quả:

- Không `new T()`, không `new T[10]`, không `x instanceof List<String>`.
- Không có `int` làm tham số kiểu; dùng wrapper.
- `List<String>` và `List<Integer>` cùng một lớp lúc chạy.

Hầu hết lập trình viên ít khi vướng vào các giới hạn này; chỉ cần biết khi gặp lỗi lạ.

## 8.8. `Comparable` và `Comparator`

- `Comparable<T>`: **thứ tự tự nhiên** của lớp (`compareTo`), một lớp có một.
- `Comparator<T>`: một **cách so sánh** bên ngoài, tuỳ ý nhiều cách.

```java
import java.util.*;

record SV(String ten, double diem) implements Comparable<SV> {
    @Override public int compareTo(SV o) { return ten.compareTo(o.ten); }   // tự nhiên: theo tên
}

public class Main {
    public static void main(String[] args) {
        List<SV> ds = new ArrayList<>(List.of(new SV("Lan", 8.5), new SV("An", 9.0), new SV("Bình", 8.5)));

        Collections.sort(ds);
        System.out.println(ds.stream().map(SV::ten).toList());

        ds.sort(Comparator.comparingDouble(SV::diem).reversed().thenComparing(SV::ten));
        System.out.println(ds.stream().map(SV::ten).toList());
    }
}
```

```text
[An, Bình, Lan]
[An, Bình, Lan]
```

`Comparator.comparing(...)`, `.reversed()`, `.thenComparing(...)` cho phép ghép nhiều tiêu chí sắp xếp rất gọn.

## Tóm tắt

- `enum`: tập giá trị cố định, có thể có trường/phương thức; so sánh bằng `==`; `values()`, `valueOf`.
- `record`: lớp dữ liệu bất biến tự sinh `equals/hashCode/toString`; constructor gọn để kiểm tra; record pattern ở Java 21.
- Generics: `Lop<T>`, `<T extends X>`, wildcard (`? extends`, `? super`, PECS); xoá kiểu lúc chạy.
- `Comparable` cho thứ tự tự nhiên, `Comparator` cho cách so sánh riêng.

## Bài tập

1. Viết `enum TrangThai { CHO, DANG_CHAY, XONG }` có phương thức `tiepTheo()` trả trạng thái kế.
2. Viết `record SanPham(String ten, long gia)`; kiểm tra giá ≥ 0 trong constructor gọn.
3. Viết lớp generic `NganXep<T>` với `day`, `lay`, `rong`.
4. Viết `static <T> void hoanDoi(T[] a, int i, int j)`.

[Chương sau: Collections](docs-java-09-collections.md)
