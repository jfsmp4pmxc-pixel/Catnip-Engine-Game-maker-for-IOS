# Chương 15: Thực hành — dự án nhỏ và lời giải bài tập

Chương cuối ghép mọi kiến thức thành các chương trình hoàn chỉnh, rồi cho lời giải gợi ý một số bài tập trước đó. Hãy **tự viết trước**, rồi mới so với đáp án.

## 15.1. Dự án 1: Mô phỏng trận đấu RPG

Kết hợp lớp trừu tượng, kế thừa, đa hình, `enum`, collections, `Random` có hạt giống cố định (nên mỗi lần chạy ra cùng kết quả — dễ kiểm tra).

```java
import java.util.*;

public class Main {

    enum Phe { ANH_HUNG, QUAI }

    static abstract class NhanVat {
        protected final String ten;
        protected int mau;
        protected final int satThuong;
        final Phe phe;

        NhanVat(String ten, int mau, int satThuong, Phe phe) {
            this.ten = ten;
            this.mau = mau;
            this.satThuong = satThuong;
            this.phe = phe;
        }

        boolean conSong() { return mau > 0; }

        void nhanSatThuong(int s) { mau = Math.max(0, mau - s); }

        /** Mỗi lớp con tự quyết định cách tấn công. */
        abstract int tanCong(Random r);

        @Override public String toString() { return ten + "(" + mau + ")"; }
    }

    static class ChienBinh extends NhanVat {
        ChienBinh(String ten) { super(ten, 50, 8, Phe.ANH_HUNG); }
        @Override int tanCong(Random r) { return satThuong + r.nextInt(5); }
    }

    static class PhapSu extends NhanVat {
        PhapSu(String ten) { super(ten, 30, 12, Phe.ANH_HUNG); }
        @Override int tanCong(Random r) {
            return r.nextInt(4) == 0 ? satThuong * 2 : satThuong;      // đôi khi tung chiêu mạnh gấp đôi
        }
    }

    static class Goblin extends NhanVat {
        Goblin(String ten) { super(ten, 25, 6, Phe.QUAI); }
        @Override int tanCong(Random r) { return satThuong + r.nextInt(3); }
    }

    static NhanVat chonMucTieu(List<NhanVat> ds, Phe pheDich, Random r) {
        List<NhanVat> mucTieu = ds.stream().filter(n -> n.phe == pheDich && n.conSong()).toList();
        return mucTieu.isEmpty() ? null : mucTieu.get(r.nextInt(mucTieu.size()));
    }

    static boolean conPhe(List<NhanVat> ds, Phe p) {
        return ds.stream().anyMatch(n -> n.phe == p && n.conSong());
    }

    public static void main(String[] args) {
        Random r = new Random(2026);
        List<NhanVat> tatCa = new ArrayList<>(List.of(
            new ChienBinh("Arthur"), new PhapSu("Merlin"),
            new Goblin("Gob-1"), new Goblin("Gob-2"), new Goblin("Gob-3")));

        int luot = 1;
        while (conPhe(tatCa, Phe.ANH_HUNG) && conPhe(tatCa, Phe.QUAI)) {
            System.out.println("--- Lượt " + luot + " ---");
            for (NhanVat n : tatCa) {
                if (!n.conSong()) continue;
                Phe dich = n.phe == Phe.ANH_HUNG ? Phe.QUAI : Phe.ANH_HUNG;
                NhanVat t = chonMucTieu(tatCa, dich, r);
                if (t == null) break;
                int s = n.tanCong(r);
                t.nhanSatThuong(s);
                System.out.printf("%s đánh %s: -%d%s%n", n.ten, t.ten, s, t.conSong() ? "" : " (gục)");
            }
            luot++;
        }
        Phe thang = conPhe(tatCa, Phe.ANH_HUNG) ? Phe.ANH_HUNG : Phe.QUAI;
        System.out.println("Phe thắng: " + thang + " sau " + (luot - 1) + " lượt");
        System.out.println("Còn sống: " + tatCa.stream().filter(NhanVat::conSong).toList());
    }
}
```

