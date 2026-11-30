# Chương 3: Điều khiển luồng

Chương trình thực tế cần **quyết định** (rẽ nhánh) và **lặp lại**. Java có `if`, `switch`, `while`, `do-while`, `for` và `for-each`, cùng `break`, `continue`, `return`.

## 3.1. `if` / `else if` / `else`

```java
public class Main {
    public static void main(String[] args) {
        int diem = 7;
        if (diem >= 9) {
            System.out.println("Xuất sắc");
        } else if (diem >= 7) {
            System.out.println("Khá");
        } else if (diem >= 5) {
            System.out.println("Trung bình");
        } else {
            System.out.println("Yếu");
        }
    }
}
```

```text
Khá
```

Điều kiện **phải là `boolean`** (Java không coi số khác 0 là đúng). Luôn dùng `{ }` kể cả khi nhánh chỉ có một lệnh — tránh lỗi khi thêm lệnh sau này.

> Lỗi kinh điển ở các ngôn ngữ khác `if (x = 5)` bị Java chặn vì `x = 5` là `int`, không phải `boolean`. Nhưng với `boolean b`, `if (b = true)` vẫn biên dịch được và luôn đúng — hãy viết `if (b)`.

## 3.2. Toán tử `?:`

```java
public class Main {
    public static void main(String[] args) {
        int a = 12, b = 20;
        int lon = a > b ? a : b;
        System.out.println(lon);
        System.out.println(a % 2 == 0 ? "a chẵn" : "a lẻ");
    }
}
```

```text
20
a chẵn
```

## 3.3. `switch` — dạng truyền thống

`switch` so sánh một biểu thức (`int`, `char`, `String`, `enum`, và wrapper) với các `case`:

```java
public class Main {
    public static void main(String[] args) {
        int thu = 3;
        switch (thu) {
            case 2:
                System.out.println("Thứ hai");
                break;
            case 3:
                System.out.println("Thứ ba");
                break;
            case 7:
            case 8:
                System.out.println("Cuối tuần");
                break;
            default:
                System.out.println("Không hợp lệ");
        }
    }
}
```

```text
Thứ ba
```

**Thiếu `break`** thì chạy "rơi" sang `case` kế tiếp (fall-through) — thường là lỗi, đôi khi cố ý (như `case 7: case 8:`).

## 3.4. `switch` hiện đại (Java 14+)

Dạng **mũi tên** `->`: không rơi xuống, không cần `break`, và `switch` có thể là **biểu thức** trả về giá trị:

```java
public class Main {
    enum Mau { DO, XANH, VANG }

    public static void main(String[] args) {
        int thang = 2;
        int soNgay = switch (thang) {
            case 1, 3, 5, 7, 8, 10, 12 -> 31;
            case 4, 6, 9, 11 -> 30;
            case 2 -> 28;
            default -> throw new IllegalArgumentException("tháng sai");
        };
        System.out.println(soNgay);

        Mau m = Mau.XANH;
        String ten = switch (m) {
            case DO -> "đỏ";
            case XANH -> "xanh";
            case VANG -> "vàng";          // enum đủ giá trị thì không cần default
        };
        System.out.println(ten);

        String s = "mot";
        int so = switch (s) {
            case "mot" -> 1;
            case "hai" -> 2;
            default -> {                  // nhiều lệnh: khối + yield
                System.out.println("không biết " + s);
                yield 0;
            }
        };
        System.out.println(so);
    }
}
```

```text
28
xanh
1
```

Điểm hay: với `switch` biểu thức trên `enum`, nếu bạn thêm hằng số vào `enum` mà quên xử lý, trình biên dịch báo lỗi — rất an toàn.

### Pattern matching cho `switch` (Java 21)

```java
public class Main {
    static String mota(Object o) {
        return switch (o) {
            case null -> "null";
            case Integer i when i > 100 -> "số nguyên lớn " + i;
            case Integer i -> "số nguyên " + i;
            case String s -> "chuỗi dài " + s.length();
            case int[] mang -> "mảng " + mang.length + " số";
            default -> "khác: " + o;
        };
    }

    public static void main(String[] args) {
        System.out.println(mota(5));
        System.out.println(mota(500));
        System.out.println(mota("xin chào"));
        System.out.println(mota(new int[]{1, 2, 3}));
        System.out.println(mota(3.5));
        System.out.println(mota(null));
    }
}
```

```text
số nguyên 5
số nguyên lớn 500
chuỗi dài 8
mảng 3 số
khác: 3.5
null
```

`case Kiểu tên` vừa kiểm tra kiểu vừa gán biến; `when` thêm điều kiện (guard). Tính năng này cần Java 21.

## 3.5. Vòng lặp `while`

Kiểm tra điều kiện **trước** mỗi lần lặp:

```java
public class Main {
    public static void main(String[] args) {
        int n = 5;
        long giaiThua = 1;
        while (n > 1) {
            giaiThua *= n;
            n--;
        }
        System.out.println(giaiThua);
    }
}
```

```text
120
```

## 3.6. `do ... while`

Thân chạy **ít nhất một lần**; điều kiện kiểm tra sau:

```java
public class Main {
    public static void main(String[] args) {
        int i = 10;
        do {
            System.out.println("i = " + i);
            i++;
        } while (i < 5);       // sai ngay từ đầu nhưng thân vẫn chạy một lần
    }
}
```

```text
i = 10
```

## 3.7. `for`

```text
for (khởi_tạo; điều_kiện; bước_nhảy) { thân }
```

