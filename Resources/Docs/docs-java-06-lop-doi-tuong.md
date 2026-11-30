# Chương 6: Lớp và đối tượng

**Lập trình hướng đối tượng** (OOP) mô hình hoá chương trình như tập hợp **đối tượng** (object) có **trạng thái** (dữ liệu) và **hành vi** (phương thức). **Lớp** (class) là bản thiết kế; **đối tượng** là một thể hiện cụ thể tạo từ bản thiết kế đó. Ví dụ: lớp `SinhVien` là khuôn; "Lan, 19 tuổi" và "An, 20 tuổi" là hai đối tượng.

## 6.1. Lớp đầu tiên

```java
class SinhVien {
    // Trường (field): dữ liệu của mỗi đối tượng
    String ten;
    int tuoi;

    // Phương thức: hành vi
    void gioiThieu() {
        System.out.println("Tôi là " + ten + ", " + tuoi + " tuổi");
    }

    void sinhNhat() {
        tuoi++;
    }
}

public class Main {
    public static void main(String[] args) {
        SinhVien a = new SinhVien();     // tạo đối tượng bằng new
        a.ten = "Lan";
        a.tuoi = 19;
        a.gioiThieu();

        SinhVien b = new SinhVien();
        b.ten = "An";
        b.tuoi = 20;
        b.sinhNhat();
        b.gioiThieu();
        a.gioiThieu();                   // a không bị ảnh hưởng
    }
}
```

```text
Tôi là Lan, 19 tuổi
Tôi là An, 21 tuổi
Tôi là Lan, 19 tuổi
```

- Một file có thể chứa nhiều lớp, nhưng chỉ **một** lớp `public` và tên file phải trùng nó.
- `new SinhVien()` cấp phát đối tượng trên **heap** và trả về **tham chiếu** (địa chỉ); biến `a` giữ tham chiếu đó, không phải bản thân đối tượng.
- Truy cập trường/phương thức bằng dấu chấm: `a.ten`, `a.gioiThieu()`.
- Trường không gán giá trị có **giá trị mặc định**: số → 0, `boolean` → `false`, đối tượng → `null`.

## 6.2. Hàm khởi tạo (constructor)

**Constructor** có cùng tên lớp, không có kiểu trả về, chạy khi `new`. Dùng nó để đối tượng luôn bắt đầu ở trạng thái hợp lệ.

```java
class SinhVien {
    String ten;
    int tuoi;

    SinhVien(String ten, int tuoi) {
        this.ten = ten;        // this.ten là trường; ten là tham số
        this.tuoi = tuoi;
    }

    SinhVien(String ten) {
        this(ten, 18);         // gọi constructor khác của cùng lớp (phải là lệnh đầu)
    }

    @Override
    public String toString() {
        return ten + " (" + tuoi + ")";
    }
}

public class Main {
    public static void main(String[] args) {
        SinhVien a = new SinhVien("Lan", 19);
        SinhVien b = new SinhVien("An");
        System.out.println(a + " " + b);
    }
}
```

```text
Lan (19) An (18)
```

- **`this`** là tham chiếu tới đối tượng hiện tại; dùng để phân biệt trường với tham số trùng tên, hoặc `this(...)` để gọi constructor khác.
- Nếu bạn **không viết** constructor nào, Java tự thêm constructor mặc định không tham số. Hễ bạn viết ít nhất một constructor, constructor mặc định **không** còn được thêm.
- Có thể nạp chồng constructor như phương thức.
- `toString()` trả về chuỗi mô tả; `println` và phép `+` với chuỗi gọi nó tự động.

## 6.3. Đóng gói (encapsulation)

Nguyên tắc: **giấu dữ liệu**, chỉ cho bên ngoài thao tác qua phương thức công khai để bảo vệ ràng buộc. Điều khiển bằng **phạm vi truy cập**:

| Từ khoá | Truy cập từ |
|---------|-------------|
| `public` | mọi nơi |
| `protected` | cùng gói + lớp con |
| (không ghi) *package-private* | cùng gói |
| `private` | chỉ trong chính lớp |

```java
class TaiKhoan {
    private final String chu;
    private double soDu;

    TaiKhoan(String chu, double soDuDau) {
        if (soDuDau < 0) throw new IllegalArgumentException("số dư đầu không được âm");
        this.chu = chu;
        this.soDu = soDuDau;
    }

    public void nop(double tien) {
        if (tien <= 0) throw new IllegalArgumentException("tiền nộp phải dương");
        soDu += tien;
    }

    public boolean rut(double tien) {
        if (tien <= 0 || tien > soDu) return false;
        soDu -= tien;
        return true;
    }

    public double getSoDu() { return soDu; }       // getter
    public String getChu() { return chu; }
}

public class Main {
    public static void main(String[] args) {
        TaiKhoan tk = new TaiKhoan("Lan", 100);
        tk.nop(50);
        System.out.println(tk.rut(500));
        System.out.println(tk.rut(30));
        System.out.println(tk.getChu() + ": " + tk.getSoDu());
        // tk.soDu = 1e9;     // lỗi biên dịch: soDu là private
    }
}
```

