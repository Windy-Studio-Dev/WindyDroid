#!/bin/bash
# Export the symbols KernelSU's LKM build needs.
#
# Building KernelSU as a loadable module (CONFIG_KSU=m) means modpost must
# resolve every external symbol against the kernel's Module.symvers. Four of
# them are present in vmlinux but not exported, so modpost fails with
#     ERROR: modpost: "path_umount" [drivers/kernelsu/kernelsu.ko] undefined!
#
# Upstream GKI kernels export these (KernelSU's non-GKI guide patches them in
# for exactly this reason); kernel/common at 5b153f18 does not. Adding
# EXPORT_SYMBOL_GPL is the minimal, upstream-compatible fix: it changes no
# behaviour, only the symbol visibility that the module loader needs.
#
# __x64_sys_close is the syscall itself; KernelSU hooks it via the syscall
# dispatcher, so it only needs the symbol to exist for the reference to link.
set -e
K=/home/buildaosp/kernel-src/common

add_export() {
    local file=$1 anchor=$2 sym=$3
    if grep -q "EXPORT_SYMBOL.*\b$sym\b" "$file"; then
        echo "  $sym: already exported"
        return
    fi
    # Insert right after the function's closing brace line that follows the anchor.
    python3 - "$file" "$anchor" "$sym" <<'PYEOF'
import sys, re, pathlib
path, anchor, sym = sys.argv[1], sys.argv[2], sys.argv[3]
p = pathlib.Path(path)
s = p.read_text(encoding="utf-8")
idx = s.find(anchor)
if idx < 0:
    print(f"  {sym}: anchor not found in {path}")
    sys.exit(1)
# Walk to the end of the function: first line that is exactly "}" at column 0
pos = s.find("\n}\n", idx)
if pos < 0:
    print(f"  {sym}: closing brace not found")
    sys.exit(1)
insert_at = pos + len("\n}\n")
s = s[:insert_at] + f"EXPORT_SYMBOL_GPL({sym});\n" + s[insert_at:]
p.write_text(s, encoding="utf-8")
print(f"  {sym}: exported in {path}")
PYEOF
}

echo "[exports] kallsyms_lookup_size_offset"
add_export "$K/kernel/kallsyms.c" "int kallsyms_lookup_size_offset(" "kallsyms_lookup_size_offset"

echo "[exports] strncpy_from_user_nofault"
add_export "$K/mm/maccess.c" "long strncpy_from_user_nofault(" "strncpy_from_user_nofault"

echo "[exports] path_umount"
add_export "$K/fs/namespace.c" "int path_umount(struct path *path, int flags)" "path_umount"

echo "[exports] __x64_sys_close"
# SYSCALL_DEFINE1(close, ...) expands to __x64_sys_close on x86_64; the macro
# hides the real name, so append the export after the definition block.
if grep -q "EXPORT_SYMBOL.*__x64_sys_close" "$K/fs/open.c"; then
    echo "  __x64_sys_close: already exported"
else
    python3 - "$K/fs/open.c" <<'PYEOF'
import sys, pathlib
p = pathlib.Path(sys.argv[1])
s = p.read_text(encoding="utf-8")
anchor = "SYSCALL_DEFINE1(close, unsigned int, fd)"
idx = s.find(anchor)
if idx < 0:
    print("  __x64_sys_close: anchor not found"); sys.exit(1)
pos = s.find("\n}\n", idx)
insert_at = pos + len("\n}\n")
s = s[:insert_at] + "EXPORT_SYMBOL_GPL(__x64_sys_close);\n" + s[insert_at:]
p.write_text(s, encoding="utf-8")
print("  __x64_sys_close: exported in fs/open.c")
PYEOF
fi

echo "EXPORTS_DONE"