#!/bin/sh
alias d='cd ~/Desktop'
# zsh / Bash에서 source ./uv.sh 로 설정하고 source ./uv.sh off 로 alias를 복원합니다.
if [ "${1:-}" = off ]; then
    if [ -n "${_codyssey_uv_aliases:-}" ] && [ -n "${_codyssey_active:-}" ]; then
        deactivate
    elif [ -n "${_codyssey_uv_aliases:-}" ]; then
        _codyssey_restore_uv_aliases
    fi
    return 0 2>/dev/null || exit 0
fi

_codyssey_install_uv() {
    local bin_dir="$HOME/.local/bin" installer

    if command -v uv >/dev/null 2>&1; then
        command uv --version
        return $?
    fi

    if [ ! -x "$bin_dir/uv" ]; then
        # 다운로드가 끝난 뒤에만 공식 설치 프로그램을 실행합니다.
        installer=$(curl -fsSL https://astral.sh/uv/install.sh) || return 1
        if [ -z "$installer" ]; then
            echo 'uv 설치 스크립트가 비어 있습니다.' >&2
            return 1
        fi
        printf '%s\n' "$installer" | UV_INSTALL_DIR="$bin_dir" sh || return 1
    fi

    "$bin_dir/uv" --version || return 1
    export PATH="$bin_dir:$PATH"
}

_codyssey_upgrade_pip() {
    local uv_dir prefix
    uv_dir=$(command uv python dir 2>/dev/null) || uv_dir=
    prefix=$(command python3.12 -I -c 'import sys; print(sys.prefix)') || return 1
    # uv가 설치한 Python은 외부 관리 환경으로 표시되어 있어 옵션 없이는 pip가 거부합니다.
    case "$prefix" in
        "${uv_dir:-/nonexistent}"/*)
            command python3.12 -I -m pip install --upgrade --break-system-packages pip ;;
        *)
            command python3.12 -I -m pip install --upgrade pip ;;
    esac
}

_codyssey_setup_python() {
    local name saved python_bin
    _codyssey_install_uv || return 1
    if ! command python3.12 -I -c 'import sys; sys.exit(sys.version_info[:2] != (3, 12))' 2>/dev/null; then
        command uv python install 3.12 || return 1
        python_bin=$(command uv python dir --bin) || return 1
        case ":$PATH:" in
            *":$python_bin:"*) ;;
            *) export PATH="$python_bin:$PATH" ;;
        esac
    fi
    command python3.12 --version || return 1
    _codyssey_upgrade_pip || echo 'pip 업그레이드에 실패해 기존 버전을 그대로 사용합니다.' >&2

    # 반복 실행해도 최초 백업을 유지합니다. venv가 이미 관리하는 alias는 건드리지 않습니다.
    [ -z "${_codyssey_active:-}" ] || return 0
    if [ -z "${_codyssey_uv_aliases:-}" ]; then
        if [ -n "${ZSH_VERSION:-}" ]; then
            saved=$(alias -L python python3 pip pip3 2>/dev/null || :)
        else
            saved=$(alias python python3 pip pip3 2>/dev/null || :)
        fi
        [ -n "$saved" ] || return 0
        _codyssey_uv_aliases=$saved
        _codyssey_restore_uv_aliases() {
            eval "$_codyssey_uv_aliases"
            unset _codyssey_uv_aliases
            unset -f _codyssey_restore_uv_aliases
        }
    fi
    for name in python python3 pip pip3; do
        unalias "$name" 2>/dev/null || :
    done
}

if _codyssey_setup_python; then
    unset -f _codyssey_install_uv _codyssey_upgrade_pip _codyssey_setup_python
else
    unset -f _codyssey_install_uv _codyssey_upgrade_pip _codyssey_setup_python
    echo 'uv 또는 Python 3.12 설정에 실패했습니다.' >&2
    return 1 2>/dev/null || exit 1
fi
