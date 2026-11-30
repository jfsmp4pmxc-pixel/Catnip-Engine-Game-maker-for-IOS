# Chương 10: Xử lý ngoại lệ

Chương trình thực tế gặp tình huống bất thường: file không tồn tại, người dùng nhập chữ thay vì số, mạng đứt, chỉ số mảng sai. Java dùng **ngoại lệ** (exception) để báo và xử lý các tình huống này mà không phải kiểm tra mã lỗi sau mỗi lời gọi.

## 10.1. Ngoại lệ là gì?

Khi có sự cố, Java **ném** (throw) một đối tượng ngoại lệ. Nếu không ai **bắt** (catch), nó nổi ngược lên qua các phương thức đang gọi cho tới khi chương trình dừng và in **stack trace**:

```java
public class Main {
    static int chia(int a, int b) {
        return a / b;
    }

    public static void main(String[] args) {
        System.out.println("bắt đầu");
        System.out.println(chia(10, 0));
        System.out.println("không bao giờ tới đây");
    }
}
```

Khi chạy sẽ in (stderr):

```text
bắt đầu
Exception in thread "main" java.lang.ArithmeticException: / by zero
	at Main.chia(Main.java:3)
	at Main.main(Main.java:8)
```

Cách đọc stack trace: dòng đầu là **loại ngoại lệ** và **thông điệp**; các dòng `at` là chuỗi lời gọi, dòng trên cùng là **nơi xảy ra**, bên dưới là ai đã gọi. Hãy tìm dòng đầu tiên thuộc code của bạn.

## 10.2. `try` / `catch` / `finally`

```java
public class Main {
    static int chia(int a, int b) {
        return a / b;
    }

    public static void main(String[] args) {
        try {
            System.out.println(chia(10, 2));
            System.out.println(chia(10, 0));      // ném ngoại lệ → nhảy sang catch
            System.out.println("bị bỏ qua");
        } catch (ArithmeticException e) {
            System.out.println("Lỗi toán học: " + e.getMessage());
        } finally {
            System.out.println("luôn chạy (dọn dẹp)");
        }
        System.out.println("chương trình vẫn tiếp tục");
    }
}
```

```text
5
Lỗi toán học: / by zero
luôn chạy (dọn dẹp)
chương trình vẫn tiếp tục
```

- Khối **`try`** chứa code có thể ném lỗi; khi có ngoại lệ, phần còn lại của `try` bị bỏ qua.
- Khối **`catch`** xử lý một loại ngoại lệ; có thể có nhiều `catch` (đặt loại **hẹp trước, rộng sau**).
- Khối **`finally`** chạy **dù có lỗi hay không** (kể cả khi `return`) — để đóng tài nguyên, giải phóng.

### Nhiều `catch`, multi-catch

```java
public class Main {
    static void thu(String s, int[] a) {
        try {
            int n = Integer.parseInt(s);
            System.out.println(a[n]);
        } catch (NumberFormatException e) {
            System.out.println("không phải số: " + s);
        } catch (ArrayIndexOutOfBoundsException | NullPointerException e) {   // gộp nhiều loại
            System.out.println("sai chỉ số hoặc null: " + e.getClass().getSimpleName());
        } catch (Exception e) {                                                  // chung nhất: đặt cuối
            System.out.println("lỗi khác: " + e);
        }
    }

    public static void main(String[] args) {
        int[] a = {10, 20, 30};
        thu("1", a);
        thu("abc", a);
        thu("7", a);
        thu("0", null);
    }
}
```

```text
20
không phải số: abc
sai chỉ số hoặc null: ArrayIndexOutOfBoundsException
sai chỉ số hoặc null: NullPointerException
```

## 10.3. Hệ thống phân cấp ngoại lệ

```text
Throwable
 ├─ Error                        (lỗi nghiêm trọng của JVM: OutOfMemoryError, StackOverflowError — đừng bắt)
 └─ Exception
     ├─ IOException, SQLException, ...     (CHECKED — phải xử lý hoặc khai báo)
     └─ RuntimeException                   (UNCHECKED)
         ├─ NullPointerException
         ├─ IllegalArgumentException, IllegalStateException
         ├─ ArrayIndexOutOfBoundsException, ClassCastException
         ├─ ArithmeticException, NumberFormatException
         └─ UnsupportedOperationException, ConcurrentModificationException
```

