# Chương 13: Đa luồng và lập trình đồng thời

**Luồng** (thread) là một dòng thực thi độc lập trong chương trình. Nhiều luồng chạy "cùng lúc" (song song trên nhiều lõi CPU, hoặc xen kẽ trên một lõi) giúp: giữ giao diện không bị đơ khi làm việc nặng, xử lý nhiều yêu cầu cùng lúc, tận dụng CPU nhiều lõi. Cái giá: **dữ liệu dùng chung** làm nảy sinh lỗi khó thấy. Chương này nói cả công cụ lẫn cách tránh lỗi.

## 13.1. Tạo và chạy luồng

```java
public class Main {
    public static void main(String[] args) throws InterruptedException {
        Thread t = new Thread(() -> {
            System.out.println("Luồng phụ: " + Thread.currentThread().getName());
        }, "tho-1");

        t.start();            // BẮT ĐẦU luồng mới (không phải t.run()!)
        t.join();             // chờ luồng phụ chạy xong
        System.out.println("Luồng chính tiếp tục");
    }
}
```

```text
Luồng phụ: tho-1
Luồng chính tiếp tục
```

- `start()` tạo luồng mới chạy `run()`; gọi `run()` trực tiếp chỉ chạy như hàm thường trên luồng hiện tại.
- `join()` chờ luồng kết thúc. Không có `join`, luồng chính có thể kết thúc trước.
- Luồng "daemon" (`t.setDaemon(true)`) tự dừng khi mọi luồng thường kết thúc.
- `Thread.sleep(ms)` tạm dừng luồng hiện tại (ném `InterruptedException`).

### Ngắt luồng

Luồng không bị "giết" từ bên ngoài; thay vào đó bạn **yêu cầu ngắt** (`interrupt()`) và luồng tự kiểm tra:

```java
public class Main {
    public static void main(String[] args) throws InterruptedException {
        Thread t = new Thread(() -> {
            try {
                while (true) {
                    Thread.sleep(10);               // sleep/wait ném InterruptedException khi bị ngắt
                }
            } catch (InterruptedException e) {
                System.out.println("bị ngắt, dọn dẹp rồi thoát");
            }
        });
        t.start();
        Thread.sleep(50);
        t.interrupt();
        t.join();
    }
}
```

```text
bị ngắt, dọn dẹp rồi thoát
```

## 13.2. Vấn đề: tranh chấp dữ liệu (race condition)

Hai luồng cùng sửa một biến mà không đồng bộ sẽ cho kết quả **sai và không dự đoán được**, vì `dem++` thực chất là ba bước (đọc – cộng – ghi) có thể bị xen kẽ:

```java
public class Main {
    static int dem = 0;

    public static void main(String[] args) throws InterruptedException {
        Runnable viec = () -> { for (int i = 0; i < 100_000; i++) dem++; };
        Thread a = new Thread(viec), b = new Thread(viec);
        a.start(); b.start();
        a.join(); b.join();
        System.out.println(dem < 200_000 ? "sai (mất lần tăng)" : "may mắn: đúng");
    }
}
```

Hầu như mỗi lần chạy `dem` nhỏ hơn 200 000 (mất một số lần cộng); kết quả khác nhau theo từng lần. Có ba cách sửa cơ bản.

### Cách 1: `synchronized`

Một **khoá** (monitor) bảo đảm chỉ một luồng vào khối cùng lúc:

```java
public class Main {
    private int dem = 0;

    synchronized void tang() { dem++; }           // khoá là đối tượng `this`
    synchronized int lay() { return dem; }

    public static void main(String[] args) throws InterruptedException {
        Main m = new Main();
        Runnable viec = () -> { for (int i = 0; i < 100_000; i++) m.tang(); };
        Thread a = new Thread(viec), b = new Thread(viec);
        a.start(); b.start();
        a.join(); b.join();
        System.out.println(m.lay());
    }
}
```

```text
200000
```

Có thể khoá một khối: `synchronized (doiTuongKhoa) { ... }`. Giữ khối khoá **càng ngắn càng tốt**.

### Cách 2: lớp nguyên tử

`AtomicInteger`, `AtomicLong`, `AtomicReference`... thực hiện thao tác đọc-sửa-ghi **không cần khoá**:

```java
import java.util.concurrent.atomic.AtomicInteger;

public class Main {
    public static void main(String[] args) throws InterruptedException {
        AtomicInteger dem = new AtomicInteger();
        Runnable viec = () -> { for (int i = 0; i < 100_000; i++) dem.incrementAndGet(); };
        Thread a = new Thread(viec), b = new Thread(viec);
        a.start(); b.start();
        a.join(); b.join();
        System.out.println(dem.get());
    }
}
```

```text
200000
```

### Cách 3: `volatile` cho cờ báo hiệu

`volatile` bảo đảm mọi luồng **thấy giá trị mới nhất** của biến (không bị CPU/trình biên dịch giữ bản cũ), phù hợp cho cờ dừng; nhưng **không** làm `x++` thành nguyên tử.