```java
public class Main {
    public static void main(String[] args) {
        for (int i = 1; i <= 5; i++) {
            System.out.print(i + " ");
        }
        System.out.println();

        int tong = 0;
        for (int i = 1; i <= 100; i++) tong += i;
        System.out.println(tong);

        for (int i = 10; i > 0; i -= 3) System.out.print(i + " ");
        System.out.println();

        for (int i = 0, j = 10; i < j; i += 3, j -= 3) {   // nhiều biến
            System.out.print("(" + i + "," + j + ") ");
        }
        System.out.println();
    }
}
```

```text
1 2 3 4 5 
5050
10 7 4 1 
(0,10) (3,7) 
```

Quy ước đếm từ 0 và dùng `<` (`i < n`) khớp với chỉ số mảng và tránh lỗi lệch một (off-by-one).

## 3.8. `for-each`

Duyệt từng phần tử của mảng hoặc collection mà không cần chỉ số:

```java
import java.util.List;

public class Main {
    public static void main(String[] args) {
        int[] diem = {8, 6, 9, 7};
        int tong = 0;
        for (int d : diem) tong += d;
        System.out.println("TB = " + (double) tong / diem.length);

        for (String ten : List.of("An", "Bình", "Cường")) {
            System.out.print(ten + " ");
        }
        System.out.println();
    }
}
```

```text
TB = 7.5
An Bình Cường 
```

Biến lặp `d` là **bản sao** của phần tử (với kiểu nguyên thuỷ): gán `d = 0` không đổi mảng. Cần sửa phần tử hoặc cần chỉ số thì dùng `for` thường.

## 3.9. `break`, `continue`, nhãn

```java
public class Main {
    public static void main(String[] args) {
        for (int i = 1; i < 10; i++) {
            if (i % 2 == 0) continue;     // bỏ qua số chẵn
            if (i == 7) break;            // thoát vòng
            System.out.print(i + " ");
        }
        System.out.println();

        // break có nhãn: thoát khỏi vòng ngoài
        ngoai:
        for (int a = 1; a <= 3; a++) {
            for (int b = 1; b <= 3; b++) {
                if (a * b == 4) break ngoai;
                System.out.print(a * b + " ");
            }
        }
        System.out.println();
    }
}
```

```text
1 3 5 
1 2 3 2 
```

`break`/`continue` mặc định chỉ tác động vòng **trong cùng**; thêm nhãn (`break ngoai;`) để thoát vòng bao ngoài. Nhãn ít khi cần — thường đưa vòng lặp vào phương thức rồi `return` sẽ rõ hơn.

## 3.10. Vòng lặp lồng nhau

```java
public class Main {
    public static void main(String[] args) {
        for (int a = 2; a <= 4; a++) {
            for (int b = 1; b <= 5; b++) {
                System.out.printf("%3d", a * b);
            }
            System.out.println();
        }
        for (int dong = 1; dong <= 4; dong++) {
            System.out.println("*".repeat(dong));     // String.repeat: Java 11+
        }
    }
}
```

```text
  2  4  6  8 10
  3  6  9 12 15
  4  8 12 16 20
*
**
***
****
```

## 3.11. Bài toán mẫu

```java
public class Main {
    static boolean nguyenTo(int n) {
        if (n < 2) return false;
        for (int i = 2; (long) i * i <= n; i++) {
            if (n % i == 0) return false;
        }
        return true;
    }

    public static void main(String[] args) {
        StringBuilder sb = new StringBuilder();
        for (int n = 1; n <= 30; n++) if (nguyenTo(n)) sb.append(n).append(' ');
        System.out.println(sb.toString().trim());

        // FizzBuzz
        for (int i = 1; i <= 15; i++) {
            String s = i % 15 == 0 ? "FizzBuzz"
                     : i % 3 == 0 ? "Fizz"
                     : i % 5 == 0 ? "Buzz" : String.valueOf(i);
            System.out.print(s + " ");
        }
        System.out.println();

        // Dãy Fibonacci < 100
        int a = 0, b = 1;
        while (a < 100) {
            System.out.print(a + " ");
            int c = a + b;
            a = b;
            b = c;
        }
        System.out.println();
    }
}
```

```text
2 3 5 7 11 13 17 19 23 29
1 2 Fizz 4 Buzz Fizz 7 8 Fizz Buzz 11 Fizz 13 14 FizzBuzz 
0 1 1 2 3 5 8 13 21 34 55 89 
```

## 3.12. Số ngẫu nhiên

```java
import java.util.Random;

public class Main {
    public static void main(String[] args) {
        Random r = new Random(42);          // hạt giống cố định → dãy lặp lại được
        for (int i = 0; i < 5; i++) System.out.print(r.nextInt(100) + " ");
        System.out.println();
        System.out.println(r.nextInt(1, 7));       // Java 17+: [1, 7)
    }
}
```

Dùng `new Random()` (không tham số) khi muốn mỗi lần chạy một dãy khác nhau. Kết quả với hạt giống cố định phụ thuộc phiên bản thuật toán nên không in ở đây.

## Tóm tắt

- `if/else` cần điều kiện `boolean`; `?:` cho chọn ngắn.
- `switch` truyền thống cần `break`; **`switch` mũi tên (14+)** là biểu thức, không rơi xuống; Java 21 có pattern matching và `when`.
- `while`, `do-while`, `for`, `for-each`; `break`/`continue`; nhãn để thoát vòng ngoài.

## Bài tập

1. In tất cả số 1–100 chia hết cho cả 4 và 6.
2. Tính tổng chữ số của một số nguyên dương.
3. Dùng `switch` biểu thức đổi số 1–7 thành tên thứ trong tuần.
4. In tam giác Pascal 6 dòng.

[Chương sau: Phương thức](docs-java-04-phuong-thuc.md)
