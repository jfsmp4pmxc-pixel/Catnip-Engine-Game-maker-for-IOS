# Chương 2: Biến, kiểu dữ liệu và toán tử

## 2.1. Biến

**Biến** là vùng nhớ có tên chứa một giá trị. Java là ngôn ngữ **kiểu tĩnh**: mỗi biến có kiểu cố định, khai báo trước khi dùng.

```text
kiểu tên = giá_trị;
```

```java
public class Main {
    public static void main(String[] args) {
        int tuoi = 20;
        double chieuCao = 1.68;
        boolean daDiHoc = true;
        char hang = 'A';
        String ten = "Lan";

        System.out.println(ten + " " + tuoi + " " + chieuCao + " " + hang + " " + daDiHoc);

        tuoi = tuoi + 1;       // đổi giá trị (kiểu không đổi)
        int a = 1, b = 2, c;   // khai báo nhiều biến một dòng
        c = a + b;
        System.out.println(tuoi + " " + c);
    }
}
```

```text
Lan 20 1.68 A true
21 3
```

Java **bắt buộc gán giá trị trước khi đọc** biến cục bộ: `int x; System.out.println(x);` là lỗi biên dịch (`variable x might not have been initialized`) — an toàn hơn C/C++ (nơi biến chưa khởi tạo chứa rác).

## 2.2. Tám kiểu nguyên thuỷ

Java có đúng **8 kiểu nguyên thuỷ** (primitive). Kích thước cố định trên mọi nền tảng:

| Kiểu | Kích thước | Khoảng giá trị / ý nghĩa |
|------|-----------|--------------------------|
| `byte` | 8 bit | −128 … 127 |
| `short` | 16 bit | −32 768 … 32 767 |
| `int` | 32 bit | khoảng ±2,147 tỉ (**mặc định** cho số nguyên) |
| `long` | 64 bit | khoảng ±9,22 × 10¹⁸ |
| `float` | 32 bit | số thực, ~7 chữ số |
| `double` | 64 bit | số thực, ~15–16 chữ số (**mặc định** cho số thực) |
| `char` | 16 bit | một đơn vị ký tự UTF-16 (0 … 65 535) |
| `boolean` | — | `true` hoặc `false` |

Các kiểu nguyên đều **có dấu** (Java không có `unsigned` ngoài `char`).

```java
public class Main {
    public static void main(String[] args) {
        System.out.println(Byte.MAX_VALUE + " " + Short.MAX_VALUE);
        System.out.println(Integer.MIN_VALUE + " " + Integer.MAX_VALUE);
        System.out.println(Long.MAX_VALUE);
        System.out.println(Double.MAX_VALUE);
        System.out.println(Integer.SIZE + " bit, " + Long.BYTES + " byte");
    }
}
```

```text
127 32767
-2147483648 2147483647
9223372036854775807
1.7976931348623157E308
32 bit, 8 byte
```

### Hằng số (literal)

```java
public class Main {
    public static void main(String[] args) {
        int thap = 255;
        int hex = 0xFF;            // hệ 16
        int nhiPhan = 0b1111_1111; // hệ 2 (Java 7+)
        int bat = 0377;            // hệ 8 (bắt đầu bằng 0)
        long lon = 3_000_000_000L; // hậu tố L; dấu _ cho dễ đọc
        float f = 3.14f;           // hậu tố f
        double d = 1.5e3;          // 1500.0
        char c1 = 'A', c2 = 'A', c3 = 65;
        System.out.println(thap + " " + hex + " " + nhiPhan + " " + bat);
        System.out.println(lon + " " + f + " " + d);
        System.out.println(c1 + "" + c2 + c3);
    }
}
```

```text
255 255 255 255
3000000000 3.14 1500.0
AAA
```

Số nguyên không có hậu tố là `int`; số thập phân không có hậu tố là `double`. `3000000000` (không `L`) là lỗi vì vượt `int`.

## 2.3. Tràn số

Số nguyên **quay vòng** khi vượt giới hạn (không báo lỗi):

```java
public class Main {
    public static void main(String[] args) {
        int max = Integer.MAX_VALUE;
        System.out.println(max + 1);              // quay vòng sang số âm nhỏ nhất
        byte b = 127;
        b++;
        System.out.println(b);
        System.out.println(Math.addExact(1, 2));
        try {
            Math.addExact(max, 1);                // phiên bản kiểm tra tràn
        } catch (ArithmeticException e) {
            System.out.println("Lỗi: " + e.getMessage());
        }
    }
}
```

