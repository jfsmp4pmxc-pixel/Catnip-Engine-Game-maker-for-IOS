#!/bin/bash
# Build module trình biên dịch 2oLang cho iOS arm64 (libcatnip2o.dylib) từ TwooLang/*.cpp + TwooLang/TwooBridge.cpp.
#   OUT=<thư mục> (mặc định ./twoo-pack)   VERSION=<chuỗi phiên bản ghi vào module>
# Xuất: twoo_compile, twoo_run_image, twoo_set_terminal, twoo_module_version. Workflow chính gọi script này để đưa module đi kèm app (Modules/). Chưa kiểm chứng.
set -euo pipefail
OUT="${OUT:-$PWD/twoo-pack}"
VERSION="${VERSION:-$(date -u +%Y%m%d)-$(git rev-parse --short HEAD 2>/dev/null || echo dev)}"
mkdir -p "$OUT"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
SRCS=$(ls TwooLang/*.cpp)
xcrun --sdk iphoneos clang++ -arch arm64 -miphoneos-version-min=15.0 -isysroot "$SDK" \
  -std=c++17 -O2 -fvisibility=hidden -dynamiclib \
  -DTWOO_AS_LIBRARY=1 -DTWOO_MODULE_VERSION="\"$VERSION\"" \
  -install_name @rpath/libcatnip2o.dylib \
  $SRCS -o "$OUT/libcatnip2o.dylib"
# twoo_* phải được xuất dù -fvisibility=hidden: kiểm lại bằng nm
nm -gU "$OUT/libcatnip2o.dylib" | grep -E "twoo_(compile|run_image|set_terminal|module_version)" | tee "$OUT/exports.txt"
test "$(wc -l < "$OUT/exports.txt")" -ge 4
# Ký ad-hoc (app cần quyền JIT / tiêm bằng TrollFools nếu iOS không nạp dylib ngoài)
codesign -f -s - "$OUT/libcatnip2o.dylib" || true
ls -l "$OUT/libcatnip2o.dylib"
