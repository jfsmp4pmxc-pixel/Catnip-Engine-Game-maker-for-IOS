# Chương 12: File và nhập/xuất (I/O)

Java có hai API chính: **`java.nio.file`** (`Path`, `Files` — hiện đại, nên dùng) và **`java.io`** (luồng `InputStream/OutputStream`, `Reader/Writer` — cổ điển, vẫn rất phổ biến). Mọi thao tác I/O có thể ném `IOException` (checked, Chương 10), và tài nguyên phải được đóng bằng **try-with-resources**.

> Các ví dụ dưới đây ghi vào **thư mục tạm** để chạy được ở mọi nơi.

## 12.1. `Path` và `Files`

`Path` biểu diễn đường dẫn; `Files` chứa các hàm tiện ích thao tác trên chúng.

```java
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.List;

public class Main {
    public static void main(String[] args) throws IOException {
        Path thuMuc = Files.createTempDirectory("vidu");
        Path f = thuMuc.resolve("ghichu.txt");            // ghép đường dẫn
        System.out.println(f.getFileName());

        // Ghi cả file (UTF-8)
        Files.writeString(f, "Dòng 1\nDòng 2\nXin chào\n", StandardCharsets.UTF_8);

        // Đọc cả file
        String noiDung = Files.readString(f);
        System.out.println(noiDung.length());

        // Đọc từng dòng
        List<String> dong = Files.readAllLines(f);
        System.out.println(dong.size() + " dòng, dòng cuối: " + dong.get(dong.size() - 1));

        // Thêm vào cuối
        Files.writeString(f, "Dòng 4\n", StandardOpenOption.APPEND);
        System.out.println(Files.readAllLines(f).size());

        System.out.println(Files.exists(f) + " " + Files.size(f) + " " + Files.isDirectory(thuMuc));

        Path ban = thuMuc.resolve("copy.txt");
        Files.copy(f, ban, StandardCopyOption.REPLACE_EXISTING);
        Files.move(ban, thuMuc.resolve("doiTen.txt"));
        System.out.println(Files.exists(ban));

        Files.delete(f);
        Files.delete(thuMuc.resolve("doiTen.txt"));
        Files.delete(thuMuc);
    }
}
```

```text
ghichu.txt
23
3 dòng, dòng cuối: Xin chào
4
true 34 true
false
```

(`Files.size` tính theo **byte**: chữ có dấu UTF-8 chiếm nhiều byte nên lớn hơn số ký tự.)

**Luôn chỉ rõ bộ mã hoá** (UTF-8) khi đọc/ghi văn bản để chương trình chạy giống nhau trên mọi máy. Các hàm `readString`/`writeString` mặc định là UTF-8.

## 12.2. Đọc file lớn theo dòng

`readAllLines` nạp hết vào bộ nhớ. Với file lớn, dùng `Files.lines` (stream **lười**, phải đóng) hoặc `BufferedReader`:

```java
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.stream.Stream;

public class Main {
    public static void main(String[] args) throws IOException {
        Path f = Files.createTempFile("so", ".txt");
        Files.write(f, java.util.List.of("10", "20", "abc", "30"));

        try (Stream<String> s = Files.lines(f)) {                  // đóng stream để đóng file
            System.out.println(s.filter(l -> l.matches("\\d+")).mapToInt(Integer::parseInt).sum());
        }

        try (BufferedReader r = Files.newBufferedReader(f, StandardCharsets.UTF_8)) {
            String dong;
            int n = 0;
            while ((dong = r.readLine()) != null) n++;
            System.out.println(n + " dòng");
        }

        try (BufferedWriter w = Files.newBufferedWriter(f, StandardCharsets.UTF_8)) {
            w.write("một");
            w.newLine();
            w.write("hai");
        }
        System.out.println(Files.readAllLines(f));
        Files.delete(f);
    }
}
```

```text
60
4 dòng
[một, hai]
```

## 12.3. API cổ điển `java.io`