```text
-2147483648
-128
3
Lỗi: integer overflow
```

Dùng `long` khi số lớn (ví dụ giai thừa), hoặc `Math.addExact`/`multiplyExact` để bắt tràn, hoặc `BigInteger` cho số lớn tuỳ ý (Chương 9).

## 2.4. Số thực và sai số

```java
public class Main {
    public static void main(String[] args) {
        System.out.println(0.1 + 0.2);
        System.out.println(0.1 + 0.2 == 0.3);
        System.out.println(Math.abs(0.1 + 0.2 - 0.3) < 1e-9);
        System.out.println(1.0 / 0);        // Infinity (không ném lỗi)
        System.out.println(0.0 / 0);        // NaN
        System.out.println(Double.isNaN(0.0 / 0));
    }
}
```

```text
0.30000000000000004
false
true
Infinity
NaN
true
```

Số thực nhị phân không biểu diễn chính xác mọi số thập phân. **Không so sánh `==` giữa hai `double`**; so sánh với sai số. Với tiền tệ dùng `BigDecimal` hoặc lưu số nguyên (đơn vị nhỏ nhất, ví dụ đồng/xu). Chia số thực cho 0 cho `Infinity`/`NaN`; chia **số nguyên** cho 0 ném `ArithmeticException`.

## 2.5. `char` và `boolean`

`char` là ký tự trong dấu nháy đơn; về bản chất là số nguyên 16 bit:

```java
public class Main {
    public static void main(String[] args) {
        char c = 'a';
        System.out.println(c + 1);              // số: 98
        System.out.println((char) (c + 1));     // ký tự: b
        System.out.println(Character.toUpperCase(c));
        System.out.println(Character.isDigit('7') + " " + Character.isLetter('7'));
        char tv = 'ế';                          // chữ có dấu vẫn là 1 char
        System.out.println(tv + " " + (int) tv);
        boolean ok = 5 > 3;
        System.out.println(ok);
    }
}
```

```text
98
b
A
true false
ế 7871
true
```

`boolean` chỉ nhận `true`/`false` và **không** đổi qua lại với số (`if (1)` là lỗi, khác C).

## 2.6. `var` — suy luận kiểu (Java 10+)

Với biến cục bộ, `var` để trình biên dịch tự suy kiểu từ giá trị khởi tạo. Biến vẫn có kiểu tĩnh:

```java
import java.util.*;

public class Main {
    public static void main(String[] args) {
        var n = 42;                          // int
        var s = "chào";                      // String
        var ds = new ArrayList<String>();    // ArrayList<String>
        ds.add(s);
        System.out.println(n + " " + ds);
        // var x;            // lỗi: không có giá trị để suy kiểu
        // var y = null;     // lỗi
    }
}
```

```text
42 [chào]
```

Dùng `var` khi kiểu rõ ràng từ vế phải; nếu làm code khó đọc thì viết kiểu tường minh.

## 2.7. Hằng với `final`

```java
public class Main {
    static final double PI_XAP_XI = 3.14159;   // hằng của lớp (UPPER_SNAKE_CASE)

    public static void main(String[] args) {
        final int soNguoi = 4;
        // soNguoi = 5;   // lỗi: cannot assign a value to final variable
        System.out.println(2 * PI_XAP_XI * 2);
        System.out.println(10.0 / soNguoi);
    }
}
```

```text
12.56636
2.5
```

## 2.8. Toán tử số học

| Toán tử | Ý nghĩa |
|---------|---------|
| `+ - *` | cộng, trừ, nhân |
| `/` | chia (nguyên nếu cả hai vế nguyên!) |
| `%` | chia lấy dư |
| `++ --` | tăng/giảm 1 (tiền tố/hậu tố) |
| `+= -= *= /= %=` | gán kèm phép tính |

```java
public class Main {
    public static void main(String[] args) {
        System.out.println(7 / 2);        // 3
        System.out.println(7 % 2);        // 1
        System.out.println(-7 / 2);       // -3 (cắt về 0)
        System.out.println(-7 % 2);       // -1
        System.out.println(Math.floorMod(-7, 2));   // 1 (dư luôn không âm với số chia dương)
        System.out.println(7 / 2.0);      // 3.5
        System.out.println((double) 7 / 2);
        int i = 5;
        System.out.println(i++ + " " + i);   // 5 6
        System.out.println(++i + " " + i);   // 7 7
        i += 3;
        i *= 2;
        System.out.println(i);
    }
}
```

