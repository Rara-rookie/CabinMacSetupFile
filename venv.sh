alias d='cd ~/Desktop'
# 프로젝트 폴더에서 source /path/to/venv.sh [setup|on|off]
# setup(기본값)은 pip 업그레이드와 의존성 설치까지 하고, on은 설치 단계를 건너뜁니다.
if [[ -n ${ZSH_VERSION:-} && $ZSH_EVAL_CONTEXT != *:file ]] ||
   [[ -n ${BASH_VERSION:-} && ${BASH_SOURCE[0]} == "$0" ]]; then
    echo '현재 터미널에서 source ./venv.sh 로 실행하세요.' >&2
    exit 2
fi

_codyssey_venv() {
    local action=${1:-setup} dir="$PWD/.venv" req name original
    case "$action" in
        off)
            if [[ -n ${_codyssey_active:-} ]]; then
                deactivate
            fi
            return 0 ;;
        setup|on) ;;
        *) echo '사용법: source ./venv.sh [setup|on|off]' >&2; return 2 ;;
    esac

    if [[ -n ${VIRTUAL_ENV:-} && ( $VIRTUAL_ENV != "$dir" || -z ${_codyssey_active:-} ) ]]; then
        echo '기존 가상환경을 먼저 deactivate 하세요.\nsource ./venv.sh off 또는 deactivate 를 터미널에 입력하세요' >&2
        return 1
    fi

    if [[ ! -e "$dir" ]]; then
        if ! command python3.12 -V >/dev/null 2>&1; then
            echo 'python3.12를 찾지 못했습니다. Homebrew 사용 시 brew install python@3.12 를 실행하세요.' >&2
            return 1
        fi
        command python3.12 -m venv "$dir" || return 1
    fi
    if [[ ! -f "$dir/bin/activate" ]] || ! "$dir/bin/python" -I -c '
import os, sys
sys.exit(not (sys.version_info[:2] == (3, 12) and sys.prefix != sys.base_prefix
              and os.path.samefile(sys.prefix, sys.argv[1])))' "$dir"; then
        echo '기존 .venv가 유효한 Python 3.12 환경인지 확인하세요. 자동 삭제하지 않습니다.' >&2
        return 1
    fi

    if [[ $action == setup ]]; then
        "$dir/bin/python" -I -m pip install --upgrade pip ||
            echo 'pip 업그레이드에 실패해 기존 버전을 그대로 사용합니다.' >&2
        for req in requirement.txt requirements.txt; do
            if [[ -f "$req" ]]; then
                "$dir/bin/python" -I -m pip install -r "$req" || return 1
                break
            fi
        done
    fi
    [[ -z ${_codyssey_active:-} ]] || return 0

    source "$dir/bin/activate" || return 1
    if [[ $VIRTUAL_ENV != "$dir" ]]; then
        deactivate
        echo '가상환경 경로가 변경되었습니다. 현재 폴더에서 .venv를 다시 만드세요.' >&2
        return 1
    fi

    # 표준 deactivate의 PATH 및 프롬프트 복구 동작을 보존합니다.
    if [[ -n ${ZSH_VERSION:-} ]]; then
        functions -c deactivate _codyssey_deactivate
        _codyssey_aliases=$(alias -L python python3 pip pip3 2>/dev/null || :)
    else
        original=$(declare -f deactivate)
        eval "_codyssey_deactivate${original#deactivate}"
        _codyssey_aliases=$(alias python python3 pip pip3 2>/dev/null || :)
    fi
    _codyssey_active=1
    for name in python python3 pip pip3; do
        unalias "$name" 2>/dev/null || :
    done

    deactivate() {
        _codyssey_deactivate "$@"
        eval "$_codyssey_aliases"
        unset _codyssey_aliases _codyssey_active
        unset -f _codyssey_deactivate
        if [[ -n ${_codyssey_uv_aliases:-} ]]; then
            _codyssey_restore_uv_aliases
        fi
    }
    printf '가상환경 활성화: %s\n' "$VIRTUAL_ENV"
}

if _codyssey_venv "$@"; then
    unset -f _codyssey_venv
else
    unset -f _codyssey_venv
    return 1
fi
