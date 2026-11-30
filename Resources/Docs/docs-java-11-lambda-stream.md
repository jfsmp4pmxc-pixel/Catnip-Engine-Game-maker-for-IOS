# Chương 11: Lambda, tham chiếu phương thức, Stream và Optional

Java 8 mang đến lập trình theo phong cách **hàm** (functional): truyền hành vi như dữ liệu bằng **lambda**, và xử lý tập dữ liệu bằng **Stream** theo kiểu "dây chuyền".

## 11.1. Lambda

**Lambda** là hàm ngắn không tên: `(tham_số) -> biểu_thức` hoặc `(tham_số) -> { khối lệnh; }`. Nó dùng được ở bất kỳ chỗ nào cần một **functional interface** (interface có đúng một phương thức trừu tượng — Chương 7).

```java
import java.util.*;
import java.util.function.*;

public class Main {
    public static void main(String[] args) {
        Runnable r = () -> System.out.println("chạy!");
        r.run();

        Function<Integer, Integer> binhPhuong = x -> x * x;
        BiFunction<Integer, Integer, Integer> cong = (a, b) -> a + b;
        Predicate<String> rong = s -> s.isEmpty();
        Supplier<String> nguon = () -> "giá trị";
        Consumer<String> in = s -> System.out.println("in: " + s);
        UnaryOperator<String> hoa = String::toUpperCase;

        System.out.println(binhPhuong.apply(7) + " " + cong.apply(2, 3));
        System.out.println(rong.test("") + " " + rong.test("a"));
        in.accept(nguon.get());
        System.out.println(hoa.apply("java"));

        // kết hợp hàm
        Function<Integer, Integer> congMot = x -> x + 1;
        System.out.println(binhPhuong.andThen(congMot).apply(5));     // (5*5)+1
        System.out.println(binhPhuong.compose(congMot).apply(5));     // (5+1)*(5+1)
        Predicate<Integer> duong = x -> x > 0, chan = x -> x % 2 == 0;
        System.out.println(duong.and(chan).test(4) + " " + duong.negate().test(4));
    }
}
```

```text
chạy!
49 5
true false
in: giá trị
JAVA
26
36
true false
```

Các functional interface chuẩn (`java.util.function`):

| Interface | Phương thức | Ý nghĩa |
|-----------|-------------|---------|
| `Function<T,R>` | `R apply(T)` | biến đổi |
| `BiFunction<T,U,R>` | `R apply(T,U)` | biến đổi hai đối số |
| `Predicate<T>` | `boolean test(T)` | kiểm tra điều kiện |
| `Consumer<T>` | `void accept(T)` | tiêu thụ (tác dụng phụ) |
| `Supplier<T>` | `T get()` | sinh giá trị |
| `UnaryOperator<T>` | `T apply(T)` | biến đổi cùng kiểu |
| `BinaryOperator<T>` | `T apply(T,T)` | gộp hai giá trị cùng kiểu |

Có bản cho kiểu nguyên thuỷ để tránh boxing: `IntFunction`, `IntPredicate`, `IntUnaryOperator`, `ToIntFunction`...

### Biến được "bắt" (capture)

Lambda dùng được biến cục bộ bên ngoài nhưng chúng phải là **`final` hoặc "hiệu dụng final"** (không bị gán lại):

```java
import java.util.*;

public class Main {
    public static void main(String[] args) {
        int heSo = 3;                                  // không gán lại → hiệu dụng final
        List<Integer> kq = new ArrayList<>();
        List.of(1, 2, 3).forEach(x -> kq.add(x * heSo));
        System.out.println(kq);

        int dem = 0;
        // List.of(1, 2).forEach(x -> dem++);          // lỗi: dem bị sửa trong lambda
        int[] demMang = {0};                           // cách lách: mảng một phần tử (hoặc AtomicInteger)
        List.of(1, 2).forEach(x -> demMang[0]++);
        System.out.println(demMang[0]);
    }
}
```

```text
[3, 6, 9]
2
```

## 11.2. Tham chiếu phương thức

Khi lambda chỉ gọi một phương thức có sẵn, viết gọn bằng `::`:

