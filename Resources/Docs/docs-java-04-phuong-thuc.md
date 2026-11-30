# Chương 4: Phương thức

**Phương thức** (method) là khối mã có tên, nhận đầu vào (tham số), có thể trả về kết quả, và gọi lại nhiều lần. Trong Java phương thức luôn thuộc về một lớp. Chương này dùng phương thức `static` (thuộc lớp, gọi không cần đối tượng); phương thức thường (của đối tượng) ở Chương 6.

## 4.1. Khai báo và gọi

```text
[phạm_vi] [static] kiểu_trả_về tênPhươngThức(kiểu tham_số, ...) {
    ...
    return giá_trị;
}
```

```java
public class Main {
    static int binhPhuong(int x) {
        return x * x;
    }

    static double trungBinh(double a, double b) {
        return (a + b) / 2;
    }

    static void chaoHoi(String ten) {       // void: không trả về gì
        System.out.println("Xin chào, " + ten + "!");
    }

    public static void main(String[] args) {
        System.out.println(binhPhuong(7));
        System.out.println(trungBinh(3, 4));
        chaoHoi("Lan");
    }
}
```

```text
49
3.5
Xin chào, Lan!
```

- **Tham số** (parameter) là biến trong khai báo; **đối số** (argument) là giá trị truyền khi gọi.
- `return` kết thúc phương thức ngay và trả giá trị. Phương thức `void` có thể dùng `return;` không kèm giá trị.
- Mọi đường chạy của phương thức có kiểu trả về khác `void` phải kết thúc bằng `return` (hoặc ném ngoại lệ) — trình biên dịch kiểm tra (`missing return statement`).
- **Thứ tự khai báo không quan trọng** trong lớp: phương thức có thể gọi phương thức viết ở phía dưới (khác C/C++, không cần khai báo trước).

## 4.2. Java luôn truyền theo giá trị

Quy tắc quan trọng nhất: **Java luôn truyền theo giá trị** (pass-by-value). Với kiểu nguyên thuỷ, phương thức nhận **bản sao** giá trị. Với đối tượng, phương thức nhận **bản sao của tham chiếu** (địa chỉ) — nên có thể *sửa nội dung đối tượng*, nhưng không thể làm biến gốc trỏ sang đối tượng khác.

```java
import java.util.Arrays;

public class Main {
    static void tangMot(int x) {
        x = x + 1;                         // chỉ sửa bản sao
    }

    static void doiPhanTu(int[] a) {
        a[0] = 99;                         // sửa nội dung mảng gốc
    }

    static void gan(int[] a) {
        a = new int[]{7, 7, 7};            // chỉ đổi bản sao tham chiếu: gốc không đổi
    }

    public static void main(String[] args) {
        int n = 10;
        tangMot(n);
        System.out.println(n);

        int[] m = {1, 2, 3};
        doiPhanTu(m);
        System.out.println(Arrays.toString(m));
        gan(m);
        System.out.println(Arrays.toString(m));
    }
}
```

```text
10
[99, 2, 3]
[99, 2, 3]
```

Vì thế không viết được hàm `hoanDoi(int a, int b)` kiểu C++; để trả nhiều giá trị, dùng mảng, đối tượng, `record` (Chương 8) hoặc `List`.

## 4.3. Nạp chồng (overloading)

Nhiều phương thức **cùng tên, khác danh sách tham số** (số lượng hoặc kiểu). Trình biên dịch chọn bản khớp nhất. Chỉ khác kiểu trả về thì **không** phải overload.

```java
public class Main {
    static int lonNhat(int a, int b)       { return a > b ? a : b; }
    static double lonNhat(double a, double b) { return a > b ? a : b; }
    static int lonNhat(int a, int b, int c) { return lonNhat(lonNhat(a, b), c); }

    public static void main(String[] args) {
        System.out.println(lonNhat(3, 8));
        System.out.println(lonNhat(2.5, 1.5));
        System.out.println(lonNhat(4, 9, 6));
        System.out.println(lonNhat(3, 2.5));     // (int, double) → chọn bản double
    }
}
```

```text
8
2.5
9
3.0
```

`System.out.println` cũng là ví dụ overload (có bản cho `int`, `String`, `double`, `Object`, ...).

## 4.4. Số lượng đối số thay đổi (varargs)

`kiểu... tên` cho phép gọi với bao nhiêu đối số cũng được; bên trong là một mảng. Phải là tham số **cuối cùng**.

```java
public class Main {
    static int tong(int... so) {
        int t = 0;
        for (int x : so) t += x;
        return t;
    }

    static String ghep(String ngan, String... phan) {
        return String.join(ngan, phan);
    }

    public static void main(String[] args) {
        System.out.println(tong());
        System.out.println(tong(1, 2, 3));
        System.out.println(tong(new int[]{10, 20}));
        System.out.println(ghep("-", "a", "b", "c"));
    }
}
```

```text
0
6
30
a-b-c
```

## 4.5. Phạm vi biến

Biến khai báo trong `{ }` (kể cả tham số và biến vòng `for`) chỉ tồn tại trong khối đó. Java **không cho** khai báo biến cục bộ cùng tên với biến cục bộ ở khối bao ngoài (khác C++ có che):