```text
3
1
-3
-1
1
3.5
3.5
5 6
7 7
20
```

Chia hai số nguyên cho kết quả nguyên (bỏ phần thập phân). Muốn kết quả thực, ít nhất một vế phải là số thực hoặc ép kiểu.

## 2.9. Ép kiểu

**Mở rộng** (widening, kiểu nhỏ → kiểu lớn: `byte→short→int→long→float→double`) tự động. **Thu hẹp** (narrowing) phải ép tường minh và có thể mất dữ liệu:

```java
public class Main {
    public static void main(String[] args) {
        int a = 10;
        long b = a;              // tự động
        double c = a;            // 10.0
        double pi = 3.99;
        int d = (int) pi;        // ép kiểu: cắt phần thập phân → 3
        System.out.println(b + " " + c + " " + d);
        System.out.println((int) 300.7 + " " + (byte) 300);   // 300 không vừa byte
        System.out.println((int) 'A' + " " + (char) 66);
        int phut = 135;
        System.out.println(phut / 60 + "h" + phut % 60);

        byte x = 10, y = 20;
        // byte z = x + y;       // lỗi: x + y là int
        byte z = (byte) (x + y);
        System.out.println(z);
    }
}
```

```text
10 10.0 3
300 44
65 B
2h15
30
```

Biểu thức có `byte`/`short`/`char` luôn được nâng lên `int` trước khi tính, nên kết quả của `x + y` là `int`.

## 2.10. Toán tử so sánh, logic, điều kiện

```java
public class Main {
    public static void main(String[] args) {
        int x = 15;
        System.out.println(x > 10 && x < 20);     // và
        System.out.println(x < 10 || x == 15);    // hoặc
        System.out.println(!(x == 15));           // phủ định
        System.out.println(x != 3);

        int chia = 0;
        // && và || đoản mạch: vế phải không được tính nếu đã biết kết quả
        System.out.println(chia != 0 && 10 / chia > 1);

        String loai = (x % 2 == 0) ? "chẵn" : "lẻ";   // toán tử ba ngôi
        System.out.println(loai);
    }
}
```

```text
true
true
false
true
false
lẻ
```

`&` và `|` (một ký tự) cũng làm được với `boolean` nhưng **không đoản mạch** (cả hai vế đều được tính).

## 2.11. Toán tử bit

```java
public class Main {
    public static void main(String[] args) {
        int a = 0b1100, b = 0b1010;
        System.out.println(Integer.toBinaryString(a & b));   // và: 1000
        System.out.println(Integer.toBinaryString(a | b));   // hoặc: 1110
        System.out.println(Integer.toBinaryString(a ^ b));   // xor: 110
        System.out.println(~a);                              // đảo bit: -13
        System.out.println(1 << 4);                          // dịch trái: 16
        System.out.println(-16 >> 2);                        // dịch phải giữ dấu: -4
        System.out.println(-16 >>> 28);                      // dịch phải không dấu: 15
    }
}
```

```text
1000
1110
110
-13
16
-4
15
```

## 2.12. Thứ tự ưu tiên

Từ cao xuống thấp (rút gọn): `()` → `++ -- ! ~` (một ngôi) → `* / %` → `+ -` → `<< >> >>>` → `< <= > >= instanceof` → `== !=` → `&` → `^` → `|` → `&&` → `||` → `?:` → `= += ...`. Khi không chắc, **thêm ngoặc**.

## 2.13. Kiểu bọc (wrapper) và boxing

Mỗi kiểu nguyên thuỷ có **lớp bọc**: `Integer`, `Long`, `Double`, `Boolean`, `Character`, `Byte`, `Short`, `Float`. Cần khi dùng với collections (`List<Integer>`, không phải `List<int>`) hoặc khi cần giá trị `null`. Java tự **boxing** (đóng gói) và **unboxing** (mở gói):