```text
--- Lượt 1 ---
Arthur đánh Gob-3: -8
Merlin đánh Gob-2: -24
Gob-1 đánh Merlin: -7
Gob-2 đánh Merlin: -7
Gob-3 đánh Merlin: -6
--- Lượt 2 ---
Arthur đánh Gob-1: -12
Merlin đánh Gob-1: -12
Gob-1 đánh Merlin: -8
Gob-2 đánh Arthur: -7
Gob-3 đánh Merlin: -7 (gục)
--- Lượt 3 ---
Arthur đánh Gob-2: -9 (gục)
Gob-1 đánh Arthur: -6
Gob-3 đánh Arthur: -7
--- Lượt 4 ---
Arthur đánh Gob-1: -12 (gục)
Gob-3 đánh Arthur: -6
--- Lượt 5 ---
Arthur đánh Gob-3: -8
Gob-3 đánh Arthur: -6
--- Lượt 6 ---
Arthur đánh Gob-3: -8
Gob-3 đánh Arthur: -6
--- Lượt 7 ---
Arthur đánh Gob-3: -10 (gục)
Phe thắng: ANH_HUNG sau 7 lượt
Còn sống: [Arthur(12)]
```

Thử mở rộng: thêm lớp `Cung Thu` biết hồi máu; thêm chỉ số phòng thủ; tách `main` thành lớp `TranDau`; ghi nhật ký trận ra file (Chương 12).

## 15.2. Dự án 2: Cờ ca-rô 3×3 với máy không thua (minimax)

Mảng hai chiều, đệ quy và thuật toán **minimax**: máy thử mọi nước đi và chọn nước tốt nhất, giả định người kia cũng chơi tối ưu.

```java
public class Main {
    static final char TRONG = '.', X = 'X', O = 'O';

    static char thang(char[][] b) {
        int[][] d = {{0,0,0,1,0,2},{1,0,1,1,1,2},{2,0,2,1,2,2},
                     {0,0,1,0,2,0},{0,1,1,1,2,1},{0,2,1,2,2,2},
                     {0,0,1,1,2,2},{0,2,1,1,2,0}};
        for (int[] l : d) {
            char c = b[l[0]][l[1]];
            if (c != TRONG && c == b[l[2]][l[3]] && c == b[l[4]][l[5]]) return c;
        }
        return TRONG;
    }

    static boolean day(char[][] b) {
        for (char[] h : b) for (char c : h) if (c == TRONG) return false;
        return true;
    }

    /** Điểm cho X: +1 X thắng, -1 O thắng, 0 hoà. */
    static int minimax(char[][] b, boolean luotX) {
        char w = thang(b);
        if (w == X) return 1;
        if (w == O) return -1;
        if (day(b)) return 0;

        int tot = luotX ? -2 : 2;
        for (int i = 0; i < 3; i++) {
            for (int j = 0; j < 3; j++) {
                if (b[i][j] != TRONG) continue;
                b[i][j] = luotX ? X : O;
                int diem = minimax(b, !luotX);
                b[i][j] = TRONG;
                tot = luotX ? Math.max(tot, diem) : Math.min(tot, diem);
            }
        }
        return tot;
    }

    static int[] nuocTotNhat(char[][] b, boolean luotX) {
        int[] best = null;
        int bestDiem = luotX ? -2 : 2;
        for (int i = 0; i < 3; i++) {
            for (int j = 0; j < 3; j++) {
                if (b[i][j] != TRONG) continue;
                b[i][j] = luotX ? X : O;
                int diem = minimax(b, !luotX);
                b[i][j] = TRONG;
                if (luotX ? diem > bestDiem : diem < bestDiem) {
                    bestDiem = diem;
                    best = new int[]{i, j};
                }
            }
        }
        return best;
    }

    static void in(char[][] b) {
        for (char[] h : b) System.out.println(new String(h));
    }

    public static void main(String[] args) {
        char[][] b = new char[3][3];
        for (char[] h : b) java.util.Arrays.fill(h, TRONG);

        boolean luotX = true;                      // hai máy tự chơi với nhau
        while (thang(b) == TRONG && !day(b)) {
            int[] n = nuocTotNhat(b, luotX);
            b[n[0]][n[1]] = luotX ? X : O;
            luotX = !luotX;
        }
        in(b);
        char w = thang(b);
        System.out.println(w == TRONG ? "Hoà (hai bên chơi tối ưu)" : w + " thắng");
    }
}
```

```text
XXO
OOX
XOX
Hoà (hai bên chơi tối ưu)
```

Hai máy chơi tối ưu luôn hoà — đó là bản chất của cờ ca-rô 3×3. Mở rộng: cho người chơi nhập nước đi bằng `Scanner`; thêm **cắt tỉa alpha-beta** để tăng tốc.

