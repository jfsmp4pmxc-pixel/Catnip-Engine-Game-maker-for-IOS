# Chương 9: Collections và các lớp tiện ích

**Java Collections Framework** (gói `java.util`) là bộ cấu trúc dữ liệu chuẩn: danh sách, tập hợp, từ điển, hàng đợi. Chúng đều là generic (Chương 8).

```text
Collection
 ├─ List   (có thứ tự, cho trùng)     ArrayList, LinkedList
 ├─ Set    (không trùng)              HashSet, LinkedHashSet, TreeSet
 └─ Queue/Deque (hàng đợi)            ArrayDeque, PriorityQueue, LinkedList
Map (khoá → giá trị, không phải Collection)  HashMap, LinkedHashMap, TreeMap
```

Khai báo biến bằng **interface** (`List`, `Map`), tạo bằng lớp cụ thể: `List<String> ds = new ArrayList<>();` — sau này đổi cài đặt dễ dàng.

## 9.1. `List` và `ArrayList`

```java
import java.util.*;

public class Main {
    public static void main(String[] args) {
        List<String> ds = new ArrayList<>();
        ds.add("cam");
        ds.add("xoài");
        ds.add(1, "ổi");                       // chèn tại vị trí 1
        System.out.println(ds + " size=" + ds.size());

        System.out.println(ds.get(0) + " " + ds.indexOf("xoài") + " " + ds.contains("na"));
        ds.set(0, "CAM");                      // thay phần tử
        ds.remove("ổi");                       // xoá theo giá trị
        ds.remove(0);                          // xoá theo chỉ số
        System.out.println(ds + " " + ds.isEmpty());

        List<Integer> so = new ArrayList<>(List.of(5, 3, 8, 1));
        Collections.sort(so);
        System.out.println(so);
        so.remove(Integer.valueOf(8));         // xoá GIÁ TRỊ 8 (remove(8) sẽ xoá chỉ số 8!)
        System.out.println(so);
        so.addAll(List.of(7, 7));
        System.out.println(so + " " + so.subList(1, 3));

        for (String s : List.of("a", "b")) System.out.print(s);
        System.out.println();
        so.forEach(x -> System.out.print(x + ";"));
        System.out.println();
        so.removeIf(x -> x == 7);
        System.out.println(so);
    }
}
```

```text
[cam, ổi, xoài] size=3
cam 2 false
[xoài] false
[1, 3, 5, 8]
[1, 3, 5]
[1, 3, 5, 7, 7] [3, 5]
ab
1;3;5;7;7;
[1, 3, 5]
```

- `ArrayList`: mảng co giãn; truy cập `get(i)` nhanh, thêm cuối nhanh, chèn/xoá giữa chậm. **Mặc định dùng nó.**
- `LinkedList`: danh sách liên kết; chèn/xoá đầu cuối nhanh nhưng `get(i)` chậm; ít khi là lựa chọn tốt.
- **Bẫy `remove`** với `List<Integer>`: `remove(int index)` và `remove(Object o)` cùng tên; truyền `Integer.valueOf(8)` để xoá theo giá trị.

### Danh sách bất biến

```java
import java.util.*;

public class Main {
    public static void main(String[] args) {
        List<String> a = List.of("x", "y");          // Java 9+: không sửa được, không cho null
        try {
            a.add("z");
        } catch (UnsupportedOperationException e) {
            System.out.println("List.of không sửa được");
        }
        List<String> b = new ArrayList<>(a);          // bản sao sửa được
        b.add("z");
        System.out.println(b);
        System.out.println(Arrays.asList(1, 2, 3));   // cầu nối mảng → List (kích thước cố định)
    }
}
```

```text
List.of không sửa được
[x, y, z]
[1, 2, 3]
```

Tương tự có `Set.of(...)` và `Map.of(...)`.

### Duyệt và sửa: `ConcurrentModificationException`

Thêm/xoá phần tử của collection **trong khi đang duyệt** bằng for-each gây `ConcurrentModificationException`. Cách đúng: `removeIf`, hoặc dùng `Iterator.remove()`:

```java
import java.util.*;

public class Main {
    public static void main(String[] args) {
        List<Integer> v = new ArrayList<>(List.of(1, 2, 3, 4, 5, 6));
        try {
            for (int x : v) if (x % 2 == 0) v.remove((Integer) x);
        } catch (ConcurrentModificationException e) {
            System.out.println("Không được sửa khi đang for-each");
        }

        v = new ArrayList<>(List.of(1, 2, 3, 4, 5, 6));
        Iterator<Integer> it = v.iterator();
        while (it.hasNext()) if (it.next() % 2 == 0) it.remove();
        System.out.println(v);
    }
}
```

```text
Không được sửa khi đang for-each
[1, 3, 5]
```

## 9.2. `Set` — tập hợp

Không chứa phần tử trùng (dựa trên `equals`/`hashCode`).

| Lớp | Thứ tự | Tốc độ |
|-----|--------|--------|
| `HashSet` | không đảm bảo | O(1) trung bình |
| `LinkedHashSet` | thứ tự chèn | O(1) |
| `TreeSet` | **sắp xếp** | O(log n) |

```java
import java.util.*;

public class Main {
    public static void main(String[] args) {
        Set<Integer> hs = new HashSet<>(List.of(5, 3, 5, 1, 3, 9));
        System.out.println(hs.size() + " " + hs.contains(9));

        Set<String> ls = new LinkedHashSet<>();
        ls.add("c"); ls.add("a"); ls.add("c"); ls.add("b");
        System.out.println(ls);

        TreeSet<Integer> ts = new TreeSet<>(List.of(50, 10, 40, 20));
        System.out.println(ts + " " + ts.first() + " " + ts.last());
        System.out.println(ts.floor(35) + " " + ts.ceiling(35) + " " + ts.headSet(30));

        Set<Integer> a = new TreeSet<>(List.of(1, 2, 3, 4));
        Set<Integer> b = new TreeSet<>(List.of(3, 4, 5));
        Set<Integer> hop = new TreeSet<>(a);   hop.addAll(b);        // hợp
        Set<Integer> giao = new TreeSet<>(a);  giao.retainAll(b);    // giao
        Set<Integer> hieu = new TreeSet<>(a);  hieu.removeAll(b);    // hiệu
        System.out.println(hop + " " + giao + " " + hieu);
    }
}
```

```text
4 true
[c, a, b]
[10, 20, 40, 50] 10 50
20 40 [10, 20]
[1, 2, 3, 4, 5] [3, 4] [1, 2]
```

## 9.3. `Map` — từ điển

Lưu cặp **khoá → giá trị**; khoá không trùng.

| Lớp | Thứ tự khoá |
|-----|-------------|
| `HashMap` | không đảm bảo (nhanh nhất) |
| `LinkedHashMap` | thứ tự chèn |
| `TreeMap` | sắp xếp theo khoá |

```java
import java.util.*;

public class Main {
    public static void main(String[] args) {
        Map<String, Integer> diem = new TreeMap<>();
        diem.put("Lan", 9);
        diem.put("An", 7);
        diem.put("Bình", 8);
        diem.put("An", 8);                              // ghi đè giá trị cũ

        System.out.println(diem);
        System.out.println(diem.get("Lan") + " " + diem.get("Zed"));      // thiếu khoá → null
        System.out.println(diem.getOrDefault("Zed", 0));
        System.out.println(diem.containsKey("An") + " " + diem.containsValue(9));

        for (Map.Entry<String, Integer> e : diem.entrySet()) {
            System.out.print(e.getKey() + "=" + e.getValue() + " ");
        }
        System.out.println();
        diem.forEach((k, v) -> System.out.print(k.charAt(0) + "" + v + " "));
        System.out.println();

        // Đếm tần suất từ
        Map<String, Integer> dem = new TreeMap<>();
        for (String w : "a b a c b a".split(" ")) {
            dem.merge(w, 1, Integer::sum);              // có rồi thì cộng, chưa có thì đặt 1
        }
        System.out.println(dem);

        Map<String, List<Integer>> nhom = new HashMap<>();
        nhom.computeIfAbsent("chan", k -> new ArrayList<>()).add(2);
        nhom.computeIfAbsent("chan", k -> new ArrayList<>()).add(4);
        System.out.println(nhom);

        diem.remove("An");
        diem.putIfAbsent("Dũng", 6);
        diem.replaceAll((k, v) -> v + 1);
        System.out.println(diem);
    }
}
```

