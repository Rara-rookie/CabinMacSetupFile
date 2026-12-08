#!/bin/bash
# iMac(macOS)에서 관리자 권한 없이 Parsec을 내려받아 ~/Applications에서 실행합니다.
#
#   bash install-parsec.sh              설치되어 있으면 바로 실행, 없으면 설치 후 실행
#   bash install-parsec.sh --reinstall  앱을 새로 받아 다시 설치 (설정은 유지)

set -euo pipefail

URL="https://builds.parsec.app/package/parsec-macos.pkg"
APP="$HOME/Applications/Parsec.app"
DATA="$HOME/.parsec"
WORK=""

cleanup() { if [ -n "$WORK" ]; then rm -rf "$WORK"; fi; }
trap cleanup EXIT

die() { echo "오류: $*" >&2; exit 1; }

[ "$(uname)" = "Darwin" ] || die "macOS에서만 실행할 수 있습니다."

if [ ! -d "$APP" ] || [ "${1:-}" = "--reinstall" ]; then
    WORK="$(mktemp -d)"

    echo "1/4 다운로드 중..."
    curl -fL --progress-bar -o "$WORK/parsec.pkg" "$URL" || die "다운로드에 실패했습니다."

    echo "2/4 서명 확인 및 압축 해제 중..."
    pkgutil --check-signature "$WORK/parsec.pkg" || die "패키지 서명을 확인할 수 없습니다."
    pkgutil --expand-full "$WORK/parsec.pkg" "$WORK/extracted"
    SRC="$(find "$WORK/extracted" -type d -name "Parsec.app" -print -quit)"
    [ -n "$SRC" ] || die "패키지 안에서 Parsec.app을 찾지 못했습니다."

    echo "3/4 $APP 에 복사 중..."
    pkill -x parsecd 2>/dev/null || true
    mkdir -p "$HOME/Applications"
    rm -rf "$APP"
    ditto "$SRC" "$APP"
else
    echo "이미 설치되어 있어 다운로드를 건너뜁니다."
fi

# 초기 파일이 없으면 'Skel Missing or Broken' 오류가 날 수 있습니다.
# 자동 업데이트된 파일을 덮어쓰지 않도록 없을 때만 복사합니다.
if [ ! -f "$DATA/appdata.json" ]; then
    SKEL="$APP/Contents/Resources/skel"
    [ -d "$SKEL" ] || die "초기 파일 폴더가 없습니다: $SKEL (--reinstall 로 다시 실행하세요)"
    mkdir -p "$DATA"
    cp -R "$SKEL/." "$DATA/"
fi

echo "4/4 Parsec 실행"
open "$APP"