| Dạng | Ví dụ | Tương đương lambda |
|------|-------|--------------------|
| Phương thức static | `Integer::parseInt` | `s -> Integer.parseInt(s)` |
| Phương thức của đối tượng cụ thể | `System.out::println` | `x -> System.out.println(x)` |
| Phương thức của kiểu (đối tượng đầu tiên là chủ) | `String::length` | `s -> s.length()` |
| Constructor | `ArrayList::new` | `() -> new ArrayList<>()` |

```java
import java.util.*;
import java.util.function.*;

public class Main {
    public static void main(String[] args) {
        List<String> ds = List.of("3", "1", "2");
        ds.forEach(System.out::print);
        System.out.println();

        Function<String, Integer> parse = Integer::parseInt;
        Supplier<List<String>> tao = ArrayList::new;
        List<String> moi = tao.get();
        moi.add("x");
        System.out.println(parse.apply("40") + 2 + " " + moi);
    }
}
```

```text
312
42 [x]
```

## 11.3. Stream

**Stream** là chuỗi phần tử được xử lý qua một **đường ống** (pipeline): *nguồn* → các phép **trung gian** (lọc, biến đổi) → một phép **kết thúc** (gom, đếm, in). Stream **không lưu dữ liệu** và **không sửa nguồn**; nó được tính **lười** (chỉ chạy khi có phép kết thúc) và chỉ dùng **một lần**.

```java
import java.util.*;
import java.util.stream.*;

public class Main {
    public static void main(String[] args) {
        List<Integer> so = List.of(5, 2, 8, 1, 9, 4, 7);

        List<Integer> ketQua = so.stream()
                .filter(x -> x % 2 == 1)          // giữ số lẻ
                .map(x -> x * x)                  // bình phương
                .sorted()                         // sắp tăng dần
                .collect(Collectors.toList());    // phép kết thúc: gom lại
        System.out.println(ketQua);

        System.out.println(so.stream().mapToInt(Integer::intValue).sum());
        System.out.println(so.stream().count());
        System.out.println(so.stream().max(Integer::compare).get());
        System.out.println(so.stream().anyMatch(x -> x > 8) + " " + so.stream().allMatch(x -> x > 0));
        System.out.println(so.stream().skip(2).limit(3).toList());      // toList(): Java 16+
        System.out.println(so.stream().reduce(0, Integer::sum));
        System.out.println(so.stream().mapToInt(x -> x).average().orElse(0));
    }
}
```

```text
[1, 25, 49, 81]
36
7
9
true true
[8, 1, 9]
36
5.142857142857143
```

### Tạo stream

```java
import java.util.*;
import java.util.stream.*;

public class Main {
    public static void main(String[] args) {
        System.out.println(Stream.of("a", "b", "c").collect(Collectors.joining("-")));
        System.out.println(Arrays.stream(new int[]{3, 1, 2}).sorted().boxed().toList());
        System.out.println(IntStream.rangeClosed(1, 5).sum());            // 1..5
        System.out.println(IntStream.range(0, 5).mapToObj(i -> "#" + i).toList());
        System.out.println(Stream.iterate(1, x -> x * 2).limit(8).toList());   // vô hạn → cắt bằng limit
        System.out.println("hello".chars().mapToObj(c -> (char) c).toList());
        System.out.println(Stream.generate(() -> "z").limit(3).collect(Collectors.joining()));
    }
}
```

```text
a-b-c
[1, 2, 3]
15
[#0, #1, #2, #3, #4]
[1, 2, 4, 8, 16, 32, 64, 128]
[h, e, l, l, o]
zzz
```

### Các phép thường dùng

| Trung gian | Ý nghĩa |
|-----------|---------|
| `filter(pred)` | giữ phần tử thoả điều kiện |
| `map(f)` | biến đổi từng phần tử |
| `flatMap(f)` | biến mỗi phần tử thành stream rồi nối phẳng |
| `distinct()`, `sorted()`, `limit(n)`, `skip(n)` | loại trùng, sắp, cắt |
| `peek(c)` | xem (để gỡ lỗi) |

