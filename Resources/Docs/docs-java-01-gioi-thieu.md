# Chương 1: Giới thiệu Java

Chương này giải thích Java là gì, vì sao nó tồn tại, chương trình Java đi từ file `.java` đến kết quả như thế nào, và viết chương trình đầu tiên. Giáo trình dùng **Java 21** (bản hỗ trợ dài hạn), nhưng hầu hết nội dung chạy được từ Java 11 trở lên; phần dùng tính năng mới sẽ ghi rõ.

> **Về dự án Java trong Catnip:** hiện tại loại dự án Java là **trình soạn thảo** (tô màu cú pháp, cây file, GitHub...) kèm giáo trình này. Catnip chưa có nút Chạy cho Java vì iOS không có máy ảo Java (JVM). Bạn có thể soạn code trong Catnip rồi đẩy lên GitHub để chạy bằng GitHub Actions, hoặc chạy trên máy tính/trình biên dịch trực tuyến. Mọi ví dụ trong giáo trình đều đã được biên dịch và chạy thật để bảo đảm kết quả đúng.

## 1.1. Java là gì?

**Java** là ngôn ngữ lập trình hướng đối tượng, ra đời năm 1995 tại Sun Microsystems (nay thuộc Oracle) do James Gosling cùng nhóm phát triển. Triết lý nổi tiếng: **"Viết một lần, chạy mọi nơi"** (Write Once, Run Anywhere).

Đặc điểm chính:

- **Biên dịch ra bytecode, chạy trên JVM.** Mã nguồn không dịch thẳng ra mã máy của từng CPU mà ra **bytecode** — một dạng mã trung gian. Bytecode chạy trên **máy ảo Java** (JVM, Java Virtual Machine) có sẵn cho Windows, macOS, Linux, Android... Cùng một file `.class` chạy được ở mọi nơi có JVM.
- **Kiểu tĩnh, mạnh.** Mỗi biến có kiểu cố định, lỗi kiểu bị bắt ngay khi biên dịch.
- **Hướng đối tượng.** Hầu như mọi thứ nằm trong **lớp** (class). (Chương 6–8.)
- **Tự quản lý bộ nhớ.** **Garbage collector** (bộ dọn rác) tự thu hồi đối tượng không còn dùng — bạn không `free`/`delete` như C/C++, và không có con trỏ số học nên tránh được cả một họ lỗi.
- **Thư viện chuẩn khổng lồ.** Chuỗi, tập hợp, file, mạng, đa luồng, thời gian, đồ hoạ... đều có sẵn.
- **Đa luồng tích hợp sẵn** (Chương 13).

Java dùng ở rất nhiều nơi: ứng dụng doanh nghiệp (Spring), backend, **Android** (cùng Kotlin), công cụ build (Gradle, Maven), dữ liệu lớn (Hadoop, Spark, Kafka), và game (Minecraft bản Java, thư viện LibGDX, jMonkeyEngine).

## 1.2. JDK, JRE, JVM

Ba chữ viết tắt hay lẫn lộn:

| Tên | Là gì | Dùng để |
|-----|-------|---------|
| **JVM** | Máy ảo thực thi bytecode | Chạy chương trình |
| **JRE** | JVM + thư viện chuẩn | Chạy (không dịch) chương trình |
| **JDK** | JRE + trình biên dịch `javac` + công cụ (`jar`, `javadoc`, `jshell`...) | **Phát triển** chương trình |

Muốn lập trình, cài **JDK**. Các bản phổ biến miễn phí: Eclipse Temurin, Oracle OpenJDK, Amazon Corretto, Microsoft Build of OpenJDK. Kiểm tra cài đặt:

```text
$ java -version
openjdk version "21.0.x" ...
$ javac -version
javac 21.0.x
```

## 1.3. Quy trình: viết → biên dịch → chạy

```text
Hello.java  ──javac──►  Hello.class  ──java──►  kết quả
 (mã nguồn)            (bytecode)            (JVM thực thi)
```

