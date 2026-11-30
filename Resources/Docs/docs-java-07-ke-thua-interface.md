# Chương 7: Kế thừa, đa hình, lớp trừu tượng và interface

## 7.1. Kế thừa

**Kế thừa** (inheritance) cho lớp **con** (subclass) thừa hưởng trường và phương thức của lớp **cha** (superclass), rồi bổ sung hoặc thay đổi. Quan hệ "**là một**" (is-a): `Cho` là một `DongVat`. Từ khoá `extends`. Java chỉ cho phép kế thừa **một** lớp cha (nhưng cài đặt nhiều interface).

```java
class DongVat {
    protected String ten;

    DongVat(String ten) { this.ten = ten; }

    void an() { System.out.println(ten + " đang ăn"); }
    String tiengKeu() { return "..."; }
}

class Cho extends DongVat {
    Cho(String ten) {
        super(ten);                 // gọi constructor lớp cha (phải là lệnh đầu tiên)
    }

    @Override
    String tiengKeu() { return "gâu gâu"; }

    void giuNha() { System.out.println(ten + " giữ nhà"); }
}

public class Main {
    public static void main(String[] args) {
        Cho c = new Cho("Lu");
        c.an();                     // thừa hưởng
        c.giuNha();
        System.out.println(c.tiengKeu());
    }
}
```

```text
Lu đang ăn
Lu giữ nhà
gâu gâu
```

- `super(...)` gọi constructor cha; nếu không viết, Java tự gọi `super()` (cha phải có constructor không tham số).
- `super.phuongThuc()` gọi bản của cha từ lớp con.
- `@Override` báo ý định **ghi đè** (override) một phương thức của cha; trình biên dịch kiểm tra tên/tham số khớp — luôn thêm.
- `protected`: lớp con (và cùng gói) truy cập được.
- Mọi lớp đều kế thừa (trực tiếp hoặc gián tiếp) từ **`Object`**, nên có sẵn `toString`, `equals`, `hashCode`, `getClass`...

## 7.2. Đa hình (polymorphism)

Biến kiểu lớp **cha** có thể trỏ tới đối tượng lớp **con**. Khi gọi phương thức bị ghi đè, Java chạy bản của lớp con **thật sự** (quyết định lúc chạy — *dynamic dispatch*):

```java
import java.util.*;

class DongVat {
    String tiengKeu() { return "..."; }
}
class Cho extends DongVat {
    @Override String tiengKeu() { return "gâu gâu"; }
}
class Meo extends DongVat {
    @Override String tiengKeu() { return "meo meo"; }
}
class Ga extends DongVat { }        // không ghi đè: dùng bản của cha

public class Main {
    public static void main(String[] args) {
        List<DongVat> ds = List.of(new Cho(), new Meo(), new Ga());
        for (DongVat d : ds) {
            System.out.println(d.getClass().getSimpleName() + ": " + d.tiengKeu());
        }
    }
}
```

```text
Cho: gâu gâu
Meo: meo meo
Ga: ...
```

Vòng lặp xử lý mọi động vật qua kiểu chung `DongVat` mà không cần biết loại cụ thể — thêm lớp `Vit` sau này không phải sửa vòng lặp. Đây là sức mạnh chính của OOP: trong game, danh sách `List<ThucThe>` gồm người chơi, quái, đạn; mỗi vòng lặp gọi `capNhat()` và `ve()`.

### Ép kiểu đối tượng và `instanceof`

```java
class DongVat { }
class Cho extends DongVat { void sua() { System.out.println("gâu!"); } }
class Meo extends DongVat { }

public class Main {
    public static void main(String[] args) {
        DongVat d = new Cho();
        // d.sua();                       // lỗi: DongVat không có sua()
        if (d instanceof Cho) {
            Cho c = (Cho) d;              // ép kiểu xuống
            c.sua();
        }
        if (d instanceof Cho c2) {        // pattern matching (Java 16+): kiểm tra + gán biến
            c2.sua();
        }
        DongVat m = new Meo();
        System.out.println(m instanceof Cho);
        try {
            Cho sai = (Cho) m;            // ép sai kiểu
        } catch (ClassCastException e) {
            System.out.println("ClassCastException");
        }
    }
}
```

```text
gâu!
gâu!
false
ClassCastException
```

Cần `instanceof` thường là dấu hiệu thiết kế có thể cải thiện bằng cách đưa hành vi vào phương thức đa hình.

## 7.3. Quy tắc ghi đè và che giấu

- Phương thức ghi đè phải **cùng tên, cùng tham số**; kiểu trả về giống hoặc là kiểu con; phạm vi truy cập **không hẹp hơn** cha.
- Không ghi đè được phương thức `static`, `private`, `final`.
- Trường **không đa hình** (chỉ phương thức đa hình): đừng khai báo lại trường cùng tên ở lớp con.
- `final class X` cấm kế thừa; `final void m()` cấm ghi đè (như `String` là `final`).