- **Checked exception** (kế thừa `Exception` nhưng không phải `RuntimeException`, ví dụ `IOException`): trình biên dịch **bắt buộc** bạn hoặc `catch`, hoặc khai báo `throws`. Dùng cho tình huống ngoài tầm kiểm soát nhưng có thể phục hồi (file không có, mạng lỗi).
- **Unchecked exception** (`RuntimeException` và con): thường là **lỗi lập trình** (null, sai chỉ số, đối số sai). Không bắt buộc xử lý; cách sửa là sửa code.
- **Error**: sự cố hệ thống, thường không phục hồi.

## 10.4. `throw` và `throws`

- **`throw`** ném một ngoại lệ cụ thể.
- **`throws`** ở chữ ký phương thức khai báo "phương thức này có thể ném checked exception này".

```java
import java.io.*;

public class Main {
    static void kiemTraTuoi(int tuoi) {
        if (tuoi < 0 || tuoi > 150) {
            throw new IllegalArgumentException("tuổi không hợp lệ: " + tuoi);
        }
    }

    static String docDong(String duongDan) throws IOException {    // checked: phải khai báo
        try (BufferedReader r = new BufferedReader(new FileReader(duongDan))) {
            return r.readLine();
        }
    }

    public static void main(String[] args) {
        try {
            kiemTraTuoi(200);
        } catch (IllegalArgumentException e) {
            System.out.println(e.getMessage());
        }

        try {
            docDong("khong-co-file.txt");
        } catch (IOException e) {
            System.out.println("Không đọc được file: " + e.getClass().getSimpleName());
        }
    }
}
```

```text
tuổi không hợp lệ: 200
Không đọc được file: FileNotFoundException
```

Kiểm tra đối số đầu vào của phương thức công khai và ném `IllegalArgumentException` (đối số sai) hoặc `IllegalStateException` (đối tượng đang ở trạng thái không cho phép thao tác) là thực hành tốt.

## 10.5. `try-with-resources`

Tài nguyên (file, socket, kết nối CSDL) phải **đóng** sau khi dùng. Viết bằng `finally` dài dòng và dễ sai; **try-with-resources** (Java 7) tự gọi `close()` ngay cả khi có lỗi. Tài nguyên phải cài đặt `AutoCloseable`.

```java
public class Main {
    static class TaiNguyen implements AutoCloseable {
        private final String ten;
        TaiNguyen(String ten) {
            this.ten = ten;
            System.out.println("mở " + ten);
        }
        void dung() { System.out.println("dùng " + ten); }
        @Override public void close() { System.out.println("đóng " + ten); }
    }

    public static void main(String[] args) {
        try (TaiNguyen a = new TaiNguyen("A");
             TaiNguyen b = new TaiNguyen("B")) {
            a.dung();
            b.dung();
            throw new RuntimeException("lỗi giữa chừng");
        } catch (RuntimeException e) {
            System.out.println("bắt: " + e.getMessage());
        }
    }
}
```

```text
mở A
mở B
dùng A
dùng B
đóng B
đóng A
bắt: lỗi giữa chừng
```

Tài nguyên đóng theo thứ tự **ngược** lúc mở, trước khi `catch` chạy. Luôn dùng try-with-resources cho I/O.

## 10.6. Ngoại lệ tự định nghĩa

Tạo lớp kế thừa `Exception` (checked) hoặc `RuntimeException` (unchecked):

```java
class SoDuKhongDuException extends Exception {
    private final double thieu;

    SoDuKhongDuException(String msg, double thieu) {
        super(msg);
        this.thieu = thieu;
    }

    double getThieu() { return thieu; }
}

class TaiKhoan {
    private double soDu;
    TaiKhoan(double soDu) { this.soDu = soDu; }

    void rut(double tien) throws SoDuKhongDuException {
        if (tien > soDu) {
            throw new SoDuKhongDuException("Không đủ tiền", tien - soDu);
        }
        soDu -= tien;
    }
}

public class Main {
    public static void main(String[] args) {
        TaiKhoan tk = new TaiKhoan(100);
        try {
            tk.rut(30);
            tk.rut(200);
        } catch (SoDuKhongDuException e) {
            System.out.println(e.getMessage() + ", thiếu " + e.getThieu());
        }
    }
}
```

```text
Không đủ tiền, thiếu 130.0
```

Chọn **checked** khi người gọi có thể và nên xử lý tình huống; chọn **unchecked** cho lỗi lập trình/điều kiện tiên quyết bị vi phạm. Xu hướng hiện đại: dùng unchecked nhiều hơn để code gọn.

## 10.7. Bọc ngoại lệ (exception chaining)