```text
{An=8, Bình=8, Lan=9}
9 null
0
true true
An=8 Bình=8 Lan=9 
A8 B8 L9 
{a=3, b=2, c=1}
{chan=[2, 4]}
{Bình=9, Dũng=7, Lan=10}
```

Các phương thức đáng nhớ: `getOrDefault`, `merge`, `computeIfAbsent`, `putIfAbsent`, `entrySet()`. Khoá nên **bất biến** và có `equals`/`hashCode` đúng (record, String, số là lựa chọn tốt).

`EnumMap<K, V>` và `EnumSet<E>` là bản nhanh, gọn cho khoá enum.

## 9.4. `Queue`, `Deque`, ngăn xếp

```java
import java.util.*;

public class Main {
    public static void main(String[] args) {
        Queue<String> q = new ArrayDeque<>();          // hàng đợi FIFO
        q.offer("a"); q.offer("b"); q.offer("c");
        System.out.println(q.peek() + " " + q.poll() + " " + q);

        Deque<Integer> st = new ArrayDeque<>();        // ngăn xếp LIFO: nên dùng Deque thay Stack
        st.push(1); st.push(2); st.push(3);
        System.out.println(st.peek() + " " + st.pop() + " " + st);

        PriorityQueue<Integer> pq = new PriorityQueue<>();     // nhỏ nhất ra trước
        pq.addAll(List.of(5, 1, 4, 2));
        StringBuilder sb = new StringBuilder();
        while (!pq.isEmpty()) sb.append(pq.poll()).append(' ');
        System.out.println(sb.toString().trim());

        PriorityQueue<Integer> lon = new PriorityQueue<>(Comparator.reverseOrder());
        lon.addAll(List.of(5, 1, 4, 2));
        System.out.println(lon.poll());
    }
}
```

```text
a a [b, c]
3 3 [2, 1]
1 2 4 5
5
```

- `offer/poll/peek` trả `null` khi rỗng; `add/remove/element` ném ngoại lệ — chọn theo nhu cầu.
- Lớp `Stack` và `Vector` là cũ, đừng dùng; dùng `ArrayDeque`.

## 9.5. Lớp tiện ích `Collections`

```java
import java.util.*;

public class Main {
    public static void main(String[] args) {
        List<Integer> v = new ArrayList<>(List.of(4, 8, 1, 9, 3));
        Collections.sort(v);
        System.out.println(v + " " + Collections.max(v) + " " + Collections.min(v));
        Collections.reverse(v);
        System.out.println(v);
        Collections.swap(v, 0, 4);
        System.out.println(v);
        Collections.shuffle(v, new Random(1));        // trộn (hạt giống cố định → lặp lại được)
        System.out.println(v.size());
        System.out.println(Collections.frequency(List.of(1, 2, 1, 1), 1));
        System.out.println(Collections.nCopies(3, "ab"));
        List<Integer> khongSua = Collections.unmodifiableList(v);
        System.out.println(khongSua.size());
    }
}
```

```text
[1, 3, 4, 8, 9] 9 1
[9, 8, 4, 3, 1]
[1, 8, 4, 3, 9]
5
3
[ab, ab, ab]
5
```

## 9.6. Chọn collection nào?

| Nhu cầu | Dùng |
|---------|------|
| Danh sách thường | `ArrayList` |
| Tìm nhanh theo khoá | `HashMap` |
| Cần thứ tự chèn | `LinkedHashMap` / `LinkedHashSet` |
| Cần sắp xếp theo khoá | `TreeMap` / `TreeSet` |
| Loại trùng | `HashSet` |
| FIFO / LIFO | `ArrayDeque` |
| Luôn lấy phần tử nhỏ/lớn nhất | `PriorityQueue` |
| Đa luồng | `ConcurrentHashMap`, `CopyOnWriteArrayList` (Chương 13) |

## 9.7. Số lớn: `BigInteger`, `BigDecimal`