## 7.4. Lớp trừu tượng

Lớp `abstract` **không tạo đối tượng trực tiếp**, dùng làm khung chung; có thể chứa **phương thức trừu tượng** (không thân) bắt lớp con cài đặt:

```java
abstract class Hinh {
    private final String ten;
    Hinh(String ten) { this.ten = ten; }

    abstract double dienTich();                 // lớp con PHẢI cài đặt

    void in() {                                 // phương thức thường dùng chung
        System.out.printf("%s: %.2f%n", ten, dienTich());
    }
}

class HinhTron extends Hinh {
    private final double r;
    HinhTron(double r) { super("Hình tròn"); this.r = r; }
    @Override double dienTich() { return Math.PI * r * r; }
}

class HinhChuNhat extends Hinh {
    private final double d, r;
    HinhChuNhat(double d, double r) { super("Hình chữ nhật"); this.d = d; this.r = r; }
    @Override double dienTich() { return d * r; }
}

public class Main {
    public static void main(String[] args) {
        Hinh[] ds = { new HinhTron(1), new HinhChuNhat(3, 4) };
        double tong = 0;
        for (Hinh h : ds) {
            h.in();
            tong += h.dienTich();
        }
        System.out.printf("Tổng: %.2f%n", tong);
        // new Hinh("x");      // lỗi: Hinh is abstract
    }
}
```

```text
Hình tròn: 3.14
Hình chữ nhật: 12.00
Tổng: 15.14
```

## 7.5. Interface

**Interface** là một **hợp đồng**: liệt kê những phương thức mà lớp cài đặt cam kết có. Một lớp có thể `implements` **nhiều** interface. Interface mô tả "**làm được gì**" (can-do), không phải "là gì".

```java
interface BayDuoc {
    void bay();
}

interface BoiDuoc {
    void boi();
}

class Vit implements BayDuoc, BoiDuoc {
    @Override public void bay() { System.out.println("Vịt bay thấp"); }
    @Override public void boi() { System.out.println("Vịt bơi"); }
}

class MayBay implements BayDuoc {
    @Override public void bay() { System.out.println("Máy bay cất cánh"); }
}

public class Main {
    static void choBay(BayDuoc b) { b.bay(); }

    public static void main(String[] args) {
        choBay(new Vit());
        choBay(new MayBay());
        BoiDuoc b = new Vit();
        b.boi();
    }
}
```

```text
Vịt bay thấp
Máy bay cất cánh
Vịt bơi
```

Các phương thức của interface mặc định là `public abstract`; trường là `public static final`. `choBay` nhận bất kỳ thứ gì bay được, không quan tâm là vịt hay máy bay — **lập trình theo interface** làm code linh hoạt, dễ thay thế và kiểm thử.

### Phương thức `default`, `static` và `private` trong interface

Từ Java 8, interface có thể chứa phương thức có thân:

```java
interface NguoiChoi {
    String ten();                              // trừu tượng

    default String chao() {                    // mặc định, có thể ghi đè
        return "Xin chào, " + ten() + "!";
    }

    static NguoiChoi cua(String t) {           // phương thức static của interface
        return () -> t;
    }
}

public class Main {
    public static void main(String[] args) {
        NguoiChoi p = NguoiChoi.cua("Lan");    // interface chỉ có 1 phương thức trừu tượng = dùng được lambda
        System.out.println(p.chao());
    }
}
```

```text
Xin chào, Lan!
```

`default` cho phép thêm phương thức vào interface đã có mà không làm hỏng các lớp đã cài đặt (cách `List` thêm `sort`, `forEach` mà không phá code cũ).

### Interface hàm (functional interface)

Interface có **đúng một** phương thức trừu tượng gọi là *functional interface*; có thể gán bằng **lambda** (Chương 11). Thư viện có sẵn `Runnable`, `Comparator<T>`, `Function<T,R>`, `Predicate<T>`, `Supplier<T>`, `Consumer<T>`. Gắn `@FunctionalInterface` để trình biên dịch kiểm tra.

```java
import java.util.*;

@FunctionalInterface
interface PhepTinh {
    int tinh(int a, int b);
}

public class Main {
    public static void main(String[] args) {
        PhepTinh cong = (a, b) -> a + b;
        PhepTinh nhan = (a, b) -> a * b;
        System.out.println(cong.tinh(3, 4) + " " + nhan.tinh(3, 4));

        List<String> ds = new ArrayList<>(List.of("cam", "ổi", "xoài", "na"));
        ds.sort((x, y) -> x.length() - y.length());       // Comparator bằng lambda
        System.out.println(ds);
    }
}
```

```text
7 12
[ổi, na, cam, xoài]
```

(`ổi` và `na` cùng độ dài 2 nhưng `sort` ổn định nên giữ thứ tự ban đầu: `ổi` trước `na`.)

## 7.6. Lớp trừu tượng hay interface?