```text
false
true
Lan: 120.0
```

Quy ước: trường `private`; **getter** `getX()` (hoặc `isX()` cho boolean) và **setter** `setX(...)` khi thật cần. Với dữ liệu không đổi sau khi tạo, dùng `final` và **không** viết setter (đối tượng bất biến — an toàn hơn, dễ lý luận hơn).

## 6.4. Tham chiếu, `null` và `==`

Biến kiểu lớp giữ **tham chiếu**. Gán `b = a` chỉ sao chép tham chiếu — hai biến cùng trỏ **một** đối tượng.

```java
class Diem {
    int x, y;
    Diem(int x, int y) { this.x = x; this.y = y; }
}

public class Main {
    public static void main(String[] args) {
        Diem a = new Diem(1, 2);
        Diem b = a;               // cùng đối tượng
        b.x = 99;
        System.out.println(a.x);

        Diem c = new Diem(99, 2);
        System.out.println(a == b);      // true: cùng tham chiếu
        System.out.println(a == c);      // false: đối tượng khác dù nội dung giống

        Diem d = null;                   // không trỏ tới đối tượng nào
        System.out.println(d == null);
        try {
            System.out.println(d.x);     // truy cập qua null
        } catch (NullPointerException e) {
            System.out.println("NullPointerException!");
        }
    }
}
```

```text
99
true
false
true
NullPointerException!
```

`NullPointerException` (NPE) là lỗi lúc chạy phổ biến nhất. Cách phòng: khởi tạo trường, kiểm tra `null` ở biên giao tiếp, dùng `Optional` (Chương 11), `Objects.requireNonNull(x, "thông báo")`.

## 6.5. `equals` và `hashCode`

`==` so tham chiếu. Muốn "hai điểm bằng nhau khi cùng toạ độ", ghi đè `equals`; và luôn ghi đè kèm `hashCode` (hai đối tượng bằng nhau phải có cùng mã băm — bắt buộc để dùng đúng với `HashMap`/`HashSet`):

```java
import java.util.*;

class Diem {
    final int x, y;
    Diem(int x, int y) { this.x = x; this.y = y; }

    @Override
    public boolean equals(Object o) {
        if (this == o) return true;
        if (!(o instanceof Diem)) return false;
        Diem d = (Diem) o;
        return x == d.x && y == d.y;
    }

    @Override
    public int hashCode() {
        return Objects.hash(x, y);
    }

    @Override
    public String toString() { return "(" + x + "," + y + ")"; }
}

public class Main {
    public static void main(String[] args) {
        Diem a = new Diem(1, 2), b = new Diem(1, 2);
        System.out.println(a == b);
        System.out.println(a.equals(b));

        Set<Diem> tap = new HashSet<>();
        tap.add(a);
        tap.add(b);                         // trùng nội dung → không thêm
        System.out.println(tap.size() + " " + tap);
    }
}
```

```text
false
true
1 [(1,2)]
```

Từ Java 16, kiểu **`record`** (Chương 8) tự sinh `equals`, `hashCode`, `toString` cho các lớp dữ liệu kiểu này — bạn hiếm khi phải viết tay.

## 6.6. Thành viên `static`

Thành viên `static` thuộc về **lớp**, chung cho mọi đối tượng, dùng được mà không cần đối tượng.

```java
class KeThu {
    private static int soLuong = 0;          // biến của lớp
    static final int MAU_TOI_DA = 100;       // hằng của lớp

    private int mau = MAU_TOI_DA;
    private final int id;

    KeThu() {
        soLuong++;
        id = soLuong;
    }

    static int getSoLuong() { return soLuong; }   // phương thức static: không dùng this
    int getId() { return id; }
}

public class Main {
    public static void main(String[] args) {
        new KeThu();
        KeThu b = new KeThu();
        KeThu c = new KeThu();
        System.out.println(KeThu.getSoLuong() + " " + b.getId() + " " + c.getId());
        System.out.println(KeThu.MAU_TOI_DA);
    }
}
```

```text
3 2 3
100
```

Phương thức `static` **không** truy cập được trường/phương thức không static (không có `this`). Đó là lý do `main` (static) phải tạo đối tượng để gọi phương thức thường.

### Khối khởi tạo

```java
class Bang {
    static final int[] BANG_BINH_PHUONG = new int[5];
    static {                                  // chạy một lần khi lớp nạp
        for (int i = 0; i < 5; i++) BANG_BINH_PHUONG[i] = i * i;
    }

    final java.util.List<String> log = new java.util.ArrayList<>();
    {                                         // chạy mỗi lần new, trước constructor
        log.add("khởi tạo");
    }
}
```

## 6.7. Vòng đời và bộ dọn rác

Java **tự động thu hồi** đối tượng khi không còn tham chiếu nào tới nó (garbage collector, GC). Bạn không `delete`. Nhưng vẫn có thể "rò rỉ" nếu cố tình giữ tham chiếu (ví dụ nhét vào `List` tĩnh rồi quên). Với **tài nguyên bên ngoài** (file, socket, kết nối) GC không đóng giúp: dùng `try-with-resources` (Chương 10, 12).