1. **Viết** mã nguồn vào file có đuôi `.java`.
2. **Biên dịch** bằng `javac Hello.java` → sinh `Hello.class` (bytecode). Lỗi cú pháp/kiểu bị báo ở bước này.
3. **Chạy** bằng `java Hello` (tên lớp, **không** có `.class`).

Từ Java 11, file một lớp đơn giản chạy thẳng không cần `javac` riêng: `java Hello.java` (JVM tự biên dịch trong bộ nhớ). Rất tiện cho thử nghiệm.

Java cũng có **JShell** (từ Java 9): môi trường gõ lệnh chạy ngay (REPL) để thử biểu thức mà không cần tạo lớp.

## 1.4. Chương trình đầu tiên

```java
public class Main {
    public static void main(String[] args) {
        System.out.println("Xin chào, Java!");
    }
}
```

```text
Xin chào, Java!
```

Giải thích từng phần:

- `public class Main { ... }` — khai báo một **lớp** tên `Main`. Trong Java, mã phải nằm trong lớp. Với lớp `public`, **tên file phải trùng tên lớp**: lớp `Main` nằm trong `Main.java`.
- `public static void main(String[] args)` — **phương thức `main`**, điểm bắt đầu của chương trình. Chữ ký này phải đúng từng chữ:
  - `public`: JVM (bên ngoài) gọi được;
  - `static`: gọi được mà không cần tạo đối tượng;
  - `void`: không trả về giá trị;
  - `String[] args`: mảng đối số dòng lệnh.
- `System.out.println("...")` — in một dòng ra màn hình rồi xuống dòng. `System.out` là luồng xuất chuẩn; `println` = "print line".
- Mỗi câu lệnh kết thúc bằng **dấu chấm phẩy** `;`. Khối lệnh bao bằng `{ }`.

> **Java phân biệt chữ hoa/thường:** `main`, `Main`, `MAIN` là ba tên khác nhau; `String` khác `string`.

Từ **Java 21** có tính năng xem trước (preview) cho phép viết chương trình ngắn hơn (không cần `public class`, `String[] args`...), nhưng giáo trình dùng dạng chuẩn vì đó là dạng bạn sẽ gặp ở mọi code thực tế.

## 1.5. `print`, `println`, `printf`

```java
public class Main {
    public static void main(String[] args) {
        System.out.print("Không xuống dòng. ");
        System.out.println("Có xuống dòng.");
        System.out.println(2 + 3);
        System.out.println("2 + 3 = " + (2 + 3));
        System.out.printf("Pi ≈ %.2f, tuổi %d, tên %s%n", Math.PI, 20, "Lan");
    }
}
```

```text
Không xuống dòng. Có xuống dòng.
5
2 + 3 = 5
Pi ≈ 3.14, tuổi 20, tên Lan
```

- `print` không xuống dòng; `println` xuống dòng.
- Toán tử `+` với chuỗi là **nối chuỗi**. `"2 + 3 = " + (2 + 3)` cần ngoặc để cộng số trước; nếu bỏ ngoặc sẽ ra `2 + 3 = 23`.
- `printf` in theo **định dạng**: `%d` số nguyên, `%f` số thực (`%.2f` hai chữ số thập phân), `%s` chuỗi, `%n` xuống dòng (đúng cho mọi hệ điều hành), `%x` hệ 16, `%b` boolean, `%c` ký tự, `%,d` nhóm hàng nghìn.

```java
public class Main {
    public static void main(String[] args) {
        System.out.printf("%5d|%-5d|%05d%n", 42, 42, 42);
        System.out.printf("%,d%n", 1234567);
        System.out.printf("%8.3f|%x|%b%n", 3.14159, 255, true);
        System.out.println(String.format("%s có %d điểm", "An", 9));
    }
}
```

```text
   42|42   |00042
1,234,567
   3.142|ff|true
An có 9 điểm
```

Số trước dấu chấm là độ rộng tối thiểu; `-` căn trái; `0` đệm số 0.

## 1.6. Chú thích

