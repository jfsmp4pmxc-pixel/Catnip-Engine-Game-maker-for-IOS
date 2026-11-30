# Chương 14: Java hiện đại, công cụ và hệ sinh thái

## 14.1. Java đã đổi thế nào qua các phiên bản

Java ra phiên bản mới **mỗi 6 tháng**; một số là **LTS** (hỗ trợ dài hạn): 8, 11, 17, 21, 25. Tính năng đáng biết:

| Phiên bản | Tính năng nổi bật |
|-----------|-------------------|
| **8** (2014) | lambda, stream, `Optional`, `java.time`, `default` method |
| **9** | module (`module-info.java`), `List.of/Set.of/Map.of`, JShell |
| **10** | `var` cho biến cục bộ |
| **11** (LTS) | `String.isBlank/strip/lines/repeat`, `Files.readString`, chạy trực tiếp `java File.java` |
| **14–16** | `switch` biểu thức (14), text block (15), `record` và `instanceof` pattern (16) |
| **17** (LTS) | `sealed`, `Random` mới, bộ sinh số tốt hơn |
| **21** (LTS) | luồng ảo, pattern matching cho `switch`, record pattern, `SequencedCollection` |
| **22+** | unnamed variable `_`, chương trình `main` gọn (preview), stream gatherers... |

Khi bắt đầu dự án mới, chọn **JDK LTS mới nhất** (21 hoặc 25).

### Các tính năng hiện đại hay dùng

```java
import java.util.*;

public class Main {
    sealed interface Bieuthuc permits So, Cong, Nhan { }
    record So(int v) implements Bieuthuc { }
    record Cong(Bieuthuc a, Bieuthuc b) implements Bieuthuc { }
    record Nhan(Bieuthuc a, Bieuthuc b) implements Bieuthuc { }

    static int tinh(Bieuthuc e) {
        return switch (e) {
            case So s -> s.v();
            case Cong(var a, var b) -> tinh(a) + tinh(b);
            case Nhan(var a, var b) -> tinh(a) * tinh(b);
        };
    }

    public static void main(String[] args) {
        // (2 + 3) * 4
        Bieuthuc e = new Nhan(new Cong(new So(2), new So(3)), new So(4));
        System.out.println(tinh(e));

        var ds = new ArrayList<>(List.of(3, 1, 2));
        System.out.println(ds.getFirst() + " " + ds.getLast() + " " + ds.reversed());   // Java 21: SequencedCollection
    }
}
```

```text
20
3 2 [2, 1, 3]
```

Ví dụ trên vừa là bộ tính biểu thức hoàn chỉnh: `sealed` + `record` + `switch` pattern tạo mô hình dữ liệu đại số rất gọn.

## 14.2. Biên dịch, đóng gói, chạy từ dòng lệnh

Cấu trúc thư mục chuẩn:

```text
du-an/
 ├─ src/com/vidu/Main.java
 └─ src/com/vidu/Tien.java
```

```text
# biên dịch tất cả file nguồn vào thư mục out
javac -d out src/com/vidu/*.java

# chạy lớp có main
java -cp out com.vidu.Main

# đóng gói JAR chạy được (có khai báo lớp chính)
jar --create --file ung-dung.jar --main-class com.vidu.Main -C out .
java -jar ung-dung.jar

# chạy nhanh một file đơn (Java 11+)
java Main.java
```

**Classpath** (`-cp`) là danh sách thư mục/JAR mà JVM tìm lớp. Thư viện bên thứ ba là các file `.jar`; thêm vào classpath: `java -cp "out:lib/*" com.vidu.Main` (Windows dùng `;` thay `:`).

Công cụ khác trong JDK: `javadoc` (sinh tài liệu từ chú thích `/** */`), `jshell` (REPL), `jdb` (gỡ lỗi), `jlink`/`jpackage` (đóng gói bản chạy kèm JVM), `jcmd`/`jstack` (chẩn đoán).

## 14.3. Maven và Gradle

Dự án thực tế dùng **công cụ build** để quản lý thư viện phụ thuộc, biên dịch, kiểm thử, đóng gói.

**Maven** — cấu hình bằng `pom.xml`:

```xml
<project xmlns="http://maven.apache.org/POM/4.0.0">
  <modelVersion>4.0.0</modelVersion>
  <groupId>com.vidu</groupId>
  <artifactId>ung-dung</artifactId>
  <version>1.0</version>

  <properties>
    <maven.compiler.release>21</maven.compiler.release>
    <project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>
  </properties>

  <dependencies>
    <dependency>
      <groupId>org.junit.jupiter</groupId>
      <artifactId>junit-jupiter</artifactId>
      <version>5.10.2</version>
      <scope>test</scope>
    </dependency>
  </dependencies>
</project>
```

Cấu trúc: mã nguồn ở `src/main/java`, test ở `src/test/java`. Lệnh: `mvn compile`, `mvn test`, `mvn package` (ra JAR trong `target/`), `mvn clean`.

**Gradle** — cấu hình bằng `build.gradle(.kts)`, nhanh và linh hoạt hơn (là công cụ chính của Android):

```text
plugins { id("application") }
repositories { mavenCentral() }
dependencies { testImplementation("org.junit.jupiter:junit-jupiter:5.10.2") }
application { mainClass.set("com.vidu.Main") }
java { toolchain { languageVersion.set(JavaLanguageVersion.of(21)) } }
tasks.test { useJUnitPlatform() }
```

Lệnh: `gradle build`, `gradle test`, `gradle run`. Thư viện được tải từ **Maven Central** theo toạ độ `groupId:artifactId:version`.

## 14.4. Kiểm thử đơn vị với JUnit 5

Kiểm thử tự động bắt lỗi sớm và cho phép sửa code mạnh dạn. Khung chuẩn là **JUnit 5**:

```java
// src/main/java/com/vidu/Tinh.java
package com.vidu;

public class Tinh {
    public static int ucln(int a, int b) { return b == 0 ? a : ucln(b, a % b); }
}
```

```java
// src/test/java/com/vidu/TinhTest.java
package com.vidu;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class TinhTest {
    @Test
    void uclnCuaHaiSoThuong() {
        assertEquals(12, Tinh.ucln(48, 36));
    }

    @Test
    void uclnVoiKhong() {
        assertEquals(5, Tinh.ucln(5, 0));
    }

    @Test
    void nemLoiKhiSai() {
        assertThrows(ArithmeticException.class, () -> { int x = 1 / 0; });
    }
}
```

Chạy bằng `mvn test` hoặc `gradle test`. Thói quen tốt: mỗi test kiểm **một** hành vi, đặt tên mô tả, test độc lập nhau, dùng giá trị biên (0, rỗng, âm, rất lớn).

## 14.5. Annotation (chú thích mã)

**Annotation** (`@Tên`) gắn siêu dữ liệu vào lớp/phương thức/trường. Bạn đã gặp `@Override`, `@FunctionalInterface`, `@Test`. Có thể tự định nghĩa và đọc lúc chạy bằng **reflection**:

```java
import java.lang.annotation.*;
import java.lang.reflect.Method;

@Retention(RetentionPolicy.RUNTIME)           // giữ lại lúc chạy để reflection đọc được
@Target(ElementType.METHOD)
@interface Lenh {
    String ten();
}

public class Main {
    @Lenh(ten = "chao") public void chao() { System.out.println("Xin chào!"); }
    @Lenh(ten = "tam-biet") public void tamBiet() { System.out.println("Tạm biệt!"); }
    public void khongPhaiLenh() { }

    public static void main(String[] args) throws Exception {
        Main m = new Main();
        for (String yeuCau : new String[]{"tam-biet", "chao"}) {
            for (Method pt : Main.class.getDeclaredMethods()) {
                Lenh l = pt.getAnnotation(Lenh.class);
                if (l != null && l.ten().equals(yeuCau)) pt.invoke(m);
            }
        }
    }
}
```

```text
Tạm biệt!
Xin chào!
```

Reflection cho phép chương trình xem và gọi lớp/phương thức theo tên lúc chạy — nền tảng của các framework (Spring, JUnit, Jackson). Mạnh nhưng chậm và mất an toàn kiểu lúc biên dịch; dùng khi viết thư viện/framework, ít cần trong ứng dụng thường.

## 14.6. Ghi log

`System.out.println` ổn cho bài tập nhỏ; ứng dụng thật dùng **thư viện log** với mức độ (`TRACE < DEBUG < INFO < WARN < ERROR`), thời gian, định dạng, ghi ra file:

```java
import java.util.logging.*;

public class Main {
    private static final Logger LOG = Logger.getLogger(Main.class.getName());

    public static void main(String[] args) {
        LOG.setLevel(Level.FINE);
        LOG.info("Khởi động ứng dụng");
        try {
            Integer.parseInt("x");
        } catch (NumberFormatException e) {
            LOG.log(Level.WARNING, "Không đọc được số", e);
        }
    }
}
```