| | Lớp trừu tượng | Interface |
|---|----------------|-----------|
| Kế thừa nhiều | không (chỉ 1 cha) | có (nhiều interface) |
| Trường có trạng thái | có | không (chỉ hằng) |
| Constructor | có | không |
| Dùng khi | các lớp con **chia sẻ code/trạng thái** thật sự | định nghĩa **khả năng/hợp đồng** không phụ thuộc cây kế thừa |

Kinh nghiệm: ưu tiên **interface** + **thành phần**; dùng lớp trừu tượng khi có phần cài đặt chung đáng kể.

## 7.7. Lớp ẩn danh

Cài đặt interface/lớp trừu tượng "tại chỗ", không đặt tên (nay thường thay bằng lambda khi interface hàm):

```java
interface Chao { String noi(String ten); }

public class Main {
    public static void main(String[] args) {
        Chao c = new Chao() {
            private int dem = 0;                       // lớp ẩn danh có thể có trạng thái
            @Override public String noi(String ten) {
                dem++;
                return "Chào " + ten + " (lần " + dem + ")";
            }
        };
        System.out.println(c.noi("An"));
        System.out.println(c.noi("Bình"));
    }
}
```

```text
Chào An (lần 1)
Chào Bình (lần 2)
```

## 7.8. Lớp `sealed` (Java 17+)

`sealed` giới hạn **những lớp nào được phép kế thừa**, giúp mô hình hoá tập kiểu đóng và để `switch` pattern kiểm tra đầy đủ:

```java
sealed interface HinhHoc permits Tron, ChuNhat { }
record Tron(double r) implements HinhHoc { }
record ChuNhat(double d, double r) implements HinhHoc { }

public class Main {
    static double dienTich(HinhHoc h) {
        return switch (h) {                     // không cần default: đã đủ mọi trường hợp
            case Tron t -> Math.PI * t.r() * t.r();
            case ChuNhat c -> c.d() * c.r();
        };
    }

    public static void main(String[] args) {
        System.out.printf("%.2f %.2f%n", dienTich(new Tron(1)), dienTich(new ChuNhat(2, 3)));
    }
}
```

```text
3.14 6.00
```

(`record` được giải thích ở Chương 8.)

## 7.9. Lớp `Object` và các phương thức chung

Mọi đối tượng có:

| Phương thức | Ý nghĩa |
|-------------|---------|
| `toString()` | chuỗi mô tả (mặc định `Lớp@mãBăm`) — nên ghi đè |
| `equals(Object)` | so nội dung (mặc định như `==`) |
| `hashCode()` | mã băm, nhất quán với `equals` |
| `getClass()` | thông tin kiểu lúc chạy |

Khi ghi đè `equals` nhớ đủ: phản xạ, đối xứng, bắc cầu, nhất quán, và `x.equals(null)` là `false`. Trường hợp nhiều đối tượng dữ liệu, dùng `record`.

## 7.10. Mẫu thiết kế nhỏ: chiến lược (strategy)

Đa hình cho phép thay hành vi lúc chạy:

```java
import java.util.*;

interface CachTinhGia { double gia(double goc); }

public class Main {
    public static void main(String[] args) {
        Map<String, CachTinhGia> luat = new LinkedHashMap<>();
        luat.put("thuong", g -> g);
        luat.put("giam 10%", g -> g * 0.9);
        luat.put("giam 50k", g -> Math.max(0, g - 50_000));

        double goc = 200_000;
        luat.forEach((ten, c) -> System.out.printf("%-9s -> %,.0f%n", ten, c.gia(goc)));
    }
}
```

```text
thuong    -> 200,000
giam 10%  -> 180,000
giam 50k  -> 150,000
```

## Tóm tắt

- `extends` kế thừa một lớp; `super(...)`, `@Override`; mọi lớp kế thừa `Object`.
- **Đa hình**: biến kiểu cha, đối tượng kiểu con; phương thức ghi đè chạy bản thật.
- `abstract` cho khung chung; `interface` cho hợp đồng (nhiều interface được); `default` method; functional interface + lambda.
- `sealed` + `switch` pattern cho tập kiểu đóng; ưu tiên thành phần hơn kế thừa sâu.

## Bài tập

1. Tạo `abstract class NhanVien` với `luong()` trừu tượng; hai lớp con `NhanVienChinhThuc`, `NhanVienThoiVu`; tính tổng lương của danh sách.
2. Tạo interface `SoSanhDuoc<T>` rồi tự viết hàm tìm phần tử lớn nhất trong mảng bất kỳ cài đặt nó.
3. Thiết kế `ThucThe` (game) với `capNhat()` và `ve()`; các lớp `NguoiChoi`, `Quai`, `Dan`; cho một danh sách chạy chung.
4. Vì sao không thể `new Hinh()` nếu `Hinh` là lớp trừu tượng nhưng lại có thể khai báo biến `Hinh h`?

[Chương sau: Enum, record và generics](docs-java-08-enum-record-generics.md)