```java
// Chú thích một dòng
/* Chú thích
   nhiều dòng */
/**
 * Chú thích tài liệu (Javadoc): công cụ javadoc biến nó thành trang HTML.
 * @param x giá trị đầu vào
 */
```

Viết chú thích để giải thích **vì sao**, không phải lặp lại **cái gì** mà code đã nói.

## 1.7. Quy ước đặt tên

Java có quy ước rất thống nhất:

| Thứ | Quy ước | Ví dụ |
|-----|---------|-------|
| Lớp, interface, enum, record | `PascalCase` | `SinhVien`, `DanhSach` |
| Phương thức, biến | `camelCase` | `tinhTong`, `soLuong` |
| Hằng số (`static final`) | `UPPER_SNAKE_CASE` | `MAX_SIZE` |
| Gói (package) | chữ thường, thường theo tên miền ngược | `com.vidu.game` |

Tên chỉ gồm chữ, số, `_`, `$`; không bắt đầu bằng số; không trùng từ khoá (`class`, `int`, `new`...).

## 1.8. Gói (package) và import

Lớp được nhóm vào **gói** để tránh trùng tên. Khai báo ở đầu file: `package com.vidu.game;`. Dùng lớp từ gói khác thì `import`:

```java
import java.util.ArrayList;     // một lớp
import java.util.*;             // mọi lớp trong gói (không đệ quy sang gói con)

public class Main {
    public static void main(String[] args) {
        ArrayList<String> ds = new ArrayList<>();
        ds.add("a");
        System.out.println(ds);
    }
}
```

```text
[a]
```

Gói `java.lang` (chứa `String`, `Math`, `System`, `Integer`...) được import **tự động**. Thư mục của dự án khớp với tên gói: file `com/vidu/game/Main.java` thuộc gói `com.vidu.game`.

## 1.9. Cấu trúc một dự án nhỏ

```text
MyProject/
 └─ src/
     └─ com/vidu/
         ├─ Main.java
         └─ Tien.java
```

Biên dịch toàn bộ: `javac -d out $(find src -name "*.java")`, chạy: `java -cp out com.vidu.Main`. Dự án lớn dùng **Maven** hoặc **Gradle** để quản lý thư viện và build (Chương 14).

## 1.10. Các lỗi thường gặp ở người mới

| Thông báo | Nguyên nhân |
|-----------|-------------|
| `error: ';' expected` | thiếu dấu chấm phẩy |
| `error: class X is public, should be declared in a file named X.java` | tên file không khớp tên lớp public |
| `error: cannot find symbol` | gõ sai tên biến/phương thức, quên import, hoặc quên khai báo |
| `error: incompatible types` | gán sai kiểu (ví dụ chuỗi vào `int`) |
| `Error: Could not find or load main class X` | sai tên lớp khi chạy, hoặc sai thư mục |
| `Exception in thread "main" ...` | lỗi lúc chạy (Chương 10); đọc dòng đầu và dòng `at ...` đầu tiên |

Hãy luôn đọc **thông báo lỗi đầu tiên** — các lỗi sau thường chỉ là hệ quả.

## Tóm tắt

- Java biên dịch ra bytecode chạy trên JVM; cài **JDK** để phát triển.
- Quy trình: `javac X.java` → `java X`.
- Mọi mã nằm trong lớp; điểm vào là `public static void main(String[] args)`.
- `System.out.println/print/printf`; `+` nối chuỗi; chú thích `//`, `/* */`, `/** */`.
- `PascalCase` cho lớp, `camelCase` cho biến/phương thức, `UPPER_SNAKE` cho hằng.

## Bài tập

1. Viết chương trình in ra tên và lớp của bạn trên hai dòng.
2. Dùng `printf` in bảng 3 dòng gồm tên và điểm, cột tên rộng 10 ký tự canh trái, điểm canh phải với một chữ số thập phân.
3. Cố tình bỏ một dấu `;`, đổi tên file khác tên lớp... và đọc thông báo lỗi của `javac`.

[Chương sau: Biến, kiểu dữ liệu và toán tử](docs-java-02-bien-kieu-toan-tu.md)
