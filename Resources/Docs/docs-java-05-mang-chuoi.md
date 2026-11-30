# Chương 5: Mảng và chuỗi

## 5.1. Mảng

**Mảng** (array) là dãy phần tử cùng kiểu, kích thước **cố định** sau khi tạo, đánh số từ 0. Mảng là **đối tượng** (nằm trên heap, biến giữ tham chiếu).

```java
import java.util.Arrays;

public class Main {
    public static void main(String[] args) {
        int[] a = new int[5];              // 5 phần tử, mặc định 0
        int[] diem = {8, 6, 9, 7, 10};     // khởi tạo trực tiếp
        String[] ten = new String[2];      // mặc định null
        boolean[] co = new boolean[3];     // mặc định false

        a[0] = 100;
        System.out.println(a[0] + " " + diem[4] + " " + ten[0] + " " + co[1]);
        System.out.println(diem.length);   // length là thuộc tính, không có ngoặc

        int tong = 0;
        for (int i = 0; i < diem.length; i++) tong += diem[i];
        System.out.println(tong);
        System.out.println(Arrays.toString(diem));
    }
}
```

```text
100 10 null false
5
40
[8, 6, 9, 7, 10]
```

Truy cập ngoài biên (`diem[5]`) ném `ArrayIndexOutOfBoundsException` — Java **luôn kiểm tra biên**, không âm thầm ghi bậy như C/C++.

`System.out.println(diem)` in ra địa chỉ kiểu `[I@1b6d3586`, không phải nội dung; dùng `Arrays.toString`.

## 5.2. Lớp tiện ích `Arrays`

```java
import java.util.Arrays;

public class Main {
    public static void main(String[] args) {
        int[] v = {5, 2, 9, 1, 7};

        Arrays.sort(v);
        System.out.println(Arrays.toString(v));
        System.out.println(Arrays.binarySearch(v, 7));      // chỉ dùng khi mảng đã sắp xếp

        int[] b = Arrays.copyOf(v, 3);                      // 3 phần tử đầu
        int[] c = Arrays.copyOfRange(v, 1, 4);              // [1, 4)
        System.out.println(Arrays.toString(b) + " " + Arrays.toString(c));

        int[] d = new int[4];
        Arrays.fill(d, 7);
        System.out.println(Arrays.toString(d));

        System.out.println(Arrays.equals(v, new int[]{1, 2, 5, 7, 9}));   // so sánh nội dung
        System.out.println(v == b);                                       // so tham chiếu
        System.out.println(Arrays.stream(v).sum() + " " + Arrays.stream(v).max().getAsInt());

        Integer[] s = {3, 1, 2};
        Arrays.sort(s, java.util.Collections.reverseOrder());             // sắp giảm dần cần kiểu bọc
        System.out.println(Arrays.toString(s));
    }
}
```

```text
[1, 2, 5, 7, 9]
3
[1, 2, 5] [2, 5, 7]
[7, 7, 7, 7]
true
false
24 9
[3, 2, 1]
```

`==` giữa hai mảng so **tham chiếu**; muốn so nội dung dùng `Arrays.equals`. Gán `int[] b = a;` **không sao chép** mảng, chỉ thêm một tên cho cùng mảng.

## 5.3. Mảng nhiều chiều

Mảng hai chiều thực chất là **mảng của mảng** (hàng có thể độ dài khác nhau — mảng răng cưa):

```java
import java.util.Arrays;

public class Main {
    public static void main(String[] args) {
        int[][] luoi = new int[3][4];
        for (int y = 0; y < luoi.length; y++)
            for (int x = 0; x < luoi[y].length; x++)
                luoi[y][x] = y * 4 + x;

        for (int[] hang : luoi) System.out.println(Arrays.toString(hang));

        int[][] rangCua = new int[3][];
        for (int i = 0; i < rangCua.length; i++) rangCua[i] = new int[i + 1];
        rangCua[2][1] = 5;
        System.out.println(Arrays.deepToString(rangCua));

        int[][] ma = {{1, 2}, {3, 4}};
        System.out.println(ma[1][0]);
    }
}
```

```text
[0, 1, 2, 3]
[4, 5, 6, 7]
[8, 9, 10, 11]
[[0], [0, 0], [0, 5, 0]]
3
```

`luoi[y][x]`: chỉ số đầu là hàng (y), chỉ số sau là cột (x). Dùng `Arrays.deepToString` để in mảng nhiều chiều.