```java
public class Main {
    static int dem = 0;                 // biến của lớp: dùng chung mọi phương thức

    static void tang() { dem++; }

    public static void main(String[] args) {
        int x = 1;
        {
            int y = 2;
            System.out.println(x + y);
        }
        // System.out.println(y);       // lỗi: y đã ra khỏi phạm vi
        tang(); tang();
        System.out.println(dem);
        for (int i = 0; i < 2; i++) { }
        // System.out.println(i);       // lỗi: i chỉ sống trong for
    }
}
```

```text
3
2
```

Biến `static` (của lớp) dùng chung nhưng ai cũng sửa được — hạn chế dùng; nếu cần hằng, dùng `static final`.

## 4.6. Đệ quy

Phương thức gọi lại chính nó, cần **trường hợp cơ sở** để dừng và **bước đệ quy** thu nhỏ bài toán:

```java
public class Main {
    static long giaiThua(int n) {
        if (n <= 1) return 1;
        return n * giaiThua(n - 1);
    }

    static int ucln(int a, int b) {
        return b == 0 ? a : ucln(b, a % b);
    }

    static boolean doiXung(String s) {
        if (s.length() < 2) return true;
        if (s.charAt(0) != s.charAt(s.length() - 1)) return false;
        return doiXung(s.substring(1, s.length() - 1));
    }

    static void thapHaNoi(int n, char tu, char den, char tam) {
        if (n == 0) return;
        thapHaNoi(n - 1, tu, tam, den);
        System.out.println("Chuyển đĩa " + n + ": " + tu + " → " + den);
        thapHaNoi(n - 1, tam, den, tu);
    }

    public static void main(String[] args) {
        System.out.println(giaiThua(10));
        System.out.println(ucln(48, 36));
        System.out.println(doiXung("level") + " " + doiXung("java"));
        thapHaNoi(2, 'A', 'C', 'B');
    }
}
```

```text
3628800
12
true false
Chuyển đĩa 1: A → B
Chuyển đĩa 2: A → C
Chuyển đĩa 1: B → C
```

Đệ quy quá sâu (hàng chục nghìn tầng) gây `StackOverflowError`. Java **không** tối ưu đệ quy đuôi, nên bài toán lặp đơn giản (giai thừa lớn, Fibonacci) nên dùng vòng lặp. Fibonacci đệ quy ngây thơ rất chậm (tính lại nhiều lần); dùng vòng lặp hoặc **ghi nhớ** (memoization) bằng `Map`.

## 4.7. Phương thức tiện ích và `static` import

Lớp chỉ chứa phương thức `static` (như `Math`) là **lớp tiện ích**. Gọi bằng `TenLop.phuongThuc(...)`. Có thể `import static` để bỏ tiền tố:

```java
import static java.lang.Math.*;

public class Main {
    public static void main(String[] args) {
        System.out.println(max(3, 9) + " " + sqrt(81) + " " + abs(-4));
    }
}
```

```text
9 9.0 4
```

## 4.8. Đối số dòng lệnh

`String[] args` của `main` nhận các đối số truyền khi chạy `java Main a b c`:

```java
public class Main {
    public static void main(String[] args) {
        System.out.println("Có " + args.length + " đối số");
        for (String a : args) System.out.println("- " + a);
    }
}
```

Khi không truyền gì, `args.length` bằng 0. Đây là cách nhận cấu hình nhanh cho công cụ dòng lệnh.

## 4.9. Phương thức viết tốt

- **Tên là động từ** (`tinhTong`, `laNguyenTo`, `docFile`); phương thức trả `boolean` thường bắt đầu `la`/`co`/`is`/`has`.
- **Làm một việc**; nếu thân hơn khoảng 30 dòng, xem xét tách.
- **Ít tham số** (≤ 3–4); nhiều hơn thì gộp vào đối tượng/record.
- **Kiểm tra đầu vào** ở đầu phương thức (return sớm hoặc ném `IllegalArgumentException`) thay vì lồng `if` sâu.
- Viết **Javadoc** cho phương thức công khai:

```java
/**
 * Tính ước chung lớn nhất của hai số nguyên không âm.
 *
 * @param a số thứ nhất
 * @param b số thứ hai
 * @return ước chung lớn nhất
 * @throws IllegalArgumentException nếu a hoặc b âm
 */
static int ucln(int a, int b) {
    if (a < 0 || b < 0) throw new IllegalArgumentException("không được âm");
    return b == 0 ? a : ucln(b, a % b);
}
```

## Tóm tắt

- Cú pháp: `kiểuTrảVề tên(kiểu tham_số) { ... return ...; }`.
- Java **luôn truyền theo giá trị**; với đối tượng là giá trị của tham chiếu.
- Overload: cùng tên, khác tham số. Varargs: `int... so`.
- Đệ quy cần trường hợp cơ sở; coi chừng `StackOverflowError`.

## Bài tập

1. Viết `static boolean laNamNhuan(int nam)` và in các năm nhuận từ 1990 đến 2030.
2. Viết `static int[] minMax(int... so)` trả về mảng `{nhỏ nhất, lớn nhất}`.
3. Viết `static long luyThua(long co, int mu)` bằng đệ quy với độ phức tạp O(log mu) (bình phương liên tiếp).
4. Giải thích vì sao `gan(m)` ở mục 4.2 không đổi mảng gốc.

[Chương sau: Mảng và chuỗi](docs-java-05-mang-chuoi.md)