```java
public class Main {
    public static void main(String[] args) {
        StringBuilder a = new StringBuilder("một");
        a = new StringBuilder("hai");     // đối tượng "một" không còn tham chiếu → GC có thể thu hồi
        System.out.println(a);

        Runtime rt = Runtime.getRuntime();
        System.out.println(rt.availableProcessors() > 0);
    }
}
```

```text
hai
true
```

## 6.8. Thành phần (composition) và quan hệ giữa các lớp

Đối tượng có thể chứa đối tượng khác ("**có một**" — has-a):

```java
import java.util.*;

class DongCo {
    private final int ma;
    DongCo(int ma) { this.ma = ma; }
    String tiengNo() { return "brum " + ma + "cc"; }
}

class Xe {
    private final String ten;
    private final DongCo dongCo;
    Xe(String ten, DongCo dongCo) {
        this.ten = ten;
        this.dongCo = dongCo;
    }
    String chay() { return ten + ": " + dongCo.tiengNo(); }
}

class Gara {
    private final List<Xe> ds = new ArrayList<>();
    void them(Xe x) { ds.add(x); }
    void chayTatCa() { for (Xe x : ds) System.out.println(x.chay()); }
}

public class Main {
    public static void main(String[] args) {
        Gara g = new Gara();
        g.them(new Xe("Xe A", new DongCo(125)));
        g.them(new Xe("Xe B", new DongCo(150)));
        g.chayTatCa();
    }
}
```

```text
Xe A: brum 125cc
Xe B: brum 150cc
```

## 6.9. Lớp lồng nhau

Lớp có thể khai báo **bên trong** lớp khác:

```java
public class Main {
    private int dem = 0;

    // lớp lồng static: không cần đối tượng ngoài
    static class Cap {
        final int a, b;
        Cap(int a, int b) { this.a = a; this.b = b; }
    }

    // lớp trong (inner): gắn với một đối tượng Main, dùng được trường của nó
    class BoDem {
        void tang() { dem++; }
    }

    public static void main(String[] args) {
        Cap c = new Cap(3, 4);
        System.out.println(c.a + c.b);

        Main m = new Main();
        Main.BoDem bd = m.new BoDem();
        bd.tang(); bd.tang();
        System.out.println(m.dem);
    }
}
```

```text
7
2
```

Ưu tiên `static class` (không giữ tham chiếu ngầm tới lớp ngoài). Lớp **ẩn danh** (anonymous) và **lambda** dùng cho hành vi một lần (Chương 7, 11).

## 6.10. Đối tượng bất biến

Lớp bất biến (như `String`, `Integer`, `LocalDate`) an toàn khi chia sẻ và đa luồng. Công thức: lớp `final`, trường `private final`, không setter, không để lộ tham chiếu tới trường có thể sửa (sao chép phòng vệ):

```java
import java.util.*;

final class DanhSachTen {
    private final List<String> ten;

    DanhSachTen(List<String> nguon) {
        this.ten = List.copyOf(nguon);        // sao chép bất biến
    }

    List<String> layTatCa() { return ten; }   // List.copyOf trả về danh sách không sửa được
    DanhSachTen them(String t) {               // "sửa" = tạo bản mới
        List<String> moi = new ArrayList<>(ten);
        moi.add(t);
        return new DanhSachTen(moi);
    }
}

public class Main {
    public static void main(String[] args) {
        DanhSachTen a = new DanhSachTen(List.of("An"));
        DanhSachTen b = a.them("Bình");
        System.out.println(a.layTatCa() + " " + b.layTatCa());
        try {
            a.layTatCa().add("X");
        } catch (UnsupportedOperationException e) {
            System.out.println("không sửa được");
        }
    }
}
```

```text
[An] [An, Bình]
không sửa được
```

## Tóm tắt

- Lớp = bản thiết kế (trường + phương thức + constructor); `new` tạo đối tượng; biến giữ **tham chiếu**.
- Đóng gói: trường `private`, truy cập qua phương thức; `public/protected/package-private/private`.
- `==` so tham chiếu; `equals` + `hashCode` (đi cùng nhau) so nội dung; `toString` để in.
- `static` thuộc về lớp. GC tự thu hồi bộ nhớ; tài nguyên ngoài cần đóng thủ công (try-with-resources).
- Ưu tiên **thành phần** và **đối tượng bất biến**.

## Bài tập

1. Viết lớp `HinhChuNhat` (rộng, cao) với `dienTich()`, `chuVi()`; constructor kiểm tra giá trị dương.
2. Viết lớp `PhanSo` bất biến với `cong`, `nhan` (trả về phân số mới, rút gọn), `toString`, `equals`/`hashCode`.
3. Viết lớp `BoDemLanTruy` dùng biến `static` đếm số đối tượng đã tạo.
4. Giải thích vì sao `new Diem(1,2) == new Diem(1,2)` là `false` kể cả khi đã ghi đè `equals`.

[Chương sau: Kế thừa, đa hình và interface](docs-java-07-ke-thua-interface.md)
