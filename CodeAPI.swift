// CodeAPI.swift — danh mục hàm/thuộc tính chuẩn dùng cho gợi ý code (LÖVE, Lua, Python, C/C++, JS, C2o). Sinh bán tự động.
// Định dạng: "## đường.dẫn.module" rồi từng dòng "tên(tham, số) -- mô tả"; "@global" = không cần tiền tố.

enum CodeAPIData {
    static let lua = """
## love
load(arg, unfilteredArg) -- chạy một lần khi game bắt đầu
update(dt) -- chạy mỗi khung hình, dt là giây
draw() -- vẽ mỗi khung hình
keypressed(key, scancode, isrepeat) -- nhấn phím
keyreleased(key, scancode) -- nhả phím
textinput(text) -- nhập chữ
mousepressed(x, y, button, istouch, presses) -- nhấn chuột / chạm
mousereleased(x, y, button, istouch, presses) -- nhả chuột
mousemoved(x, y, dx, dy, istouch) -- di chuột
wheelmoved(x, y) -- con lăn chuột
touchpressed(id, x, y, dx, dy, pressure) -- chạm màn hình
touchreleased(id, x, y, dx, dy, pressure) -- nhả chạm
touchmoved(id, x, y, dx, dy, pressure) -- kéo ngón tay
resize(w, h) -- đổi cỡ cửa sổ
focus(focused) -- cửa sổ được/mất focus
quit() -- thoát game, trả true để huỷ thoát
errorhandler(msg) -- xử lý lỗi
run() -- vòng lặp chính
getVersion() -- phiên bản LÖVE
## love.graphics
draw(drawable, x, y, r, sx, sy, ox, oy) -- vẽ ảnh/canvas/mesh
rectangle(mode, x, y, width, height, rx, ry) -- hình chữ nhật ("fill"/"line")
circle(mode, x, y, radius) -- hình tròn
ellipse(mode, x, y, rx, ry) -- elip
line(x1, y1, x2, y2) -- đường thẳng
polygon(mode, vertices) -- đa giác
points(x, y) -- vẽ điểm
arc(mode, x, y, radius, angle1, angle2) -- cung tròn
print(text, x, y, r, sx, sy) -- in chữ
printf(text, x, y, limit, align) -- in chữ có căn lề
setColor(r, g, b, a) -- đặt màu vẽ (0–1)
getColor() -- lấy màu vẽ
setBackgroundColor(r, g, b, a) -- màu nền
setLineWidth(width) -- độ dày nét
setFont(font) -- đặt font
newFont(path, size) -- tạo font
getFont() -- font hiện tại
newImage(path) -- nạp ảnh
newQuad(x, y, width, height, sw, sh) -- vùng cắt của ảnh
newCanvas(width, height) -- khung vẽ ngoài màn hình
setCanvas(canvas) -- vẽ vào canvas
newShader(code) -- tạo shader
setShader(shader) -- dùng shader
newSpriteBatch(image, size) -- gom nhiều sprite
newMesh(vertices, mode) -- lưới đỉnh
newParticleSystem(image, buffer) -- hệ hạt
newText(font, text) -- text đã dựng sẵn
push() -- lưu phép biến đổi
pop() -- khôi phục phép biến đổi
translate(dx, dy) -- dịch toạ độ
rotate(angle) -- xoay
scale(sx, sy) -- phóng to/thu nhỏ
shear(kx, ky) -- biến dạng nghiêng
origin() -- đặt lại phép biến đổi
clear(r, g, b, a) -- xoá màn hình
present() -- hiển thị khung hình
getWidth() -- chiều rộng cửa sổ
getHeight() -- chiều cao cửa sổ
getDimensions() -- rộng, cao
setScissor(x, y, width, height) -- vùng cắt
setBlendMode(mode) -- chế độ hoà trộn
setDefaultFilter(min, mag) -- lọc ảnh mặc định
getFPS() -- khung hình/giây
newImageFont(path, glyphs) -- font từ ảnh
setStencilTest(comparemode, comparevalue) -- stencil
stencil(stencilfunction, action, value) -- ghi stencil
getStats() -- thống kê vẽ
## love.audio
newSource(path, type) -- tạo nguồn âm ("static"/"stream")
play(source) -- phát
stop(source) -- dừng
pause(source) -- tạm dừng
setVolume(volume) -- âm lượng chung
getVolume() -- lấy âm lượng chung
## love.keyboard
isDown(key) -- phím có đang nhấn không
isScancodeDown(scancode) -- theo scancode
setKeyRepeat(enable) -- lặp phím
setTextInput(enable) -- bật bàn phím ảo
hasTextInput() -- đang nhận chữ?
## love.mouse
getPosition() -- x, y của chuột
getX() -- toạ độ x
getY() -- toạ độ y
isDown(button) -- nút chuột đang nhấn
setVisible(visible) -- ẩn/hiện con trỏ
setPosition(x, y) -- đặt vị trí chuột
newCursor(imageData, hotx, hoty) -- con trỏ tuỳ chỉnh
setCursor(cursor) -- dùng con trỏ
## love.touch
getTouches() -- danh sách ngón đang chạm
getPosition(id) -- vị trí ngón
getPressure(id) -- lực nhấn
## love.timer
getDelta() -- thời gian khung hình trước (giây)
getTime() -- thời gian (giây)
getFPS() -- khung hình/giây
sleep(s) -- ngủ s giây
step() -- cập nhật bộ đếm
getAverageDelta() -- dt trung bình
## love.window
setMode(width, height, flags) -- đổi cỡ/chế độ cửa sổ
getMode() -- cỡ và chế độ hiện tại
setTitle(title) -- tiêu đề cửa sổ
getTitle() -- lấy tiêu đề
setFullscreen(fullscreen, fstype) -- toàn màn hình
getFullscreen() -- đang toàn màn hình?
getDesktopDimensions() -- cỡ màn hình
getDPIScale() -- hệ số DPI
getSafeArea() -- vùng an toàn x, y, w, h
showMessageBox(title, message, type) -- hộp thoại
## love.filesystem
read(name) -- đọc file thành chuỗi
write(name, data) -- ghi file
append(name, data) -- nối vào file
exists(path) -- có tồn tại?
getInfo(path) -- thông tin file
getDirectoryItems(dir) -- liệt kê thư mục
createDirectory(name) -- tạo thư mục
remove(name) -- xoá
lines(name) -- duyệt từng dòng
load(name) -- nạp chunk Lua
getSaveDirectory() -- thư mục lưu
setIdentity(name) -- tên thư mục lưu
newFile(filename, mode) -- mở file
getWorkingDirectory() -- thư mục làm việc
## love.math
random(min, max) -- số ngẫu nhiên
randomNormal(stddev, mean) -- ngẫu nhiên chuẩn
setRandomSeed(seed) -- đặt hạt giống
newRandomGenerator(seed) -- bộ sinh số ngẫu nhiên
noise(x, y, z, w) -- nhiễu Simplex
newTransform() -- phép biến đổi
newBezierCurve(vertices) -- đường Bézier
triangulate(polygon) -- chia tam giác
isConvex(polygon) -- đa giác lồi?
colorFromBytes(r, g, b, a) -- màu byte → 0–1
colorToBytes(r, g, b, a) -- màu 0–1 → byte
## love.event
quit(exitstatus) -- thoát game
push(name, a, b, c, d) -- đẩy sự kiện
pump() -- xử lý hàng đợi
poll() -- lấy từng sự kiện
clear() -- xoá hàng đợi
## love.system
getOS() -- hệ điều hành
openURL(url) -- mở liên kết
vibrate(seconds) -- rung
getClipboardText() -- đọc clipboard
setClipboardText(text) -- ghi clipboard
getProcessorCount() -- số nhân CPU
getPowerInfo() -- thông tin pin
## love.sound
newSoundData(path) -- dữ liệu âm thanh
newDecoder(file, buffer) -- bộ giải mã
## love.image
newImageData(path) -- dữ liệu ảnh (pixel)
## love.data
encode(container, format, sourceString) -- mã hoá
decode(container, format, sourceString) -- giải mã
hash(algorithm, data) -- băm
compress(container, format, data) -- nén
decompress(container, format, data) -- giải nén
pack(format, v1, v2) -- đóng gói nhị phân
unpack(format, data) -- giải gói
## love.thread
newThread(path) -- luồng mới
newChannel() -- kênh giao tiếp
getChannel(name) -- kênh theo tên
## love.joystick
getJoysticks() -- danh sách tay cầm
## love.physics
newWorld(xg, yg, sleep) -- thế giới vật lý
newBody(world, x, y, type) -- vật thể
newCircleShape(radius) -- hình tròn
newRectangleShape(width, height) -- hình chữ nhật
newPolygonShape(x1, y1, x2, y2) -- đa giác
newEdgeShape(x1, y1, x2, y2) -- cạnh
newFixture(body, shape, density) -- gắn hình vào vật thể
newDistanceJoint(body1, body2, x1, y1, x2, y2) -- khớp khoảng cách
newRevoluteJoint(body1, body2, x, y) -- khớp bản lề
setMeter(scale) -- pixel/mét
getMeter() -- pixel/mét
## string
format(fmt, ...) -- định dạng chuỗi
sub(s, i, j) -- chuỗi con
len(s) -- độ dài
upper(s) -- chữ hoa
lower(s) -- chữ thường
find(s, pattern, init, plain) -- tìm vị trí
match(s, pattern, init) -- khớp mẫu
gmatch(s, pattern) -- duyệt các khớp
gsub(s, pattern, repl, n) -- thay thế
rep(s, n) -- lặp n lần
reverse(s) -- đảo chuỗi
byte(s, i, j) -- mã byte
char(...) -- chuỗi từ mã byte
## table
insert(t, pos, value) -- chèn phần tử
remove(t, pos) -- xoá phần tử
concat(t, sep, i, j) -- nối thành chuỗi
sort(t, comp) -- sắp xếp
unpack(t, i, j) -- tách thành nhiều giá trị
maxn(t) -- chỉ số số nguyên lớn nhất
## math
floor(x) -- làm tròn xuống
ceil(x) -- làm tròn lên
abs(x) -- giá trị tuyệt đối
sqrt(x) -- căn bậc hai
sin(x) -- sin
cos(x) -- cos
tan(x) -- tan
atan2(y, x) -- góc của (x, y)
atan(x) -- arctan
asin(x) -- arcsin
acos(x) -- arccos
pow(x, y) -- luỹ thừa
exp(x) -- e^x
log(x) -- logarit tự nhiên
log10(x) -- logarit cơ số 10
min(x, ...) -- nhỏ nhất
max(x, ...) -- lớn nhất
random(m, n) -- số ngẫu nhiên
randomseed(x) -- đặt hạt giống
fmod(x, y) -- phần dư
modf(x) -- phần nguyên và phần thập phân
rad(x) -- độ → radian
deg(x) -- radian → độ
pi -- số π
huge -- vô cực
## os
time(t) -- thời gian (giây)
clock() -- thời gian CPU
date(format, time) -- định dạng ngày giờ
getenv(name) -- biến môi trường
exit(code) -- thoát
remove(filename) -- xoá file
rename(old, new) -- đổi tên file
## io
open(filename, mode) -- mở file
read(format) -- đọc
write(...) -- ghi
lines(filename) -- duyệt từng dòng
close(file) -- đóng file
## @global
print(...) -- in ra console
type(v) -- kiểu của giá trị
tostring(v) -- thành chuỗi
tonumber(v, base) -- thành số
pairs(t) -- duyệt mọi cặp key/value
ipairs(t) -- duyệt mảng theo chỉ số
next(t, key) -- phần tử kế tiếp
select(n, ...) -- chọn tham số
require(modname) -- nạp module
pcall(f, ...) -- gọi an toàn (bắt lỗi)
xpcall(f, handler, ...) -- gọi an toàn có xử lý lỗi
error(message, level) -- ném lỗi
assert(v, message) -- khẳng định
setmetatable(t, mt) -- đặt metatable
getmetatable(t) -- lấy metatable
rawget(t, k) -- đọc không qua metatable
rawset(t, k, v) -- ghi không qua metatable
unpack(t, i, j) -- tách bảng
loadstring(s) -- nạp chuỗi thành hàm
## love.graphics
getBackgroundColor() -- màu nền hiện tại
isActive() -- cửa sổ đang hoạt động?
setLineStyle(style) -- kiểu nét ("smooth"/"rough")
setPointSize(size) -- cỡ điểm
## love.audio
setPosition(x, y, z) -- vị trí người nghe
## love.filesystem
newFileData(contents, name) -- dữ liệu file từ chuỗi
## love.physics
newChainShape(loop, x1, y1, x2, y2) -- chuỗi cạnh
newMouseJoint(body, x, y) -- khớp chuột
newPrismaticJoint(body1, body2, x, y, ax, ay) -- khớp trượt
newWeldJoint(body1, body2, x, y) -- khớp hàn
newWheelJoint(body1, body2, x, y, ax, ay) -- khớp bánh xe
"""
    static let python = """
## @global
print(*values, sep=" ", end="\\n") -- in ra màn hình
input(prompt) -- đọc một dòng nhập
len(obj) -- độ dài
range(start, stop, step) -- dãy số
int(x) -- thành số nguyên
float(x) -- thành số thực
str(x) -- thành chuỗi
bool(x) -- thành bool
list(iterable) -- tạo list
dict(**kwargs) -- tạo dict
set(iterable) -- tạo set
tuple(iterable) -- tạo tuple
type(obj) -- kiểu của đối tượng
isinstance(obj, cls) -- kiểm tra kiểu
sum(iterable, start) -- tổng
min(iterable) -- nhỏ nhất
max(iterable) -- lớn nhất
abs(x) -- giá trị tuyệt đối
round(x, ndigits) -- làm tròn
sorted(iterable, key, reverse) -- trả về list đã sắp xếp
reversed(seq) -- duyệt ngược
enumerate(iterable, start) -- (chỉ số, phần tử)
zip(*iterables) -- ghép song song
map(func, iterable) -- áp hàm lên từng phần tử
filter(func, iterable) -- lọc phần tử
any(iterable) -- có phần tử đúng?
all(iterable) -- mọi phần tử đúng?
open(file, mode, encoding) -- mở file
repr(obj) -- biểu diễn chuỗi
chr(i) -- mã → ký tự
ord(c) -- ký tự → mã
hex(x) -- số → chuỗi hex
bin(x) -- số → chuỗi nhị phân
divmod(a, b) -- (thương, dư)
pow(x, y) -- luỹ thừa
hasattr(obj, name) -- có thuộc tính?
getattr(obj, name, default) -- lấy thuộc tính
setattr(obj, name, value) -- đặt thuộc tính
super() -- lớp cha
callable(obj) -- gọi được?
id(obj) -- định danh đối tượng
dir(obj) -- liệt kê thuộc tính
help(obj) -- trợ giúp
exit(code) -- thoát chương trình
## str
join(iterable) -- nối các chuỗi bằng chuỗi này
split(sep, maxsplit) -- tách chuỗi
strip(chars) -- cắt khoảng trắng hai đầu
lstrip(chars) -- cắt đầu
rstrip(chars) -- cắt cuối
replace(old, new, count) -- thay thế
upper() -- chữ hoa
lower() -- chữ thường
title() -- Viết Hoa Từng Từ
capitalize() -- hoa chữ đầu
startswith(prefix) -- bắt đầu bằng?
endswith(suffix) -- kết thúc bằng?
find(sub, start, end) -- tìm vị trí (-1 nếu không có)
index(sub) -- vị trí (lỗi nếu không có)
count(sub) -- đếm
format(*args, **kwargs) -- định dạng
isdigit() -- toàn chữ số?
isalpha() -- toàn chữ cái?
splitlines() -- tách theo dòng
zfill(width) -- đệm số 0
center(width, fill) -- căn giữa
encode(encoding) -- thành bytes
## list
append(x) -- thêm vào cuối
extend(iterable) -- nối thêm
insert(i, x) -- chèn tại i
remove(x) -- xoá phần tử đầu tiên bằng x
pop(i) -- lấy ra và xoá
index(x) -- vị trí của x
count(x) -- đếm x
sort(key, reverse) -- sắp xếp tại chỗ
reverse() -- đảo tại chỗ
copy() -- bản sao nông
clear() -- xoá hết
## dict
keys() -- các khoá
values() -- các giá trị
items() -- các cặp (khoá, giá trị)
get(key, default) -- lấy giá trị an toàn
pop(key, default) -- lấy ra và xoá
update(other) -- gộp
setdefault(key, default) -- đặt mặc định
clear() -- xoá hết
copy() -- bản sao nông
## os
getcwd() -- thư mục hiện tại
listdir(path) -- liệt kê thư mục
path -- tiện ích đường dẫn
remove(path) -- xoá file
mkdir(path) -- tạo thư mục
environ -- biến môi trường
## math
sqrt(x) -- căn bậc hai
floor(x) -- làm tròn xuống
ceil(x) -- làm tròn lên
sin(x) -- sin
cos(x) -- cos
tan(x) -- tan
log(x, base) -- logarit
pi -- số π
e -- số e
pow(x, y) -- luỹ thừa
gcd(a, b) -- ước chung lớn nhất
factorial(n) -- giai thừa
hypot(x, y) -- cạnh huyền
radians(x) -- độ → radian
degrees(x) -- radian → độ
## random
random() -- số thực [0, 1)
randint(a, b) -- số nguyên a..b
choice(seq) -- chọn ngẫu nhiên
shuffle(x) -- xáo trộn
uniform(a, b) -- số thực a..b
seed(a) -- đặt hạt giống
sample(population, k) -- lấy k phần tử
## sys
argv -- tham số dòng lệnh
exit(code) -- thoát
version -- phiên bản Python
path -- đường dẫn tìm module
stdin -- đầu vào chuẩn
stdout -- đầu ra chuẩn
## time
time() -- giây từ epoch
sleep(secs) -- ngủ
perf_counter() -- đồng hồ chính xác
strftime(format) -- định dạng giờ
## json
dumps(obj, indent) -- đối tượng → chuỗi JSON
loads(s) -- chuỗi JSON → đối tượng
dump(obj, fp) -- ghi JSON vào file
load(fp) -- đọc JSON từ file
"""
    static let cpp = """
## std
cout -- luồng xuất chuẩn
cin -- luồng nhập chuẩn
cerr -- luồng lỗi chuẩn
endl -- xuống dòng và flush
string -- chuỗi
vector<T> -- mảng động
map<K, V> -- bảng ánh xạ có thứ tự
unordered_map<K, V> -- bảng băm
set<T> -- tập có thứ tự
unordered_set<T> -- tập băm
pair<A, B> -- cặp giá trị
array<T, N> -- mảng cỡ cố định
queue<T> -- hàng đợi
stack<T> -- ngăn xếp
deque<T> -- hàng đợi hai đầu
list<T> -- danh sách liên kết
optional<T> -- giá trị có thể trống
shared_ptr<T> -- con trỏ chia sẻ
unique_ptr<T> -- con trỏ duy nhất
make_shared<T>(args) -- tạo shared_ptr
make_unique<T>(args) -- tạo unique_ptr
make_pair(a, b) -- tạo cặp
move(x) -- chuyển quyền sở hữu
swap(a, b) -- hoán đổi
sort(first, last, comp) -- sắp xếp
reverse(first, last) -- đảo ngược
find(first, last, value) -- tìm phần tử
min(a, b) -- nhỏ nhất
max(a, b) -- lớn nhất
abs(x) -- giá trị tuyệt đối
sqrt(x) -- căn bậc hai
pow(x, y) -- luỹ thừa
to_string(x) -- số → chuỗi
stoi(s) -- chuỗi → int
stod(s) -- chuỗi → double
getline(cin, str) -- đọc cả dòng
thread -- luồng
mutex -- khoá loại trừ
function<R(Args)> -- hàm đóng gói
## @global
printf(format, ...) -- in có định dạng
scanf(format, ...) -- đọc có định dạng
puts(s) -- in chuỗi và xuống dòng
malloc(size) -- cấp phát bộ nhớ
free(ptr) -- giải phóng
strlen(s) -- độ dài chuỗi C
strcmp(a, b) -- so sánh chuỗi C
strcpy(dst, src) -- chép chuỗi C
memcpy(dst, src, n) -- chép bộ nhớ
memset(ptr, value, n) -- đặt giá trị bộ nhớ
rand() -- số ngẫu nhiên
srand(seed) -- hạt giống
exit(code) -- thoát
atoi(s) -- chuỗi → int
fopen(path, mode) -- mở file
fclose(f) -- đóng file
"""
    static let js = """
## console
log(...args) -- in ra console
error(...args) -- in lỗi
warn(...args) -- in cảnh báo
table(data) -- in bảng
## Math
floor(x) -- làm tròn xuống
ceil(x) -- làm tròn lên
round(x) -- làm tròn
random() -- số ngẫu nhiên [0, 1)
max(...values) -- lớn nhất
min(...values) -- nhỏ nhất
abs(x) -- giá trị tuyệt đối
sqrt(x) -- căn bậc hai
pow(x, y) -- luỹ thừa
sin(x) -- sin
cos(x) -- cos
PI -- số π
## Array
push(...items) -- thêm vào cuối
pop() -- lấy phần tử cuối
shift() -- lấy phần tử đầu
unshift(...items) -- thêm vào đầu
map(fn) -- biến đổi từng phần tử
filter(fn) -- lọc phần tử
reduce(fn, init) -- gộp thành một giá trị
forEach(fn) -- duyệt từng phần tử
find(fn) -- phần tử đầu tiên khớp
findIndex(fn) -- vị trí phần tử khớp
includes(value) -- có chứa?
indexOf(value) -- vị trí
join(sep) -- nối thành chuỗi
slice(start, end) -- cắt mảng con
splice(start, deleteCount, ...items) -- sửa tại chỗ
sort(compare) -- sắp xếp
reverse() -- đảo ngược
concat(...arrays) -- nối mảng
some(fn) -- có phần tử khớp?
every(fn) -- mọi phần tử khớp?
length -- độ dài
## JSON
stringify(value, replacer, space) -- đối tượng → chuỗi JSON
parse(text) -- chuỗi JSON → đối tượng
## Object
keys(obj) -- các khoá
values(obj) -- các giá trị
entries(obj) -- các cặp [khoá, giá trị]
assign(target, ...sources) -- gộp đối tượng
freeze(obj) -- đóng băng
## document
getElementById(id) -- phần tử theo id
querySelector(selector) -- phần tử đầu tiên khớp
querySelectorAll(selector) -- mọi phần tử khớp
createElement(tag) -- tạo phần tử
addEventListener(type, listener) -- lắng nghe sự kiện
## @global
setTimeout(fn, ms) -- chạy sau ms mili giây
setInterval(fn, ms) -- chạy lặp lại
parseInt(s, radix) -- chuỗi → số nguyên
parseFloat(s) -- chuỗi → số thực
fetch(url, options) -- gọi HTTP
alert(message) -- hộp thông báo
"""
    static let twoo = """
## system
file -- thao tác file
console -- thao tác terminal (màu, cỡ)
cursor -- con trỏ terminal
## system.file
read(path) -- đọc file thành chuỗi
write(path, text) -- ghi file
append(path, text) -- nối vào file
exists(path) -- có tồn tại?
delete(path) -- xoá file
size(path) -- kích thước (byte)
## system.console
size() -- cỡ terminal (cột, hàng)
clear() -- xoá màn hình terminal
save() -- lưu nội dung terminal
load() -- khôi phục nội dung terminal
## system.cursor
pos() -- vị trí con trỏ
move(x, y) -- dời con trỏ
show() -- hiện con trỏ
hide() -- ẩn con trỏ
## @global
alloc(size) -- cấp phát bộ nhớ
free(ptr) -- giải phóng
peek(addr) -- đọc byte
poke(addr, value) -- ghi byte
delay_ms(n) -- ngủ n mili giây
delay_s(n) -- ngủ n giây
delay_us(n) -- ngủ n micro giây
time_ms() -- thời gian (ms)
time_s() -- thời gian (giây)
len(x) -- độ dài
random(a, b) -- số ngẫu nhiên
"""
}