```java
public class Main {
    private static volatile boolean chay = true;

    public static void main(String[] args) throws InterruptedException {
        Thread t = new Thread(() -> {
            long vong = 0;
            while (chay) vong++;                // nếu không có volatile, luồng có thể không bao giờ thấy chay = false
            System.out.println("đã dừng");
        });
        t.start();
        Thread.sleep(50);
        chay = false;
        t.join();
    }
}
```

```text
đã dừng
```

## 13.3. Khoá tường minh: `ReentrantLock`

Linh hoạt hơn `synchronized`: thử khoá, hết hạn chờ, khoá công bằng. Luôn `unlock()` trong `finally`.

```java
import java.util.concurrent.locks.*;

public class Main {
    private final Lock khoa = new ReentrantLock();
    private int soDu = 100;

    boolean rut(int tien) {
        khoa.lock();
        try {
            if (tien > soDu) return false;
            soDu -= tien;
            return true;
        } finally {
            khoa.unlock();                      // luôn mở khoá, kể cả khi có lỗi
        }
    }

    public static void main(String[] args) {
        Main m = new Main();
        System.out.println(m.rut(60) + " " + m.rut(60));
    }
}
```

```text
true false
```

**Bế tắc** (deadlock): luồng A giữ khoá 1 chờ khoá 2, luồng B giữ khoá 2 chờ khoá 1 — cả hai đứng mãi. Phòng tránh: luôn lấy khoá theo **cùng một thứ tự**, giữ khoá ngắn, dùng `tryLock` có thời hạn.

## 13.4. Bể luồng: `ExecutorService`

Tạo luồng thủ công tốn kém và khó quản lý. **Executor** quản lý một bể luồng tái sử dụng; bạn chỉ nộp công việc:

```java
import java.util.*;
import java.util.concurrent.*;

public class Main {
    public static void main(String[] args) throws Exception {
        ExecutorService pool = Executors.newFixedThreadPool(4);

        List<Future<Integer>> kq = new ArrayList<>();
        for (int i = 1; i <= 5; i++) {
            final int n = i;
            kq.add(pool.submit(() -> {                // Callable<Integer>: có giá trị trả về
                Thread.sleep(10);
                return n * n;
            }));
        }

        int tong = 0;
        for (Future<Integer> f : kq) tong += f.get();   // get() chờ kết quả
        System.out.println("tổng bình phương = " + tong);

        pool.shutdown();                                   // ngừng nhận việc mới
        System.out.println(pool.awaitTermination(5, TimeUnit.SECONDS));
    }
}
```

```text
tổng bình phương = 55
true
```

Nhớ gọi `shutdown()` — nếu không, luồng của bể giữ chương trình chạy mãi. Từ Java 19+, `ExecutorService` cài đặt `AutoCloseable` nên dùng được trong try-with-resources.

`invokeAll(danhSáchCallable)` chạy hàng loạt và chờ tất cả; `ScheduledExecutorService` chạy việc theo lịch (`schedule`, `scheduleAtFixedRate`).

## 13.5. `CompletableFuture`: ghép chuỗi bất đồng bộ

```java
import java.util.concurrent.*;

public class Main {
    public static void main(String[] args) throws Exception {
        CompletableFuture<String> f = CompletableFuture
            .supplyAsync(() -> 21)                          // chạy ở luồng khác
            .thenApply(x -> x * 2)                          // biến đổi kết quả khi xong
            .thenCombine(CompletableFuture.supplyAsync(() -> "đáp án"), (n, s) -> s + " = " + n);

        System.out.println(f.get());

        CompletableFuture<Integer> loi = CompletableFuture
            .supplyAsync(() -> { if (true) throw new IllegalStateException("hỏng"); return 1; })
            .exceptionally(e -> -1);                         // xử lý lỗi
        System.out.println(loi.get());

        CompletableFuture<Void> tatCa = CompletableFuture.allOf(
            CompletableFuture.runAsync(() -> { }), CompletableFuture.runAsync(() -> { }));
        tatCa.join();
        System.out.println("xong cả hai");
    }
}
```

```text
đáp án = 42
-1
xong cả hai
```

## 13.6. Collection an toàn cho đa luồng

`HashMap`, `ArrayList` **không** an toàn khi nhiều luồng cùng sửa. Dùng:

| Thay cho | Dùng |
|----------|------|
| `HashMap` | `ConcurrentHashMap` |
| `ArrayList` (đọc nhiều, ghi ít) | `CopyOnWriteArrayList` |
| hàng đợi giữa các luồng | `BlockingQueue` (`LinkedBlockingQueue`, `ArrayBlockingQueue`) |

```java
import java.util.concurrent.*;

public class Main {
    public static void main(String[] args) throws Exception {
        ConcurrentHashMap<String, Integer> dem = new ConcurrentHashMap<>();
        Runnable viec = () -> { for (int i = 0; i < 1000; i++) dem.merge("k", 1, Integer::sum); };   // merge là nguyên tử
        Thread a = new Thread(viec), b = new Thread(viec);
        a.start(); b.start(); a.join(); b.join();
        System.out.println(dem.get("k"));
    }
}
```

