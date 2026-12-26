#!/bin/zsh
# cua_matrix.sh — 6 层 CUA 探针矩阵（一条命令全表）
HOST="/Applications/DeepSeek Harness.app/Contents/Resources/app/dsh/node_modules/@deepseek-ai"
TCC="$HOME/Library/Application Support/com.apple.TCC/TCC.db"
PASS=0; FAIL=0
chk() { if [ "$2" = "1" ]; then echo "PASS L$1: $3"; PASS=$((PASS+1)); else echo "FAIL L$1: $3"; FAIL=$((FAIL+1)); fi }

# L1 display: CG 看得见活动显示
L1=$(osascript -l JavaScript -e 'ObjC.import("CoreGraphics"); var c=Ref(); $.CGGetOnlineDisplayList(8,NULL,c); c[0]>0?"1":"0"' 2>/dev/null | tail -1)
chk 1 "$L1" "CG online display >0"

# L2 TCC ScreenCapture: screencapture 二进制或 osascript 授权行存在
L2=$(sqlite3 "$TCC" "SELECT COUNT(*) FROM access WHERE service='kTCCServiceScreenCapture' AND auth_value=2 AND client IN ('/usr/sbin/screencapture','/usr/bin/osascript','/bin/zsh');" 2>/dev/null)
chk 2 "$([ "$L2" -gt 0 ] && echo 1)" "TCC ScreenCapture rows (screencapture/osascript/zsh)"

# L3 实拍: osascript CGDisplayCreateImage 落盘
rm -f /tmp/mx_shot.png
osascript -l JavaScript -e 'ObjC.import("CoreGraphics");ObjC.import("AppKit");var img=$.CGDisplayCreateImage(1);var rep=$.NSBitmapImageRep.alloc.initWithCGImage(img);var png=rep.representationUsingTypeProperties($.NSBitmapImageFileTypePNG,$({}));png.writeToFileAtomically("/tmp/mx_shot.png",true);' >/dev/null 2>&1
L3=$([ -s /tmp/mx_shot.png ] && echo 1 || echo 0)
chk 3 "$L3" "real screenshot bytes (/tmp/mx_shot.png)"

# L4 TCC Accessibility: cliclick/osascript 授权行
L4=$(sqlite3 "$TCC" "SELECT COUNT(*) FROM access WHERE service='kTCCServiceAccessibility' AND auth_value=2 AND (client='/usr/local/bin/cliclick' OR client='/usr/bin/osascript');" 2>/dev/null)
chk 4 "$([ "$L4" -gt 0 ] && echo 1)" "TCC Accessibility rows (cliclick/osascript)"

# L5 注入落地: cliclick p 读光标（无副作用）
P=$(/usr/local/bin/cliclick p 2>/dev/null)
L5=$(echo "$P" | grep -qE "^[0-9]+,[0-9]+" && echo 1 || echo 0)
chk 5 "$L5" "CGEvent probe: cliclick p -> $P"

# L6 CUA socket/helper: dsh-cua-native 活 or 可拉起
CUA_PROC=$(pgrep -fl "dsh-cua-native" | head -1)
L6=$([ -n "$CUA_PROC" ] && echo 1 || echo 0)
chk 6 "$L6" "dsh-cua-native helper running (${CUA_PROC:0:60})"

echo "=== MATRIX: PASS=$PASS FAIL=$FAIL ==="
[ $FAIL -eq 0 ]