- **Luồng byte:** `InputStream` / `OutputStream` (`FileInputStream`, `FileOutputStream`, `BufferedInputStream`...) cho dữ liệu nhị phân.
- **Luồng ký tự:** `Reader` / `Writer` (`FileReader`, `FileWriter`, `BufferedReader`, `PrintWriter`...) cho văn bản.
- **`File`**: lớp đường dẫn cũ; hãy ưu tiên `Path`.

```java
import java.io.*;
import java.nio.charset.StandardCharsets;

public class Main {
    public static void main(String[] args) throws IOException {
        File f = File.createTempFile("bin", ".dat");

        try (DataOutputStream out = new DataOutputStream(new BufferedOutputStream(new FileOutputStream(f)))) {
            out.writeInt(2026);
            out.writeDouble(3.5);
            out.writeUTF("Xin chào");
        }
        System.out.println(f.length() + " byte");

        try (DataInputStream in = new DataInputStream(new BufferedInputStream(new FileInputStream(f)))) {
            System.out.println(in.readInt() + " " + in.readDouble() + " " + in.readUTF());
        }

        try (PrintWriter pw = new PrintWriter(f, StandardCharsets.UTF_8)) {
            pw.println("Dòng A");
            pw.printf("%d + %d = %d%n", 2, 3, 5);
        }
        try (BufferedReader br = new BufferedReader(new InputStreamReader(new FileInputStream(f), StandardCharsets.UTF_8))) {
            System.out.println(br.readLine() + " | " + br.readLine());
        }
        f.delete();
    }
}
```

```text
23 byte
2026 3.5 Xin chào
Dòng A | 2 + 3 = 5
```

Thứ tự lồng nhau là "trang trí" (decorator): luồng gốc (`FileInputStream`) → thêm đệm (`Buffered...`) → thêm khả năng đọc kiểu dữ liệu (`DataInputStream`). Luôn **thêm bộ đệm** cho I/O để nhanh hơn nhiều.

## 12.4. Duyệt thư mục

```java
import java.io.IOException;
import java.nio.file.*;
import java.util.stream.*;

public class Main {
    public static void main(String[] args) throws IOException {
        Path goc = Files.createTempDirectory("cay");
        Files.createDirectories(goc.resolve("a/b"));
        Files.writeString(goc.resolve("x.txt"), "1");
        Files.writeString(goc.resolve("a/y.java"), "2");
        Files.writeString(goc.resolve("a/b/z.java"), "3");

        try (Stream<Path> s = Files.walk(goc)) {                // duyệt đệ quy
            System.out.println(s.filter(Files::isRegularFile)
                .map(p -> goc.relativize(p).toString().replace('\\', '/'))
                .sorted().collect(Collectors.toList()));
        }

        try (DirectoryStream<Path> ds = Files.newDirectoryStream(goc, "*.txt")) {   // một cấp, theo mẫu
            for (Path p : ds) System.out.println(p.getFileName());
        }

        try (Stream<Path> s = Files.walk(goc)) {                // xoá cây: xoá con trước cha
            s.sorted(java.util.Comparator.reverseOrder()).forEach(p -> p.toFile().delete());
        }
        System.out.println(Files.exists(goc));
    }
}
```

```text
[a/b/z.java, a/y.java, x.txt]
x.txt
false
```

## 12.5. Đọc dữ liệu từ bàn phím: `Scanner` và `BufferedReader`

```java
import java.io.*;
import java.util.Scanner;

public class Main {
    public static void main(String[] args) throws IOException {
        // Scanner: tiện, đủ dùng cho bài tập
        Scanner in = new Scanner("12 3.5 xin\nmột dòng đầy đủ");   // nguồn có thể là chuỗi/file/System.in
        int n = in.nextInt();
        double d = in.nextDouble();
        String w = in.next();
        in.nextLine();                         // bỏ phần còn lại của dòng
        String dong = in.nextLine();
        System.out.println(n + " " + d + " " + w + " | " + dong);

        // BufferedReader: nhanh hơn, dùng khi đầu vào lớn
        BufferedReader br = new BufferedReader(new StringReader("3\n10 20 30"));
        int k = Integer.parseInt(br.readLine().trim());
        String[] p = br.readLine().trim().split("\\s+");
        int tong = 0;
        for (int i = 0; i < k; i++) tong += Integer.parseInt(p[i]);
        System.out.println(tong);
    }
}
```