```text
2000
```

### Mẫu nhà sản xuất – người tiêu dùng

`BlockingQueue` tự chờ khi hàng đợi rỗng/đầy nên không cần tự viết `wait/notify`:

```java
import java.util.concurrent.*;

public class Main {
    public static void main(String[] args) throws Exception {
        BlockingQueue<Integer> q = new ArrayBlockingQueue<>(2);
        final int KET_THUC = -1;

        Thread nhaSanXuat = new Thread(() -> {
            try {
                for (int i = 1; i <= 5; i++) q.put(i);      // đầy thì chờ
                q.put(KET_THUC);
            } catch (InterruptedException e) { Thread.currentThread().interrupt(); }
        });

        int[] tong = {0};
        Thread nguoiTieuDung = new Thread(() -> {
            try {
                for (int v; (v = q.take()) != KET_THUC; ) tong[0] += v;   // rỗng thì chờ
            } catch (InterruptedException e) { Thread.currentThread().interrupt(); }
        });

        nhaSanXuat.start(); nguoiTieuDung.start();
        nhaSanXuat.join(); nguoiTieuDung.join();
        System.out.println("tổng = " + tong[0]);
    }
}
```

```text
tổng = 15
```

## 13.7. Luồng ảo (Java 21)

**Luồng ảo** (virtual thread) là luồng cực nhẹ do JVM quản lý, cho phép tạo hàng trăm nghìn luồng để xử lý việc chờ I/O mà không tốn nhiều bộ nhớ:

```java
import java.util.*;
import java.util.concurrent.*;

public class Main {
    public static void main(String[] args) throws Exception {
        try (ExecutorService ex = Executors.newVirtualThreadPerTaskExecutor()) {
            List<Future<Integer>> ds = new ArrayList<>();
            for (int i = 0; i < 1000; i++) {
                final int n = i;
                ds.add(ex.submit(() -> {
                    Thread.sleep(10);                      // giả lập chờ I/O
                    return n;
                }));
            }
            long tong = 0;
            for (Future<Integer> f : ds) tong += f.get();
            System.out.println(tong);
        }

        Thread v = Thread.ofVirtual().start(() -> System.out.println("luồng ảo: " + Thread.currentThread().isVirtual()));
        v.join();
    }
}
```

```text
499500
luồng ảo: true
```

Dùng luồng ảo cho việc **chờ nhiều** (mạng, đĩa); việc **tính toán nặng** vẫn nên dùng bể luồng số lõi CPU.

## 13.8. Nguyên tắc vàng

1. **Tránh chia sẻ trạng thái có thể sửa** — ưu tiên đối tượng **bất biến** (Chương 6) và truyền thông điệp qua `BlockingQueue`.
2. Nếu phải chia sẻ: dùng lớp có sẵn (`Atomic*`, `ConcurrentHashMap`) trước, `synchronized`/`Lock` sau.
3. Dùng `ExecutorService` thay vì tự `new Thread` khắp nơi; nhớ `shutdown`.
4. Giữ khoá ngắn và nhất quán thứ tự để tránh bế tắc.
5. Xử lý `InterruptedException` đúng cách: dọn dẹp rồi thoát, hoặc `Thread.currentThread().interrupt()`.
6. Kiểm thử đa luồng khó — lỗi có thể chỉ xuất hiện đôi khi. Thiết kế đơn giản là biện pháp tốt nhất.

> **Trong game/giao diện:** luồng giao diện (UI thread) chỉ nên làm việc nhẹ; việc nặng (tải file, tính toán) làm ở luồng nền rồi gửi kết quả về luồng giao diện (Android: `runOnUiThread`; JavaFX: `Platform.runLater`; Swing: `SwingUtilities.invokeLater`).

## Tóm tắt

- `Thread`, `start()`, `join()`, `interrupt()`; luồng chia sẻ dữ liệu → **race condition**.
- Bảo vệ bằng `synchronized`, `ReentrantLock`, `Atomic*`, `volatile` (cho cờ), collection `Concurrent*`.
- `ExecutorService` + `Future`/`CompletableFuture` cho công việc bất đồng bộ; `BlockingQueue` cho nhà sản xuất–người tiêu dùng.
- Java 21: luồng ảo cho hàng loạt việc chờ I/O.

## Bài tập

1. Tạo 4 luồng cùng cộng vào một `AtomicLong` mỗi luồng 1 triệu lần; kiểm tra kết quả bằng 4 triệu.
2. Dùng `ExecutorService` tính song song tổng các nhóm 1–1000, 1001–2000... rồi cộng lại.
3. Mô phỏng nhà sản xuất sinh số ngẫu nhiên, hai người tiêu dùng cùng lấy từ `BlockingQueue`.
4. Giải thích vì sao `volatile int dem; dem++;` vẫn sai khi nhiều luồng cùng tăng.

[Chương sau: Java hiện đại và công cụ](docs-java-14-hien-dai-cong-cu.md)