## 15.3. Dự án 3: Quản lý điểm sinh viên (đọc CSV, stream)

Dữ liệu dạng `ten,lop,diem`; dùng `record`, `stream`, `Collectors`, và `String.format` để in báo cáo.

```java
import java.util.*;
import java.util.stream.*;

public class Main {
    record SV(String ten, String lop, double diem) {
        static SV tuDong(String dong) {
            String[] p = dong.split(",");
            if (p.length != 3) throw new IllegalArgumentException("Dòng sai: " + dong);
            return new SV(p[0].trim(), p[1].trim(), Double.parseDouble(p[2].trim()));
        }

        String xepLoai() {
            return switch ((int) diem) {
                case 10, 9 -> "Xuất sắc";
                case 8 -> "Giỏi";
                case 7 -> "Khá";
                case 6, 5 -> "Trung bình";
                default -> "Yếu";
            };
        }
    }

    public static void main(String[] args) {
        String csv = """
            An, A1, 8.5
            Bình, A2, 6.0
            Cường, A1, 9.5
            Dũng, A2, 7.2
            Em, A1, 4.5
            """;

        List<SV> ds = csv.lines().map(SV::tuDong).toList();

        System.out.printf("%-8s %-4s %5s  %s%n", "Tên", "Lớp", "Điểm", "Xếp loại");
        ds.stream()
          .sorted(Comparator.comparingDouble(SV::diem).reversed())
          .forEach(s -> System.out.printf("%-8s %-4s %5.1f  %s%n", s.ten(), s.lop(), s.diem(), s.xepLoai()));

        System.out.println();
        Map<String, DoubleSummaryStatistics> tk = ds.stream()
            .collect(Collectors.groupingBy(SV::lop, TreeMap::new, Collectors.summarizingDouble(SV::diem)));
        tk.forEach((lop, s) -> System.out.printf("Lớp %s: %d SV, TB %.2f, cao nhất %.1f%n",
            lop, s.getCount(), s.getAverage(), s.getMax()));
    }
}
```

```text
Tên      Lớp   Điểm  Xếp loại
Cường    A1     9.5  Xuất sắc
An       A1     8.5  Giỏi
Dũng     A2     7.2  Khá
Bình     A2     6.0  Trung bình
Em       A1     4.5  Yếu

Lớp A1: 3 SV, TB 7.50, cao nhất 9.5
Lớp A2: 2 SV, TB 6.60, cao nhất 7.2
```

## 15.4. Dự án 4: Bộ đếm từ đa luồng

Chia văn bản cho nhiều luồng đếm song song rồi gộp kết quả bằng `ConcurrentHashMap` (Chương 9, 13):

```java
import java.util.*;
import java.util.concurrent.*;

public class Main {
    public static void main(String[] args) throws Exception {
        List<String> doan = List.of(
            "java là ngôn ngữ java mạnh",
            "học java mỗi ngày",
            "ngôn ngữ nào cũng cần luyện tập",
            "luyện tập java");

        ConcurrentHashMap<String, Integer> dem = new ConcurrentHashMap<>();
        ExecutorService pool = Executors.newFixedThreadPool(4);
        List<Future<?>> viec = new ArrayList<>();
        for (String d : doan) {
            viec.add(pool.submit(() -> {
                for (String w : d.split("\\s+")) dem.merge(w, 1, Integer::sum);
            }));
        }
        for (Future<?> f : viec) f.get();
        pool.shutdown();

        dem.entrySet().stream()
            .sorted(Map.Entry.<String, Integer>comparingByValue().reversed().thenComparing(Map.Entry.comparingByKey()))
            .limit(4)
            .forEach(e -> System.out.println(e.getKey() + ": " + e.getValue()));
    }
}
```

```text
java: 4
luyện: 2
ngôn: 2
ngữ: 2
```

## 15.5. Gợi ý lời giải một số bài tập

**Chương 3 — tổng chữ số:**

```java
public class Main {
    static int tongChuSo(int n) {
        int t = 0;
        for (n = Math.abs(n); n > 0; n /= 10) t += n % 10;
        return t;
    }

    public static void main(String[] args) {
        System.out.println(tongChuSo(98765));
    }
}
```

```text
35
```

**Chương 4 — luỹ thừa nhanh O(log n):**