```text
12 3.5 xin | một dòng đầy đủ
60
```

Với `System.in` bạn dùng `new Scanner(System.in)` hoặc `new BufferedReader(new InputStreamReader(System.in))`.

## 12.6. Tuần tự hoá đối tượng và JSON

**Java serialization** (`implements Serializable`, `ObjectOutputStream`) ghi đối tượng thành byte nhưng **kém an toàn** và dễ vỡ khi đổi lớp — tránh dùng để trao đổi dữ liệu. Để lưu cấu hình/dữ liệu, ưu tiên định dạng văn bản (**JSON**, properties) với thư viện như Jackson hoặc Gson (thêm qua Maven/Gradle, Chương 14).

Cấu hình đơn giản kiểu `key=value` có sẵn lớp `Properties`:

```java
import java.io.*;
import java.util.*;

public class Main {
    public static void main(String[] args) throws IOException {
        Properties p = new Properties();
        p.setProperty("ten", "Catnip");
        p.setProperty("phienBan", "1.0");

        StringWriter sw = new StringWriter();
        p.store(sw, null);                                  // ghi ra bất kỳ Writer
        Properties q = new Properties();
        q.load(new StringReader(sw.toString()));
        System.out.println(q.getProperty("ten") + " " + q.getProperty("phienBan") + " " + q.getProperty("khac", "mặc định"));
    }
}
```

```text
Catnip 1.0 mặc định
```

## 12.7. Cổng chuẩn: `System.out`, `System.err`, `System.in`

- `System.out`: xuất chuẩn; `System.err`: xuất lỗi (đi luồng riêng, có thể chuyển hướng độc lập).
- `System.exit(mãThoát)` kết thúc chương trình (0 = thành công).
- `System.getenv("TEN")` đọc biến môi trường; `System.getProperty("user.dir")` thư mục hiện tại.

## 12.8. Thực hành tốt khi làm việc với file

1. Dùng `Path`/`Files`, UTF-8 rõ ràng, try-with-resources.
2. Đường dẫn ghép bằng `resolve`, đừng nối chuỗi với `"/"` hay `"\\"`.
3. File lớn: đọc dòng-từng-dòng (stream/BufferedReader), không `readAllLines`.
4. Ghi an toàn: ghi vào file tạm rồi `Files.move(..., ATOMIC_MOVE)` để không hỏng file cũ nếu giữa chừng bị lỗi.
5. Kiểm tra `IOException` và báo lỗi cụ thể (tên file, nguyên nhân).

## Tóm tắt

- `Files.readString/writeString/readAllLines/lines/copy/move/delete/walk` với `Path`.
- `BufferedReader/Writer`, `PrintWriter`, `Data*Stream` cho truy cập luồng; luôn đóng bằng try-with-resources.
- `Scanner` cho nhập liệu đơn giản, `BufferedReader` cho khối lượng lớn.
- Tránh Java serialization cho lưu trữ lâu dài; dùng JSON/Properties.

## Bài tập

1. Đọc file văn bản, đếm số dòng, số từ và từ xuất hiện nhiều nhất.
2. Sao chép một thư mục (đệ quy) sang nơi khác bằng `Files.walk`.
3. Viết chương trình ghi lại nhật ký (`log.txt`) thêm một dòng kèm thời gian mỗi lần chạy.
4. Đọc file CSV đơn giản (`ten,diem`) và in danh sách sắp theo điểm giảm dần.

[Chương sau: Đa luồng](docs-java-13-da-luong.md)