`java.util.logging` có sẵn trong JDK; thực tế nhiều dự án dùng **SLF4J + Logback**. Không bao giờ log mật khẩu hoặc dữ liệu nhạy cảm.

## 14.7. JVM, bộ nhớ và hiệu năng

- **Heap** chứa đối tượng, do GC quản lý; **stack** mỗi luồng chứa biến cục bộ và lời gọi.
- Cỡ heap: `java -Xms256m -Xmx2g ...` (khởi đầu / tối đa).
- Bộ dọn rác hiện đại: **G1** (mặc định), **ZGC** (độ trễ cực thấp).
- JVM dùng **JIT** biên dịch bytecode "nóng" ra mã máy khi chạy nên Java **khởi động chậm nhưng chạy lâu thì nhanh**.
- Đo đạc trước khi tối ưu: dùng profiler (JFR – Java Flight Recorder, VisualVM) thay vì đoán. "Tối ưu sớm là gốc rễ của mọi tai hoạ."
- Mẹo cơ bản: dùng đúng cấu trúc dữ liệu, `StringBuilder` trong vòng lặp, tránh tạo đối tượng không cần thiết trong vòng nóng, dùng kiểu nguyên thuỷ khi hiệu năng quan trọng.

## 14.8. Phong cách mã và thực hành tốt

- Theo quy ước đặt tên (Chương 1), thụt lề 4 dấu cách, mỗi lớp một file, dòng không quá ~100–120 ký tự.
- Ưu tiên **bất biến** (`final`, `record`), **composition**, lập trình theo **interface**.
- Phương thức ngắn, làm một việc; tên rõ nghĩa hơn chú thích.
- Đừng bắt ngoại lệ rồi bỏ qua; đừng trả/nhận `null` bừa bãi (dùng `Optional`, `Objects.requireNonNull`).
- Dùng công cụ tĩnh: **Checkstyle**, **SpotBugs**, **Error Prone**; IDE (IntelliJ IDEA, Eclipse, VS Code + Extension Pack for Java) tự gợi ý.
- Viết test; dùng hệ thống quản lý phiên bản (Git).

## 14.9. Chạy Java khi chưa có JDK trên máy (dùng Catnip)

Catnip hiện là trình soạn thảo cho Java (chưa có nút Chạy). Bạn có thể:

1. Soạn code trong dự án Java của Catnip, rồi **đẩy lên GitHub** (⋯ → Công cụ → GitHub).
2. Thêm workflow **GitHub Actions** để biên dịch và chạy mỗi lần đẩy. Tạo file `.github/workflows/java.yml` (bật "Hiện file/thư mục ẩn" trong Cài đặt để sửa ngay trong Catnip):

```yaml
name: Java
on:
  push:
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '21'
      - name: Biên dịch
        run: |
          mkdir -p out
          javac -encoding UTF-8 -d out $(find . -name "*.java")
      - name: Chạy
        run: java -cp out Main
```

3. Mở **GitHub → Runs** trong Catnip để xem log (tab "Báo lỗi" lọc riêng các dòng lỗi) và tải artifact nếu workflow có xuất JAR.

Nếu dùng Maven/Gradle, thay hai bước cuối bằng `mvn -B package` hoặc `gradle build`.

## Tóm tắt

- Dùng JDK LTS mới (21+); biết các tính năng hiện đại: `var`, `record`, `sealed`, text block, `switch` pattern, luồng ảo.
- `javac`/`java`/`jar` cho dự án nhỏ; **Maven/Gradle** cho dự án thật; thư viện ở Maven Central.
- Kiểm thử bằng JUnit 5; log bằng thư viện log; đo trước khi tối ưu.
- Có thể chạy Java từ Catnip gián tiếp qua GitHub Actions.

## Bài tập

1. Tạo dự án Maven nhỏ có một lớp tiện ích và ba test JUnit; chạy `mvn test`.
2. Viết annotation `@CanThan` đánh dấu phương thức và in danh sách các phương thức được đánh dấu bằng reflection.
3. Thêm workflow GitHub Actions cho dự án Java của bạn và xem kết quả trong Catnip.

[Chương sau: Thực hành — game và bài tập](docs-java-15-thuc-hanh.md)