```java
import java.math.*;

public class Main {
    public static void main(String[] args) {
        BigInteger f = BigInteger.ONE;
        for (int i = 2; i <= 25; i++) f = f.multiply(BigInteger.valueOf(i));
        System.out.println(f);                                  // 25!, vượt long
        System.out.println(new BigInteger("123456789123456789").pow(2));

        BigDecimal a = new BigDecimal("0.1");
        BigDecimal b = new BigDecimal("0.2");
        System.out.println(a.add(b));                           // chính xác: 0.3
        System.out.println(new BigDecimal("10").divide(new BigDecimal("3"), 5, RoundingMode.HALF_UP));
    }
}
```

```text
15511210043330985984000000
15241578780673678515622620750190521
0.3
3.33333
```

Dùng `BigDecimal` (khởi tạo từ **chuỗi**, không từ `double`) cho tiền tệ.

## 9.8. Ngày giờ: `java.time`

API hiện đại (Java 8+), bất biến và an toàn:

```java
import java.time.*;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;

public class Main {
    public static void main(String[] args) {
        LocalDate d = LocalDate.of(2026, 11, 30);
        System.out.println(d + " " + d.getDayOfWeek());
        System.out.println(d.plusDays(45) + " " + d.plusMonths(3).withDayOfMonth(1));
        System.out.println(ChronoUnit.DAYS.between(d, LocalDate.of(2027, 1, 1)));
        System.out.println(d.format(DateTimeFormatter.ofPattern("dd/MM/yyyy")));
        System.out.println(LocalDate.parse("2026-02-28").plusDays(1).isLeapYear());

        LocalDateTime t = LocalDateTime.of(2026, 11, 30, 14, 5);
        System.out.println(t + " " + t.toLocalTime());
        Duration du = Duration.ofMinutes(135);
        System.out.println(du + " = " + du.toHours() + "h" + du.toMinutesPart());
    }
}
```

```text
2026-11-30 MONDAY
2027-01-14 2027-02-01
32
30/11/2026
false
2026-11-30T14:05 14:05
PT2H15M = 2h15
```

Tránh `Date` và `Calendar` cũ. `Instant.now()` cho mốc thời gian, `System.nanoTime()` để đo thời gian chạy.

## 9.9. Số ngẫu nhiên

```java
import java.util.*;
import java.util.concurrent.ThreadLocalRandom;

public class Main {
    public static void main(String[] args) {
        Random r = new Random(7);                       // cố định hạt giống: dãy lặp lại
        int a = r.nextInt(10);                          // [0, 10)
        double d = r.nextDouble();                      // [0, 1)
        boolean b = r.nextBoolean();
        System.out.println(a >= 0 && a < 10 && d < 1);

        int x = ThreadLocalRandom.current().nextInt(1, 7);       // tung xúc xắc, an toàn đa luồng
        System.out.println(x >= 1 && x <= 6);

        List<String> bai = new ArrayList<>(List.of("A", "B", "C", "D"));
        Collections.shuffle(bai);
        System.out.println(bai.size());
    }
}
```

```text
true
true
4
```

`java.security.SecureRandom` cho mục đích mật mã (mật khẩu, token); `Random` thường **không** an toàn cho việc đó.

## Tóm tắt

- `List` (`ArrayList`), `Set` (`HashSet/LinkedHashSet/TreeSet`), `Map` (`HashMap/LinkedHashMap/TreeMap`), `Deque/Queue` (`ArrayDeque`, `PriorityQueue`).
- Khai báo bằng interface; `List.of/Set.of/Map.of` cho bất biến; sửa khi duyệt dùng `removeIf`/`Iterator`.
- `Map`: `getOrDefault`, `merge`, `computeIfAbsent`, `entrySet`.
- `Collections`, `BigInteger/BigDecimal`, `java.time` là công cụ không thể thiếu.

## Bài tập

1. Đếm số lần xuất hiện của mỗi từ trong một đoạn văn bằng `Map`, in theo thứ tự giảm dần của tần suất.
2. Loại bỏ phần tử trùng khỏi `List` mà vẫn giữ thứ tự xuất hiện đầu tiên.
3. Kiểm tra chuỗi ngoặc `()[]{}` cân bằng bằng `Deque`.
4. Tính số ngày từ hôm nay tới ngày sinh nhật tiếp theo của bạn.

[Chương sau: Xử lý ngoại lệ](docs-java-10-ngoai-le.md)
