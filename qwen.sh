bash <<'INSTALL'
set -e

ROOT="$HOME/qwen4-korean"
mkdir -p "$ROOT/bin" "$ROOT/models"
cd "$ROOT"

echo "=== 1. Intel Mac용 llama.cpp 다운로드 ==="

curl -fL --retry 3 \
  "https://github.com/ggml-org/llama.cpp/releases/download/b13171/llama-b13171-bin-macos-x64.tar.gz" \
  -o llama.tar.gz

tar -xzf llama.tar.gz -C "$ROOT/bin"

SERVER="$(find "$ROOT/bin" -type f -name llama-server | head -n 1)"

if [ -z "$SERVER" ]; then
  echo "llama-server를 찾을 수 없습니다."
  exit 1
fi

"$SERVER" --version

echo "=== 2. Qwen4 한국어 모델 다운로드 (27.9GB) ==="

MODEL="$ROOT/models/qwen4-korean.gguf"

if [ ! -f "$MODEL" ]; then
  curl -fL -C - --retry 5 \
    "https://huggingface.co/Corpus-Lab/Qwen4-35B-A3B-Korean-GGUF/resolve/main/Qwen4-35B-A3B-Korean-Q2_K.gguf" \
    -o "$MODEL.part"

  echo "=== 3. 다운로드 무결성 검사 ==="

  echo "4378ca88b07685679c23dc48b06b80ccd4ebbcfc562a97900f36f6e1101a0a5e  $MODEL.part" \
    | shasum -a 256 -c -

  mv "$MODEL.part" "$MODEL"
fi

echo "=== 4. 실행 스크립트 생성 ==="

cat > "$ROOT/start.sh" <<'START'
#!/bin/bash
set -e

ROOT="$HOME/qwen4-korean"
SERVER="$(find "$ROOT/bin" -type f -name llama-server | head -n 1)"

exec "$SERVER" \
  -m "$ROOT/models/qwen4-korean.gguf" \
  -t 5 \
  -c 4096 \
  -ngl 0 \
  -b 128 \
  -np 1 \
  --host 127.0.0.1 \
  --port 8080
START

chmod +x "$ROOT/start.sh"

echo "=== 설치 완료 ==="
echo "접속 주소 http://localhost:8080"

"$ROOT/start.sh"
INSTALL