## 5.4. Chuỗi `String`

`String` là đối tượng chuỗi ký tự **bất biến** (immutable): mọi thao tác "sửa" thực ra tạo chuỗi mới.

```java
public class Main {
    public static void main(String[] args) {
        String s = "Xin chào";
        String t = s.toUpperCase();
        System.out.println(s + " | " + t);          // s không đổi
        System.out.println(s.length() + " " + s.charAt(0));
        System.out.println(s + " Java " + 2026);    // nối
        s = s + "!";                                // gán lại: s trỏ sang chuỗi mới
        System.out.println(s);
    }
}
```

```text
Xin chào | XIN CHÀO
8 X
Xin chào Java 2026
Xin chào!
```

Chuỗi Java là **UTF-16**: chữ tiếng Việt có dấu thường là 1 `char`, nên `length()` đếm đúng số chữ (khác C++ đếm byte). Ngoại lệ là emoji và một số ký tự hiếm chiếm 2 `char` (cặp thay thế); dùng `codePointCount` khi cần chính xác.

### So sánh chuỗi: `equals`, không phải `==`

```java
public class Main {
    public static void main(String[] args) {
        String a = "java";
        String b = "java";
        String c = new String("java");
        System.out.println(a == b);              // true: cùng chuỗi trong bộ nhớ chuỗi hằng
        System.out.println(a == c);              // false: đối tượng khác
        System.out.println(a.equals(c));         // true: so nội dung — cách ĐÚNG
        System.out.println("JAVA".equalsIgnoreCase(a));
        System.out.println("apple".compareTo("banana"));     // âm: apple đứng trước
        System.out.println("b".compareTo("a"));              // 1
    }
}
```

```text
true
false
true
true
-1
1
```

`==` so **tham chiếu** (hai biến có cùng đối tượng không), `equals` so **nội dung**. Luôn dùng `equals` cho chuỗi. Nếu một chuỗi có thể là `null`, viết `"hằng".equals(x)` để tránh `NullPointerException`, hoặc `Objects.equals(a, b)`.

### Các phương thức chuỗi thường dùng

```java
public class Main {
    public static void main(String[] args) {
        String s = "  Học Java thật vui  ";
        System.out.println("[" + s.trim() + "]");             // bỏ khoảng trắng hai đầu
        System.out.println("[" + s.strip() + "]");            // như trim, hiểu Unicode (Java 11)
        String t = s.strip();
        System.out.println(t.substring(4));                   // từ vị trí 4
        System.out.println(t.substring(4, 8));                // [4, 8)
        System.out.println(t.indexOf("Java") + " " + t.indexOf('z') + " " + t.lastIndexOf('a'));
        System.out.println(t.contains("thật") + " " + t.startsWith("Học") + " " + t.endsWith("vui"));
        System.out.println(t.replace("vui", "hay"));
        System.out.println(t.toLowerCase());
        System.out.println(t.isEmpty() + " " + "   ".isBlank());
        System.out.println(String.valueOf(3.5) + String.valueOf(true));
        System.out.println("ab".repeat(3));
        System.out.println(String.join(", ", "a", "b", "c"));
        System.out.println("a,b,,c".split(",").length);
        for (String p : "một hai  ba".split("\\s+")) System.out.print("<" + p + ">");
        System.out.println();
        System.out.println(t.chars().filter(Character::isUpperCase).count());
        System.out.println(new StringBuilder("abc").reverse());
    }
}
```

```text
[Học Java thật vui]
[Học Java thật vui]
Java thật vui
Java
4 -1 7
true true true
Học Java thật hay
học java thật vui
false true
3.5true
ababab
a, b, c
4
<một><hai><ba>
2
cba
```

`indexOf` trả `-1` khi không thấy. `split` nhận **biểu thức chính quy** (regex): `"\\s+"` = một hoặc nhiều khoảng trắng. Ký tự đặc biệt (`.`, `|`, `+`...) phải thoát: `s.split("\\.")`.

## 5.5. `StringBuilder`

Vì `String` bất biến, nối chuỗi trong vòng lặp tạo vô số chuỗi tạm — chậm. **`StringBuilder`** là chuỗi **có thể sửa**:

```java
public class Main {
    public static void main(String[] args) {
        StringBuilder sb = new StringBuilder();
        for (int i = 1; i <= 5; i++) {
            sb.append(i);
            if (i < 5) sb.append(", ");
        }
        System.out.println(sb);
        sb.insert(0, "[").append("]");
        System.out.println(sb);
        sb.setCharAt(1, '9');
        sb.deleteCharAt(sb.length() - 1);
        sb.replace(0, 1, "<");
        System.out.println(sb + " " + sb.length());
        System.out.println(sb.reverse());
        String ketQua = sb.toString();         // chuyển về String khi cần
        System.out.println(ketQua.length());
    }
}
```

```text
1, 2, 3, 4, 5
[1, 2, 3, 4, 5]
<9, 2, 3, 4, 5 14
5 ,4 ,3 ,2 ,9<
14
```

Dùng `StringBuilder` khi nối chuỗi trong vòng lặp. (`StringBuffer` giống hệt nhưng đồng bộ hoá cho đa luồng, chậm hơn — hiếm cần.) Với vài phép nối đơn lẻ `a + b + c`, cứ dùng `+` — trình biên dịch tự tối ưu.

## 5.6. Định dạng và khối văn bản

```java
public class Main {
    public static void main(String[] args) {
        String s = String.format("%-8s|%6.2f|%03d", "Lan", 9.5, 7);
        System.out.println(s);
        System.out.println("%s có %d điểm".formatted("An", 9));    // Java 15+

        String json = """
            {
              "ten": "Lan",
              "tuoi": 19
            }
            """;                                                   // text block (Java 15+)
        System.out.print(json);
        System.out.println(json.lines().count());
    }
}
```

```text
Lan     |  9.50|007
An có 9 điểm
{
  "ten": "Lan",
  "tuoi": 19
}
4
```

**Text block** `""" ... """` viết chuỗi nhiều dòng (JSON, SQL, HTML) không cần `\n` và `\"`; thụt lề chung được tự cắt bỏ.

## 5.7. Chuyển đổi chuỗi ↔ số, ký tự

```java
public class Main {
    public static void main(String[] args) {
        int n = Integer.parseInt("123");
        double d = Double.parseDouble("3.14");
        String s = Integer.toString(n * 2);
        System.out.println(n + 1 + " " + d + " " + s);

        char[] cs = "hello".toCharArray();
        java.util.Arrays.sort(cs);
        System.out.println(new String(cs));
        System.out.println((int) "A".charAt(0) + " " + (char) ('a' + 2));
        System.out.println("hello".chars().sum());

        try {
            Integer.parseInt("12a");
        } catch (NumberFormatException e) {
            System.out.println("Không phải số: " + e.getMessage());
        }
    }
}
```

```text
124 3.14 246
ehllo
65 c
532
Không phải số: For input string: "12a"
```

## 5.8. Biểu thức chính quy (regex) cơ bản

Lớp `String` có `matches`, `replaceAll`, `split` dùng regex; lớp `java.util.regex.Pattern`/`Matcher` cho việc phức tạp hơn:

```java
import java.util.regex.*;

public class Main {
    public static void main(String[] args) {
        System.out.println("0912345678".matches("0\\d{9}"));
        System.out.println("a1b22c333".replaceAll("\\d+", "#"));

        Pattern p = Pattern.compile("(\\w+)@(\\w+\\.com)");
        Matcher m = p.matcher("Liên hệ: lan@mail.com, an@site.com");
        while (m.find()) {
            System.out.println(m.group(1) + " tại " + m.group(2));
        }
    }
}
```

```text
true
a#b#c#
lan tại mail.com
an tại site.com
```

Trong chuỗi Java phải viết `\\d` cho regex `\d` (vì `\` là ký tự thoát của chuỗi).

## Tóm tắt

- Mảng: kích thước cố định, chỉ số từ 0, luôn kiểm tra biên; `Arrays.toString/sort/copyOf/fill/equals`.
- `String` bất biến; so nội dung bằng `equals`, không `==`; `StringBuilder` khi nối nhiều lần.
- Text block `"""` cho chuỗi nhiều dòng; `String.format`/`formatted`; `split` và `matches` dùng regex.

## Bài tập

1. Đảo ngược mảng `int[]` tại chỗ, không dùng mảng phụ.
2. Đếm số từ và từ dài nhất của một câu.
3. Kiểm tra hai chuỗi có phải **đảo chữ cái** của nhau không (anagram).
4. Dùng regex kiểm tra một chuỗi có dạng địa chỉ email đơn giản.

[Chương sau: Lớp và đối tượng](docs-java-06-lop-doi-tuong.md)