Khi bắt một lỗi cấp thấp và ném lỗi cấp cao hơn, **giữ nguyên nhân gốc** bằng tham số `cause`:

```java
class DuLieuLoiException extends RuntimeException {
    DuLieuLoiException(String msg, Throwable nguyenNhan) { super(msg, nguyenNhan); }
}

public class Main {
    static int docSo(String s) {
        try {
            return Integer.parseInt(s);
        } catch (NumberFormatException e) {
            throw new DuLieuLoiException("Dữ liệu cấu hình sai", e);
        }
    }

    public static void main(String[] args) {
        try {
            docSo("xyz");
        } catch (DuLieuLoiException e) {
            System.out.println(e.getMessage());
            System.out.println("Nguyên nhân: " + e.getCause().getClass().getSimpleName());
        }
    }
}
```

```text
Dữ liệu cấu hình sai
Nguyên nhân: NumberFormatException
```

Stack trace sẽ in cả "Caused by: ..." giúp tìm gốc lỗi. **Không** nuốt mất nguyên nhân.

## 10.8. `finally` và `return`

`finally` chạy trước khi phương thức thật sự trả về. Đừng đặt `return` trong `finally` (nó che mất giá trị/ngoại lệ gốc):

```java
public class Main {
    static int thu() {
        try {
            return 1;
        } finally {
            System.out.println("finally chạy trước khi return");
        }
    }

    public static void main(String[] args) {
        System.out.println(thu());
    }
}
```

```text
finally chạy trước khi return
1
```

## 10.9. Thực hành tốt

1. **Bắt đúng loại**, đừng `catch (Exception e)` bừa bãi; **đừng để `catch` rỗng**:
   ```java
   try { ... } catch (Exception e) { }      // TỆ: nuốt lỗi, không ai biết
   ```
   Tối thiểu hãy ghi log hoặc ném lại.
2. **Ném sớm, bắt muộn**: kiểm tra đầu vào ngay; xử lý lỗi ở tầng biết cách xử lý (thường tầng giao diện/trên cùng).
3. **Không dùng ngoại lệ để điều khiển luồng bình thường** (ví dụ thoát vòng lặp) — chậm và khó đọc.
4. Thông điệp lỗi **cụ thể**: cho biết giá trị sai và kỳ vọng.
5. Dùng ngoại lệ chuẩn khi có sẵn: `IllegalArgumentException`, `IllegalStateException`, `UnsupportedOperationException`, `NoSuchElementException`.
6. Đóng tài nguyên bằng try-with-resources.
7. Ghi log bằng thư viện (java.util.logging, SLF4J) thay vì `printStackTrace()` rải rác.

```java
import java.util.*;

public class Main {
    static Optional<Integer> thuParse(String s) {          // tránh ném lỗi khi "sai" là chuyện bình thường
        try {
            return Optional.of(Integer.parseInt(s.trim()));
        } catch (NumberFormatException e) {
            return Optional.empty();
        }
    }

    public static void main(String[] args) {
        for (String s : List.of("12", " 7 ", "abc")) {
            System.out.println(s + " → " + thuParse(s).map(n -> "số " + n).orElse("không hợp lệ"));
        }
    }
}
```

```text
12 → số 12
 7  → số 7
abc → không hợp lệ
```

## 10.10. `assert`

`assert điều_kiện : "thông báo";` kiểm tra giả định khi phát triển. **Tắt mặc định**, bật bằng `java -ea`. Đừng dùng cho kiểm tra đầu vào (vì có thể bị tắt).

## Tóm tắt

- Ngoại lệ ném (`throw`), bắt (`try/catch`), dọn dẹp (`finally`, **try-with-resources**).
- **Checked** (phải khai báo/bắt) vs **unchecked** (`RuntimeException`, lỗi lập trình) vs `Error`.
- Tự tạo ngoại lệ bằng cách kế thừa; giữ `cause` khi bọc; không nuốt lỗi; không `catch` rỗng.
- Đọc stack trace từ dòng `at` đầu tiên thuộc code của bạn.

## Bài tập

1. Viết phương thức `docSoNguyen(String s, int macDinh)` trả về `macDinh` nếu chuỗi không phải số.
2. Tạo ngoại lệ `TuoiKhongHopLeException` (unchecked) và dùng trong lớp `Nguoi`.
3. Viết lớp tài nguyên `KetNoi` cài `AutoCloseable` và dùng trong try-with-resources với hai kết nối.
4. Giải thích thứ tự in khi `try` có `return`, `finally` có `println`.

[Chương sau: Lambda và Stream](docs-java-11-lambda-stream.md)
