#!/system/bin/sh
# WSA scudo allocator crash fix (MustardChef/WSABuilds#685).
#
# Root cause: under houdini ARM translation the scudo allocator's per-thread
# TSD walkers in the runtime APEX libc dereference a stale region pointer,
# crashing arm64 apps in scudo_mallinfo+128 (libc BuildId
# 76cb658c499bceaab85932d1254e26df). This ships a patched libc and bind-mounts
# it over the APEX libc at boot, then reloads the framework so processes pick
# it up. The on-disk APEX is left untouched (it is integrity-protected).
#
# Fail-safe: any guard mismatch => exit 0, stock behaviour, never boot-loop.
MODDIR=/vendor/etc
TGT=/apex/com.android.runtime/lib64/bionic/libc.so
SRC=$MODDIR/libc_scudo_patched.so
LOG=/dev/kmsg

echo "libc_scudo_fix: start" > "$LOG"

# Wait for the runtime APEX to be activated and boot to complete.
i=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ $i -lt 90 ]; do
  sleep 2; i=$((i+2))
done
[ "$(getprop sys.boot_completed)" = "1" ] || exit 0
[ -f "$TGT" ] || exit 0
[ -f "$SRC" ] || exit 0

# Already patched?
grep -q " $TGT " /proc/self/mountinfo && exit 0

# BuildId guard: only patch the exact libc build this payload was made for.
BID=76cb658c499bceaab85932d1254e26df
toybox xxd -p -l 65536 "$TGT" | tr -d '\n' | grep -q "$BID" || { echo "libc_scudo_fix: BuildId mismatch, skip" > "$LOG"; exit 0; }
# Stock-byte guard at the patch site.
[ "$(toybox xxd -s 0x49eb2 -l 1 -p "$TGT")" = "74" ] || exit 0

chcon u:object_r:system_lib_file:s0 "$SRC" 2>/dev/null
chmod 644 "$SRC"
mount --bind "$SRC" "$TGT" || { echo "libc_scudo_fix: bind failed" > "$LOG"; exit 0; }
echo "libc_scudo_fix: mounted patched libc" > "$LOG"

# Reload framework so running processes map the patched libc.
stop
sleep 3
start
echo "libc_scudo_fix: framework reloaded" > "$LOG"