| Kết thúc | Ý nghĩa |
|----------|---------|
| `collect(...)`, `toList()` | gom kết quả |
| `forEach(c)` | duyệt (tác dụng phụ) |
| `count`, `sum`, `min`, `max`, `average` | thống kê |
| `reduce` | gộp thành một giá trị |
| `anyMatch/allMatch/noneMatch`, `findFirst/findAny` | kiểm tra, tìm |

## 11.4. Stream trên đối tượng

```java
import java.util.*;
import java.util.stream.*;

record SV(String ten, String lop, double diem) { }

public class Main {
    public static void main(String[] args) {
        List<SV> ds = List.of(
            new SV("An", "A1", 8.0), new SV("Bình", "A2", 6.5),
            new SV("Cường", "A1", 9.0), new SV("Dũng", "A2", 7.5), new SV("Em", "A1", 5.0));

        System.out.println(ds.stream().filter(s -> s.diem() >= 7)
            .map(SV::ten).collect(Collectors.joining(", ")));

        System.out.println(ds.stream().sorted(Comparator.comparingDouble(SV::diem).reversed())
            .limit(2).map(SV::ten).toList());

        System.out.println(ds.stream().mapToDouble(SV::diem).average().orElse(0));

        Optional<SV> thap = ds.stream().min(Comparator.comparingDouble(SV::diem));
        System.out.println(thap.map(SV::ten).orElse("?"));
    }
}
```

```text
An, Cường, Dũng
[Cường, An]
7.2
Em
```

## 11.5. `Collectors`: gom nhóm, phân vùng, thống kê

```java
import java.util.*;
import java.util.stream.*;

record SV(String ten, String lop, double diem) { }

public class Main {
    public static void main(String[] args) {
        List<SV> ds = List.of(
            new SV("An", "A1", 8.0), new SV("Bình", "A2", 6.5),
            new SV("Cường", "A1", 9.0), new SV("Dũng", "A2", 7.5), new SV("Em", "A1", 5.0));

        Map<String, List<String>> theoLop = ds.stream().collect(
            Collectors.groupingBy(SV::lop, TreeMap::new, Collectors.mapping(SV::ten, Collectors.toList())));
        System.out.println(theoLop);

        Map<String, Double> tbLop = ds.stream().collect(
            Collectors.groupingBy(SV::lop, TreeMap::new, Collectors.averagingDouble(SV::diem)));
        System.out.println(tbLop);

        Map<String, Long> dem = ds.stream().collect(
            Collectors.groupingBy(SV::lop, TreeMap::new, Collectors.counting()));
        System.out.println(dem);

        Map<Boolean, List<String>> dat = ds.stream().collect(
            Collectors.partitioningBy(s -> s.diem() >= 7, Collectors.mapping(SV::ten, Collectors.toList())));
        System.out.println(dat);

        Map<String, Double> bangDiem = ds.stream().collect(Collectors.toMap(SV::ten, SV::diem));
        System.out.println(new TreeMap<>(bangDiem));

        DoubleSummaryStatistics tk = ds.stream().mapToDouble(SV::diem).summaryStatistics();
        System.out.printf("min=%.1f max=%.1f avg=%.2f n=%d%n", tk.getMin(), tk.getMax(), tk.getAverage(), tk.getCount());
    }
}
```

```text
{A1=[An, Cường, Em], A2=[Bình, Dũng]}
{A1=7.333333333333333, A2=7.0}
{A1=3, A2=2}
{false=[Bình, Em], true=[An, Cường, Dũng]}
{An=8.0, Bình=6.5, Cường=9.0, Dũng=7.5, Em=5.0}
min=5.0 max=9.0 avg=7.20 n=5
```

`toMap` ném lỗi nếu có **khoá trùng** — truyền thêm hàm gộp: `toMap(k, v, (a, b) -> a)`.

## 11.6. `flatMap` và đếm tần suất