```java
public class Main {
    static long luyThua(long co, int mu) {
        if (mu == 0) return 1;
        long nua = luyThua(co, mu / 2);
        return mu % 2 == 0 ? nua * nua : nua * nua * co;
    }

    public static void main(String[] args) {
        System.out.println(luyThua(2, 30) + " " + luyThua(3, 13));
    }
}
```

```text
1073741824 1594323
```

**Chương 5 — kiểm tra anagram:**

```java
import java.util.Arrays;

public class Main {
    static boolean anagram(String a, String b) {
        char[] x = a.replace(" ", "").toLowerCase().toCharArray();
        char[] y = b.replace(" ", "").toLowerCase().toCharArray();
        Arrays.sort(x);
        Arrays.sort(y);
        return Arrays.equals(x, y);
    }

    public static void main(String[] args) {
        System.out.println(anagram("Listen", "Silent") + " " + anagram("abc", "abd"));
    }
}
```

```text
true false
```

**Chương 9 — kiểm tra ngoặc cân bằng:**

```java
import java.util.*;

public class Main {
    static boolean canBang(String s) {
        Deque<Character> st = new ArrayDeque<>();
        Map<Character, Character> cap = Map.of(')', '(', ']', '[', '}', '{');
        for (char c : s.toCharArray()) {
            if (cap.containsValue(c)) st.push(c);
            else if (cap.containsKey(c)) {
                if (st.isEmpty() || st.pop() != cap.get(c)) return false;
            }
        }
        return st.isEmpty();
    }

    public static void main(String[] args) {
        System.out.println(canBang("{[()]}") + " " + canBang("([)]") + " " + canBang("(("));
    }
}
```

```text
true false false
```

**Chương 9 — bỏ trùng giữ thứ tự:**

```java
import java.util.*;

public class Main {
    public static void main(String[] args) {
        List<Integer> v = List.of(3, 1, 3, 2, 1, 4);
        System.out.println(new ArrayList<>(new LinkedHashSet<>(v)));
    }
}
```

```text
[3, 1, 2, 4]
```

**Chương 11 — Stream: nhóm từ theo chữ cái đầu và đếm:**

```java
import java.util.*;
import java.util.stream.*;

public class Main {
    public static void main(String[] args) {
        List<String> tu = List.of("cam", "chuối", "xoài", "cóc", "xoan", "ổi");
        Map<Character, Long> nhom = tu.stream()
            .collect(Collectors.groupingBy(w -> w.charAt(0), TreeMap::new, Collectors.counting()));
        System.out.println(nhom);
    }
}
```

```text
{c=3, x=2, ổ=1}
```

## 15.6. Lộ trình học tiếp

1. **Củng cố nền tảng:** cấu trúc dữ liệu và giải thuật (sắp xếp, tìm kiếm, đồ thị, quy hoạch động). Luyện đề trên các trang bài tập lập trình.
2. **Đọc code thật:** đọc mã nguồn thư viện chuẩn (`ArrayList`, `HashMap`) để hiểu cách người giỏi viết.
3. **Chọn hướng ứng dụng:**
   - *Backend/web:* Spring Boot, REST, cơ sở dữ liệu (JDBC/JPA, SQL).
   - *Android:* Kotlin/Java, Jetpack Compose.
   - *Game:* LibGDX, jMonkeyEngine; hoặc chế tạo mod Minecraft.
   - *Công cụ/dữ liệu:* xử lý file, Kafka, Spark.
4. **Rèn thói quen chuyên nghiệp:** Git, test tự động, đọc stack trace, review code, tài liệu hoá.
5. **Sách và tài liệu nên đọc:** *Effective Java* (Joshua Bloch), *Java Concurrency in Practice*, tài liệu chính thức tại dev.java và docs.oracle.com.

> Mẹo: mỗi khi học một khái niệm mới, **tự gõ lại** ví dụ, **sửa** nó để phá vỡ, và đọc thông báo lỗi. Lập trình học bằng đôi tay chứ không chỉ đôi mắt.

## Tóm tắt toàn giáo trình

| Chương | Bạn đã nắm |
|--------|-----------|
| 1–5 | cú pháp, kiểu, điều khiển luồng, phương thức, mảng, chuỗi |
| 6–8 | lớp, kế thừa, đa hình, interface, enum, record, generics |
| 9–10 | collections, số lớn, ngày giờ, ngoại lệ |
| 11–13 | lambda, stream, Optional, file/I/O, đa luồng |
| 14–15 | Java hiện đại, công cụ build/test, dự án thực hành |

Chúc bạn lập trình vui! 🎉
