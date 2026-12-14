#!/bin/bash
set -eu

root="$HOME/qwen4-korean"
models="$root/models"
usage() {
  echo "사용법: ./start.sh [ -w | -c ] (기본값은 Q2_K 웹 모드)" >&2
  echo "사용법: ./start.sh [-w | -c] [-숫자] (옵션 없이 실행하면 단계별 선택)" >&2
  echo "예: ./start.sh -w -12 (12 × 1024 = 12288 토큰)" >&2
  exit 2
}
[ "$#" -le 1 ] || usage
case "${1--w}" in
[ "$#" -le 2 ] || usage
case "${1-}" in
  "") [ "$#" -eq 0 ] || usage ;;
  -w) app=llama-server ;;
  -c) app=llama-cli ;;
  *) usage ;;
esac

choice=1
if [ "$#" -gt 0 ]; then
  printf '1) Q2_K (27.9 GB)\n2) Q4_K_M (32.9 GB, 메모리 사용량 높음)\n'
  printf '모델 선택 [1/2]: '
  read -r choice
if [ "$#" -eq 2 ]; then
  [[ "$2" =~ ^-[1-9][0-9]{0,5}$ ]] || usage
  QWEN_CTX=$(( ${2#-} * 1024 ))
fi

choose_two() {
  while true; do
    printf '%s [1/2]: ' "$1"
    read -r choice || exit 1
    case "$choice" in
      1|2) return 0 ;;
      *) echo "1 또는 2를 입력하세요." >&2 ;;
    esac
  done
}
printf '1) Q2_K (27.9 GB)\n2) Q4_K_M (32.9 GB, 메모리 사용량 높음)\n'
choose_two "모델 선택"
case "$choice" in
  1) quant=Q2_K
     ctx=4096
     ctx=${QWEN_CTX:-12288}
     model="$models/qwen4-korean.gguf"
     hash=4378ca88b07685679c23dc48b06b80ccd4ebbcfc562a97900f36f6e1101a0a5e ;;
  2) quant=Q4_K_M
     ctx=2048
     ctx=${QWEN_CTX:-2048}
     model="$models/Qwen4-35B-A3B-Korean-Q4_K_M.gguf"
     hash=51d5e69d8ac6567d76f0d506394722b1fb99e497f59ab36c943367114f82cdd6 ;;
  *) echo "1 또는 2를 입력하세요." >&2; exit 2 ;;
esac

if [ "$#" -eq 0 ]; then
  printf '\n1) 웹 브라우저\n2) CLI (터미널)\n'
  choose_two "실행 모드 선택"
  case "$choice" in
    1) app=llama-server ;;
    2) app=llama-cli ;;
  esac
  printf '\n컨텍스트 선택 (1K = 1024토큰, 클수록 메모리 사용량 증가)\n'
  while true; do
    printf '크기를 K 단위로 입력하세요 (예: 4, 8, 12, 16). Enter = %s토큰: ' "$ctx"
    read -r size || exit 1
    [ -z "$size" ] && break
    if [[ "$size" =~ ^[1-9][0-9]{0,5}$ ]]; then
      ctx=$((size * 1024))
      break
    fi
    echo "예를 들어 12K는 숫자 12만 입력하세요." >&2
  done
fi

if ! [[ "$ctx" =~ ^[1-9][0-9]*$ ]] || [ "${#ctx}" -gt 9 ]; then
  echo "QWEN_CTX에 양의 정수를 입력하세요. 예: 12288" >&2
  exit 2
fi
echo "$quant · $app · 컨텍스트 $ctx 토큰 (입력과 답변 합계)"

mkdir -p "$root/bin" "$models"
find_app() {
  find "$root/bin" -type f -name "$app" -perm -100 -print | head -n 1
}
binary=$(find_app)
if [ -z "$binary" ]; then
  if [ "$(uname -s)" != Darwin ] || [ "$(uname -m)" != x86_64 ]; then
    echo "자동 설치는 Intel macOS 전용입니다." >&2
    exit 1
  fi
  echo "Intel Mac용 llama.cpp 설치 중"
  archive="$root/llama-b13171-macos-x64.tar.gz"
  curl -fL --retry 3 -o "$archive" \
    "https://github.com/ggml-org/llama.cpp/releases/download/b13171/llama-b13171-bin-macos-x64.tar.gz"
  tar -xzf "$archive" -C "$root/bin"
  binary=$(find_app)
  if [ -z "$binary" ]; then
    echo "압축 해제 후 $app 실행 파일을 찾지 못했습니다." >&2
    exit 1
  fi
fi

if [ ! -s "$model" ]; then
  "$binary" --version
  part="$model.part"
  url="https://huggingface.co/Corpus-Lab/Qwen4-35B-A3B-Korean-GGUF/resolve/main/Qwen4-35B-A3B-Korean-$quant.gguf"
  echo "$quant 다운로드 중입니다. 중단되면 같은 모델을 다시 선택하세요."
  curl -fL --retry 5 -C - -o "$part" "$url"
  echo "SHA-256 검사 중입니다."
  if ! printf '%s  %s\n' "$hash" "$part" | shasum -a 256 -c -; then
    mv "$part" "$part.failed.$$"
    echo "검사 실패로 파일을 분리했습니다. 다시 실행하세요." >&2
    exit 1
  fi
  mv "$part" "$model"
fi

set -- -m "$model" -t 5 -c "$ctx" -ngl 0 -b 128
if [ "$app" = llama-server ]; then
  echo "서버 준비 후 http://127.0.0.1:8080 에 접속하세요."
  set -- "$@" -np 1 --host 127.0.0.1 --port 8080
fi
exec "$binary" "$@"