```java
import java.util.*;
import java.util.stream.*;

public class Main {
    public static void main(String[] args) {
        List<String> dong = List.of("a b a", "b c", "a");
        Map<String, Long> tanSuat = dong.stream()
            .flatMap(d -> Arrays.stream(d.split(" ")))        // gộp mọi từ thành một stream
            .collect(Collectors.groupingBy(w -> w, TreeMap::new, Collectors.counting()));
        System.out.println(tanSuat);

        List<List<Integer>> long2 = List.of(List.of(1, 2), List.of(3), List.of());
        System.out.println(long2.stream().flatMap(List::stream).map(x -> x * 10).toList());
    }
}
```

```text
{a=3, b=2, c=1}
[10, 20, 30]
```

## 11.7. Stream song song và lưu ý

`list.parallelStream()` hoặc `stream.parallel()` chia việc cho nhiều lõi. Chỉ có ích với dữ liệu **lớn** và phép tính **nặng, độc lập**; với dữ liệu nhỏ thường chậm hơn. Lambda trong stream song song **không được** sửa trạng thái chung.

**Khi nào dùng vòng `for`, khi nào dùng stream?** Stream đọc rất rõ với chuỗi "lọc – biến đổi – gom". Vòng lặp tốt hơn khi cần `break` sớm phức tạp, thay đổi trạng thái, hoặc xử lý ngoại lệ checked. Đừng nhồi quá nhiều bước vào một chuỗi khó đọc — tách ra biến trung gian có tên.

## 11.8. `Optional`

`Optional<T>` là hộp chứa **một giá trị hoặc rỗng**; dùng làm kiểu trả về thay cho `null`, buộc người gọi nghĩ đến trường hợp "không có".

```java
import java.util.*;

public class Main {
    static Optional<String> timTen(Map<Integer, String> db, int id) {
        return Optional.ofNullable(db.get(id));
    }

    public static void main(String[] args) {
        Map<Integer, String> db = Map.of(1, "Lan", 2, "An");

        Optional<String> a = timTen(db, 1);
        Optional<String> b = timTen(db, 9);

        System.out.println(a.isPresent() + " " + b.isEmpty());
        System.out.println(a.get());                                // chỉ get khi chắc chắn có
        System.out.println(b.orElse("không rõ"));
        System.out.println(b.orElseGet(() -> "tạo mặc định"));
        System.out.println(a.map(String::toUpperCase).orElse("-"));
        System.out.println(b.map(String::toUpperCase).orElse("-"));
        a.ifPresent(t -> System.out.println("có " + t));
        b.ifPresentOrElse(t -> System.out.println("có " + t), () -> System.out.println("trống"));
        System.out.println(a.filter(t -> t.startsWith("X")).isPresent());

        try {
            b.orElseThrow(() -> new NoSuchElementException("không tìm thấy id 9"));
        } catch (NoSuchElementException e) {
            System.out.println(e.getMessage());
        }
    }
}
```

```text
true true
Lan
không rõ
tạo mặc định
LAN
-
có Lan
trống
false
không tìm thấy id 9
```

Nguyên tắc: dùng `Optional` cho **giá trị trả về**; không dùng cho trường của lớp hay tham số phương thức; tránh `get()` không kiểm tra.

## Tóm tắt

- **Lambda** `(a, b) -> ...` dùng cho functional interface; biến bắt phải hiệu dụng final; `::` để tham chiếu phương thức.
- **Stream**: nguồn → `filter/map/sorted/...` → `collect/forEach/reduce/...`; lười, dùng một lần, không sửa nguồn.
- `Collectors.groupingBy / partitioningBy / toMap / joining / counting`.
- **Optional** thay `null` ở giá trị trả về: `map`, `orElse`, `ifPresent`.

## Bài tập

1. Từ `List<String>`, lấy các từ dài hơn 3 ký tự, viết hoa, bỏ trùng, sắp xếp, nối bằng dấu phẩy.
2. Tính tổng bình phương các số chẵn trong 1..100 bằng `IntStream`.
3. Nhóm danh sách từ theo chữ cái đầu và đếm số từ mỗi nhóm.
4. Viết `Optional<Integer> timSoDauTienChiaHet(List<Integer>, int)`.

[Chương sau: File và I/O](docs-java-12-file-io.md)