```java
import java.util.*;

public class Main {
    public static void main(String[] args) {
        Integer a = 5;               // boxing
        int b = a + 1;               // unboxing
        List<Integer> ds = new ArrayList<>();
        ds.add(10);
        ds.add(20);
        int tong = 0;
        for (int x : ds) tong += x;
        System.out.println(b + " " + tong);

        System.out.println(Integer.parseInt("123") + 1);
        System.out.println(Double.parseDouble("2.5") * 2);
        System.out.println(Integer.toString(255, 16) + " " + Integer.toHexString(255));
        System.out.println(Integer.valueOf(127) == Integer.valueOf(127));    // true (bộ nhớ đệm -128..127)
        Integer p = 1000, q = 1000;
        System.out.println(p.equals(q));                                       // so sánh giá trị: đúng cách
        System.out.println(Integer.compare(3, 7));
        System.out.println(Integer.MAX_VALUE + " " + Integer.sum(2, 3));
    }
}
```

```text
6 30
124
5.0
ff ff
true
true
-1
2147483647 5
```

> **Bẫy:** so sánh hai đối tượng bọc bằng `==` so **tham chiếu** (có đúng chỉ trong khoảng cache nhỏ). Luôn dùng `.equals()` cho đối tượng. Bài học này quay lại ở Chương 5 và 6.

`Integer.parseInt("abc")` ném `NumberFormatException` (Chương 10).

## 2.14. Lớp `Math`

```java
public class Main {
    public static void main(String[] args) {
        System.out.println(Math.max(3, 8) + " " + Math.min(3, 8));
        System.out.println(Math.abs(-5) + " " + Math.pow(2, 10) + " " + Math.sqrt(144));
        System.out.println(Math.round(2.5) + " " + Math.round(-2.5) + " " + Math.round(2.4));
        System.out.println(Math.floor(-2.1) + " " + Math.ceil(-2.1));
        System.out.println(Math.hypot(3, 4));
        System.out.printf("%.4f %.4f%n", Math.sin(Math.PI / 6), Math.toDegrees(Math.atan(1)));
        System.out.println(Math.floorDiv(-7, 2));
        System.out.println(Math.clamp(15, 0, 10));     // Java 21
    }
}
```

```text
8 3
5 1024.0 12.0
3 -2 2
-3.0 -2.0
5.0
0.5000 45.0000
-4
10
```

`Math.random()` cho số thực trong [0, 1); nên dùng `java.util.Random` hoặc `ThreadLocalRandom` (Chương 9).

## 2.15. Đọc dữ liệu: `Scanner`

```java
import java.util.Scanner;

public class Main {
    public static void main(String[] args) {
        Scanner in = new Scanner(System.in);
        System.out.print("Tên: ");
        String ten = in.nextLine();
        System.out.print("Tuổi: ");
        int tuoi = in.nextInt();
        System.out.println("Chào " + ten + ", sang năm bạn " + (tuoi + 1));
    }
}
```

Khi chạy, gõ `Lan` rồi Enter, gõ `19` rồi Enter; màn hình hiện:

```console
Tên: Lan
Tuổi: 19
Chào Lan, sang năm bạn 20
```

Lưu ý: sau `nextInt()` còn lại dấu xuống dòng; nếu sau đó gọi `nextLine()` bạn nhận chuỗi rỗng — gọi thêm một `in.nextLine()` để bỏ nó. Với chương trình lớn, `BufferedReader` nhanh hơn (Chương 12).

## Tóm tắt

- 8 kiểu nguyên thuỷ; mặc định `int` và `double`; `long` cần hậu tố `L`, `float` cần `f`.
- Biến phải gán trước khi đọc; `final` cho hằng; `var` cho suy luận kiểu cục bộ.
- Chia nguyên cắt phần thập phân; tràn số quay vòng; không so sánh `double` bằng `==`.
- Mở rộng kiểu tự động, thu hẹp phải ép `(int)`.
- `&&`/`||` đoản mạch; `?:` chọn giá trị; wrapper dùng `.equals()`.

## Bài tập

1. Đổi 1 000 000 giây ra "ngày giờ phút giây".
2. Cho `int a = 7, b = 2;` in `a / b`, `a % b`, `(double) a / b`, `a / (double) b`.
3. Giải thích vì sao `byte b = 10; b = b + 1;` lỗi còn `b += 1;` thì không.
4. In hệ nhị phân, bát phân, thập lục phân của 2026.

[Chương sau: Điều khiển luồng](docs-java-03-dieu-khien.md)
