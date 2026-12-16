#!/usr/bin/env bash

# pip package installer
function pip_Package_Install() {
    # Usage:
    # pip_Package_Install numpy
    local PackageName=$1
    local PackageVersion=${2:-""}
    local PythonCMD PipCMD

    if [[ -z "${PackageName}" ]]; then
        colorEcho "${FUCHSIA}Package name${RED} can't empty!"
        return 1
    fi

    PythonCMD=""
    if [[ -x "$(command -v python3)" ]]; then
        PythonCMD="python3"
    elif [[ -x "$(command -v python)" ]]; then
        PythonCMD="python"
    fi

    if [[ -z "${PythonCMD}" ]]; then
        colorEcho "${FUCHSIA}    python${RED} is not installed!"
        return 1
    fi

    # fix: error: externally-managed-environment
    PipCMD="$HOME/.local/bin/pip"
    [[ ! -f "{PipCMD}" ]] && ${PythonCMD} -m venv "$HOME/.local"

    if [[ ! -x "${PipCMD}" ]]; then
        colorEcho "${FUCHSIA}    pip${RED} is not installed!"
        return 1
    fi

    colorEcho "${BLUE}Installing ${FUCHSIA}pip package ${ORANGE}${PackageName}${BLUE}..."
    if [[ -z "${PackageVersion}" ]]; then
        ${PipCMD} install -U "${PackageName}"
    else
        ${PipCMD} install -U "${PackageName}"=="${PackageVersion}"
    fi
}

# pip install packages globally
function gpip() {
    PIP_REQUIRE_VIRTUALENV=false pip "$@"
}

# [How do I allow pip inside anaconda3 venv when pip set to require virtualenv?](https://stackoverflow.com/questions/54263894/how-do-i-allow-pip-inside-anaconda3-venv-when-pip-set-to-require-virtualenv)
function allow_pip_in_conda_environment() {
    # abort if we're not in a conda env (or in the base environment)
    if [[ -z "${CONDA_DEFAULT_ENV}" || "${CONDA_DEFAULT_ENV}" == "base" ]]; then
        echo "Should be run from within a conda environment (not base)"
        return
    fi

    ACTIVATE="$CONDA_PREFIX/etc/conda/activate.d/dont-require-venv-for-pip.sh"
    DEACTIVATE="$CONDA_PREFIX/etc/conda/deactivate.d/require-venv-for-pip.sh"

    # abort if either the activate or the deactivate hook already exists in this env
    if [[ -f "$ACTIVATE" || -f "$DEACTIVATE" ]]; then
        echo "This hook is already installed in this conda environment"
        return
    fi

    # write the hooks (create dirs if they don't exist)
    mkdir -p "$(dirname "$ACTIVATE")"
    mkdir -p "$(dirname "$DEACTIVATE")"
    echo "export PIP_REQUIRE_VIRTUALENV=false" > "$ACTIVATE"
    echo "export PIP_REQUIRE_VIRTUALENV=true" > "$DEACTIVATE"

    # switch off PIP_REQUIRE_VIRTUALENV in the current session as well
    export PIP_REQUIRE_VIRTUALENV=false
}

# install nodejs & npm using fnm
function fnm_Install_Nodejs() {
    local NodeVersion=${1:-"lts"}

    [[ -x "$(command -v node)" && -x "$(command -v npm)" ]] && return 0

    # fnm
    FNM_PATH="$HOME/.local/share/fnm"
    if [ -d "${FNM_PATH}" ]; then
        export PATH="${FNM_PATH}:$PATH"
        eval "$(fnm env --use-on-cd)"
    fi

    if [[ ! -x "$(command -v fnm)" && -f "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/nodejs/fnm_node_installer.sh" ]]; then
        source "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/nodejs/fnm_node_installer.sh"
    fi

    # already installed with fnm & has a default version
    [[ -x "$(command -v node)" && -x "$(command -v npm)" ]] && return 0

    if [[ -x "$(command -v fnm)" ]]; then
        colorEcho "${BLUE}Installing ${FUCHSIA}Nodejs ${YELLOW}${NodeVersion}${BLUE} with ${ORANGE}fnm${BLUE}..."
        case "${NodeVersion}" in
            lts)
                fnm install --lts
                # fnm default lts-latest
                fnm use lts-latest
                ;;
            latest)
                fnm install --latest
                # fnm default latest
                fnm use latest
                ;;
            *)
                fnm install "${NodeVersion}"
                # fnm default "${NodeVersion}"
                fnm use "${NodeVersion}"
        esac
    else
        colorEcho "${RED}fnm${BLUE} is not installed! Please install ${FUCHSIA}fnm${BLUE} first to manage Nodejs versions."
        return 1
    fi
}

# install nodejs
function install_Nodejs() {
    local NodeVersion=${1:-"lts"}

    [[ -x "$(command -v node)" ]] && return 0

    fnm_Install_Nodejs "${NodeVersion}"

    [[ ! -x "$(command -v node)" && "$(command -v mise)" ]] && mise use --global "nodejs@${NodeVersion}"
    [[ ! -x "$(command -v node)" && "$(command -v asdf)" ]] && asdf_App_Install nodejs "${NodeVersion}"

    if [[ -x "$(command -v node)" && -x "$(command -v npm)" ]]; then
        [[ ! -x "$(command -v pnpm)" ]] && npm install -g pnpm

        [[ -s "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/nodejs/npm_config.sh" ]] && \
            source "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/nodejs/npm_config.sh"
    fi
}

function get_npm_package_install_command() {
    unset NPM_INSTALL_CMD

    if [[ -x "$(command -v pnpm)" ]]; then
        NPM_INSTALL_CMD="pnpm add"
    elif [[ -x "$(command -v npm)" ]]; then
        NPM_INSTALL_CMD="npm install"
    else
        return 1
    fi
}

# npm, pnpm: install global package
function npm_Install_Global() {
    local PackageName=$1
    local PackageVersion=${2:-"latest"}

    [[ ! -x "$(command -v npm)" ]] && colorEcho "${FUCHSIA}npm${RED} is not installed!" && return 1

    colorEcho "${BLUE}Installing ${FUCHSIA}${PackageName} ${YELLOW}${PackageVersion}${BLUE}..."
    if [[ -x "$(command -v pnpm)" ]]; then
        pnpm add -g "${PackageName}@${PackageVersion}"
    else
        npm install -g "${PackageName}@${PackageVersion}"
    fi
}

# Check package exists
function checkPackageExists() {
    local PackageName=${1:-""}
    local PackageInfo=""

    [[ -n "${PackageName}" ]] || return 1

    if [[ -x "$(command -v apt-cache)" ]]; then
        PackageInfo=$(apt-cache search --names-only "^${PackageName}$")
        [[ -n "${PackageInfo}" ]] && return 0 || return 1
    fi

    if [[ -x "$(command -v dnf)" ]]; then
        dnf info "${PackageName}" >/dev/null 2>&1 && return 0 || return 1
    fi

    if [[ "$(command -v yay)" ]]; then
        yay -Si "${PackageName}" >/dev/null 2>&1 && return 0 || return 1
    fi

    if [[ -x "$(command -v pacman)" ]]; then
        # pacman -Si "${PackageName}" >/dev/null 2>&1 && return 0 || return 1
        if PackageInfo=$(pacman -Si "${PackageName}" 2>&1); then
            [[ "${PackageInfo}" =~ "Error:" || "${PackageInfo}" =~ "error:" ]] && return 1 || return 0
        fi
    fi

    return 1
}

# Check package is installed
function checkPackageInstalled() {
    local PackageName=${1:-""}
    local PackageLocalFiles=""
    local PackageInstalled="no"

    [[ -n "${PackageName}" ]] || return 1
    [[ -x "$(command -v pacman)" ]] || return 1

    if PackageLocalFiles=$(pacman -Ql "${PackageName##*/}" 2>&1); then
        PackageInstalled="yes"
    else
        if [[ "${PackageLocalFiles}" == *"unimplemented"* ]]; then
            if pacman -Qi "${PackageName##*/}" >/dev/null 2>&1; then
                PackageInstalled="yes"
            fi
        fi
    fi

    [[ "${PackageInstalled}" == "yes" ]] && return 0 || return 1
}

# Check package exist and is not installed
function checkPackageNeedInstall() {
    local PackageName=${1:-""}
    local PackageExist="yes"

    [[ -n "${PackageName}" ]] || return 1
    [[ -x "$(command -v pacman)" ]] || return 1

    if ! checkPackageExists "${PackageName}"; then
        PackageExist="no"
    fi

    if [[ "${PackageExist}" == "yes" ]]; then
        if ! checkPackageInstalled "${PackageName}"; then
            return 0
        fi
    fi

    return 1
}

# Install system built-in repo packages
# PackagesList=(cmake make) && InstallSystemPackages "${BLUE}Checking Pre-requisite packages..." "${PackagesList[@]}"
function InstallSystemPackages() {
    local PreInstallMsg="$1"
    shift
    local InstallList=("$@")
    local PackagesToInstall=()
    local TargetPackage

    [[ -n "${PreInstallMsg}" ]] && colorEcho "${PreInstallMsg}"
    for TargetPackage in "${InstallList[@]}"; do
        colorEchoN "${BLUE}Checking ${FUCHSIA}${TargetPackage}${BLUE}...\033[0K\r"
        if checkPackageNeedInstall "${TargetPackage}"; then
            PackagesToInstall+=("${TargetPackage}")
        fi
    done

    # clear to the end of the line if use `colorEchoN`
    [[ -n "${InstallList[*]}" ]] && tput el

    if [[ -n "${PackagesToInstall[*]}" ]]; then
        colorEcho "${BLUE}Installing ${FUCHSIA}${PackagesToInstall[*]}${BLUE}..."
        if [[ "$(command -v yay)" ]]; then
            yay --noconfirm --needed -S "${PackagesToInstall[@]}"
        else
            sudo pacman --noconfirm -S "${PackagesToInstall[@]}"
        fi
    fi
}

# App installer
function Get_Installer_CURL_Options() {
    local opts

    [[ -z "${READ_ARRAY_OPTS[*]}" ]] && Get_Read_Array_Options

    CURL_CHECK_OPTS=()
    if [[ -n "${INSTALLER_CHECK_CURL_OPTION}" ]]; then
        if ! IFS=" " read -r "${READ_ARRAY_OPTS[@]}" CURL_CHECK_OPTS <<<"${INSTALLER_CHECK_CURL_OPTION}" 2>/dev/null; then
            while read -r opts; do
                CURL_CHECK_OPTS+=("${opts}")
            done < <(tr ' ' '\n'<<<"${INSTALLER_CHECK_CURL_OPTION}")
        fi
    fi
    [[ -z "${CURL_CHECK_OPTS[*]}" ]] && CURL_CHECK_OPTS=(-fsL)

    CURL_DOWNLOAD_OPTS=()
    if [[ -n "${INSTALLER_DOWNLOAD_CURL_OPTION}" ]]; then
        if ! IFS=" " read -r "${READ_ARRAY_OPTS[@]}" CURL_DOWNLOAD_OPTS <<<"${INSTALLER_DOWNLOAD_CURL_OPTION}" 2>/dev/null; then
            while read -r opts; do
                CURL_DOWNLOAD_OPTS+=("${opts}")
            done < <(tr ' ' '\n'<<<"${INSTALLER_DOWNLOAD_CURL_OPTION}")
        fi
    fi
    [[ -z "${CURL_DOWNLOAD_OPTS[*]}" ]] && CURL_DOWNLOAD_OPTS=(-fSL --progress-bar)

    return 0
}

function Get_Installer_AXEL_Options() {
    local opts

    [[ -z "${READ_ARRAY_OPTS[*]}" ]] && Get_Read_Array_Options

    AXEL_DOWNLOAD_OPTS=()
    if [[ -n "${INSTALLER_DOWNLOAD_AXEL_OPTION}" ]]; then
        if ! IFS=" " read -r "${READ_ARRAY_OPTS[@]}" AXEL_DOWNLOAD_OPTS <<<"${INSTALLER_DOWNLOAD_AXEL_OPTION}" 2>/dev/null; then
            while read -r opts; do
                AXEL_DOWNLOAD_OPTS+=("${opts}")
            done < <(echo "${INSTALLER_DOWNLOAD_AXEL_OPTION}" | tr ' ' '\n')
        fi
    fi
    [[ -z "${AXEL_DOWNLOAD_OPTS[*]}" ]] && AXEL_DOWNLOAD_OPTS=(--num-connections=5 --timeout=30 --alternate)

    return 0
}

# Get os type & architecture that match running platform
function App_Installer_Get_OS_Info_Match_Cond() {
    OS_INFO_UNMATCH_COND="polyfill"

    [[ -z "${OS_INFO_RELEASE}" ]] && get_os_release
    [[ -z "${OS_INFO_TYPE}" ]] && get_os_type
    [[ -z "${OS_INFO_ARCH}" ]] && get_arch
    [[ -z "${OS_INFO_ARM_ARCH}" ]] && get_armArch
    [[ -z "${OS_INFO_FLOAT}" ]] && get_arch_float
    [[ -z "${CPU_ARCH_LEVEL}" ]] && get_cpu_arch_level

    OS_INFO_MATCH_RELEASE="${OS_INFO_RELEASE}"
    OS_INFO_MATCH_OPENWRT_BOARD=""
    OS_INFO_MATCH_OPENWRT_ARCH=""
    case "${OS_INFO_RELEASE}" in
        android)
            OS_INFO_MATCH_RELEASE="${OS_INFO_MATCH_RELEASE}|Android|ANDROID"
            ;;
        openwrt)
            OS_INFO_MATCH_RELEASE="${OS_INFO_MATCH_RELEASE}|OpenWrt|OpenWRT|OPENWRT"
            # Filename like: *-openwrt-aarch64_cortex-a53*
            # OPENWRT_BOARD="mediatek/mt7622"
            [[ -r "/etc/os-release" ]] && OS_INFO_MATCH_OPENWRT_BOARD="$(. /etc/os-release && echo "$OPENWRT_BOARD")"
            # OPENWRT_ARCH="aarch64_cortex-a53"
            [[ -r "/etc/os-release" ]] && OS_INFO_MATCH_OPENWRT_ARCH="$(. /etc/os-release && echo "$OPENWRT_ARCH")"
            ;;
    esac

    OS_INFO_MATCH_TYPE="${OS_INFO_TYPE}"
    case "${OS_INFO_TYPE}" in
        darwin)
            OS_INFO_MATCH_TYPE="${OS_INFO_MATCH_TYPE}|osx|os-x|mac|apple"
            ;;
        solaris)
            OS_INFO_MATCH_TYPE="${OS_INFO_MATCH_TYPE}|sunos"
            ;;
    esac

    OS_INFO_MATCH_ARCH="${OS_INFO_ARCH}"
    OS_INFO_MATCH_ARM_ARCH="${OS_INFO_ARM_ARCH}" # armv6, armv7
    case "${OS_INFO_ARCH}" in
        amd64)
            OS_INFO_MATCH_ARCH="${OS_INFO_MATCH_ARCH}|x86_64|x86-64|x64|64bit"
            [[ -n "${OS_INFO_TYPE}" ]] && OS_INFO_MATCH_ARCH="${OS_INFO_MATCH_ARCH}|${OS_INFO_TYPE}64" # linux64
            ;;
        386)
            OS_INFO_MATCH_ARCH="${OS_INFO_MATCH_ARCH}|486|586|686|x86|32bit|ia32"
            [[ -n "${OS_INFO_TYPE}" ]] && OS_INFO_MATCH_ARCH="${OS_INFO_MATCH_ARCH}|${OS_INFO_TYPE}32" # linux32

            [[ -z "${OS_INFO_UNMATCH_COND}" ]] \
                && OS_INFO_UNMATCH_COND="x86_64|x86-64|x64|64bit" \
                || OS_INFO_UNMATCH_COND="${OS_INFO_UNMATCH_COND}|x86_64|x86-64|x64|64bit"

            [[ -n "${OS_INFO_TYPE}" ]] && OS_INFO_UNMATCH_COND="${OS_INFO_UNMATCH_COND}|${OS_INFO_TYPE}64" # linux64
            ;;
        arm64)
            OS_INFO_MATCH_ARCH="${OS_INFO_MATCH_ARCH}|armv8|aarch64"
            ;;
        arm)
            # OS_INFO_MATCH_ARCH="${OS_INFO_MATCH_ARCH}|armv7|arm32v7|armhf|armel"
            [[ -z "${OS_INFO_UNMATCH_COND}" ]] \
                && OS_INFO_UNMATCH_COND="arm64|armv8|aarch64" \
                || OS_INFO_UNMATCH_COND="${OS_INFO_UNMATCH_COND}|arm64|armv8|aarch64"
            ;;
        ppc64le)
            OS_INFO_MATCH_ARCH="${OS_INFO_MATCH_ARCH}|powerpc64le"
            ;;
        ppc64)
            OS_INFO_MATCH_ARCH="${OS_INFO_MATCH_ARCH}|powerpc64"
            [[ -z "${OS_INFO_UNMATCH_COND}" ]] \
                && OS_INFO_UNMATCH_COND="ppc64le|powerpc64le" \
                || OS_INFO_UNMATCH_COND="${OS_INFO_UNMATCH_COND}|ppc64le|powerpc64le"
            ;;
        mips)
            [[ -z "${OS_INFO_UNMATCH_COND}" ]] \
                && OS_INFO_UNMATCH_COND="mips64|mipsle" \
                || OS_INFO_UNMATCH_COND="${OS_INFO_UNMATCH_COND}|mips64|mipsle"
            ;;
        riscv)
            OS_INFO_MATCH_ARCH="${OS_INFO_MATCH_ARCH}|riscv32"
            [[ -z "${OS_INFO_UNMATCH_COND}" ]] \
                && OS_INFO_UNMATCH_COND="riscv64" \
                || OS_INFO_UNMATCH_COND="${OS_INFO_UNMATCH_COND}|riscv64"
            ;;
        loong64)
            OS_INFO_MATCH_ARCH="${OS_INFO_MATCH_ARCH}|loongarch64"
            ;;
    esac

    OS_INFO_MATCH_FLOAT="${OS_INFO_FLOAT}"
    case "${OS_INFO_FLOAT}" in
        hardfloat)
            OS_INFO_MATCH_FLOAT="${OS_INFO_MATCH_FLOAT}|armhf|gnueabihf|musleabihf"
            ;;
        softfloat)
            OS_INFO_MATCH_FLOAT="${OS_INFO_MATCH_FLOAT}|armeabi|armel|gnueabi|musleabi"
            [[ -z "${OS_INFO_UNMATCH_COND}" ]] \
                && OS_INFO_UNMATCH_COND="gnueabihf|musleabihf" \
                || OS_INFO_UNMATCH_COND="${OS_INFO_UNMATCH_COND}|gnueabihf|musleabihf"
            ;;
    esac

    # [sing-box](https://github.com/SagerNet/sing-box/blob/main/.goreleaser.yaml)
    # [Clash.Meta](https://github.com/MetaCubeX/Clash.Meta/blob/Meta/Makefile)
    OS_INFO_MATCH_CPU_LEVEL=""
    [[ CPU_ARCH_LEVEL -le 2 ]] && OS_INFO_MATCH_CPU_LEVEL="amd64-compatible|amd64v1|amd64v2|amd64-v1|amd64-v2"
    [[ CPU_ARCH_LEVEL -ge 3 ]] && OS_INFO_MATCH_CPU_LEVEL="amd64v3|amd64-v3"
}

# Get release version from npm view
# npm view "@openai/codex@latest" version --json
function  App_Installer_Get_Npm_Package_Remote_Version() {
    local package_name=$1
    local register_url=$2

    [[ -z "${package_name}" ]] && colorEcho "${FUCHSIA}Package name${RED} can't empty!" && return 1

    [[ ! -x "$(command -v npm)" ]] && colorEcho "${RED}  npm is not installed!" && return 1

    [[ -z "${register_url}" && -n "${MIRROR_NODEJS_REGISTRY}" ]] && register_url="${MIRROR_NODEJS_REGISTRY}"

    if [[ -n "${register_url}" ]]; then
        INSTALLER_VER_REMOTE=$(npm view "${package_name}@latest" version --json --registry "${register_url}" 2>/dev/null)
    else
        INSTALLER_VER_REMOTE=$(npm view "${package_name}@latest" version --json 2>/dev/null)
    fi

    INSTALLER_VER_REMOTE=$(grep -Eo -m1 '([0-9]{1,}\.)+[0-9]{1,}' <<<"${INSTALLER_VER_REMOTE}" | head -n1)

    [[ -n "${INSTALLER_VER_REMOTE}" ]] && return 0 || return 1
}

# Get release version from pip index
# pip index versions numpy
# pip index versions cudf-cu11 --extra-index-url https://pypi.nvidia.com
function App_Installer_Get_Pip_Package_Remote_Version() {
    local package_name=$1
    local extra_index_url=$2

    [[ -z "${package_name}" ]] && colorEcho "${FUCHSIA}Package name${RED} can't empty!" && return 1

    [[ ! -x "$(command -v pip)" ]] && colorEcho "${RED}  pip is not installed!" && return 1

    if [[ -n "${extra_index_url}" ]]; then
        INSTALLER_VER_REMOTE=$(pip index versions "${package_name}" --extra-index-url "${extra_index_url}" 2>/dev/null)
    else
        INSTALLER_VER_REMOTE=$(pip index versions "${package_name}" 2>/dev/null)
    fi

    INSTALLER_VER_REMOTE=$(grep -i 'Available versions' <<<"${INSTALLER_VER_REMOTE}" | awk -F, '{print $1}' | grep -Eo -m1 '([0-9]{1,}\.)+[0-9]{1,}' | head -n1)

    [[ -n "${INSTALLER_VER_REMOTE}" ]] && return 0 || return 1
}

# Get release version from github repository using github API or extract from github release page
function App_Installer_Get_Remote_Version() {
    local remote_url=$1
    local version_match_pattern=$2
    local jq_match_pattern

    [[ -z "${remote_url}" && -n "${INSTALLER_CHECK_URL}" ]] && remote_url="${INSTALLER_CHECK_URL}"
    [[ -z "${remote_url}" && -n "${INSTALLER_GITHUB_REPO}" ]] && remote_url="https://api.github.com/repos/${INSTALLER_GITHUB_REPO}/releases/latest"

    [[ -z "${remote_url}" ]] && colorEcho "${FUCHSIA}REMOTE URL${RED} can't empty!" && return 1

    INSTALLER_VER_REMOTE=""
    INSTALLER_REMOTE_CONTENT=""
    [[ -z "${INSTALLER_CHECK_URL}" ]] && INSTALLER_CHECK_URL="${remote_url}"

    [[ -z "${CURL_CHECK_OPTS[*]}" ]] && Get_Installer_CURL_Options

    # Get app version
    if [[ "${remote_url}" == "https://api.github.com/repos/"* ]]; then
        # Github repos
        jq_match_pattern=".tag_name"
        if [[ -n "${GITHUB_API_TOKEN}" ]]; then
            # Use Github API token to fix rate limit exceeded
            INSTALLER_REMOTE_CONTENT=$(curl "${CURL_CHECK_OPTS[@]}" -H "Authorization: token ${GITHUB_API_TOKEN}" "${remote_url}" 2>/dev/null)
        else
            INSTALLER_REMOTE_CONTENT=$(curl "${CURL_CHECK_OPTS[@]}" "${remote_url}" 2>/dev/null)
        fi
    else
        INSTALLER_REMOTE_CONTENT=$(curl "${CURL_CHECK_OPTS[@]}" "${remote_url}" 2>/dev/null)
    fi

    if [[ -z "${INSTALLER_REMOTE_CONTENT}" && "${remote_url}" == "https://api.github.com/repos/"* ]]; then
        # Extract from github release page
        if [[ -z "${INSTALLER_REMOTE_CONTENT}" ]]; then
            remote_url="${remote_url//api.github.com\/repos/github.com}"
            INSTALLER_REMOTE_CONTENT=$(curl "${CURL_CHECK_OPTS[@]}" "${remote_url}" 2>/dev/null)

            if [[ -n "${INSTALLER_REMOTE_CONTENT}" ]]; then
                INSTALLER_FROM_GITHUB_RELEASE="yes"
                jq_match_pattern=""
                INSTALLER_VER_REMOTE=$(grep '<title>' <<<"${INSTALLER_REMOTE_CONTENT}" | grep -Eo -m1 '([0-9]{1,}\.)+[0-9]{1,}' | head -n1)
                [[ -z "${INSTALLER_VER_REMOTE}" ]] && INSTALLER_VER_REMOTE=$(grep 'Release' <<<"${INSTALLER_REMOTE_CONTENT}" | grep -Eo -m1 '([0-9]{1,}\.)+[0-9]{1,}' | head -n1)
                [[ -z "${INSTALLER_VER_REMOTE}" ]] && INSTALLER_VER_REMOTE=$(grep -Eo -m1 '([0-9]{1,}\.)+[0-9]{1,}' <<<"${INSTALLER_REMOTE_CONTENT}" | head -n1)
            fi
        fi
    fi

    [[ -z "${INSTALLER_REMOTE_CONTENT}" ]] && colorEcho "${RED}  Can't get latest version from ${FUCHSIA}${remote_url}${RED}!" && return 1

    # use `jq` if start with `jq=`
    # `jq=.tag_name` `jq=.channels.Stable.version`
    if grep -q -E "^jq=" <<<"${version_match_pattern}"; then
        version_match_pattern="${version_match_pattern/jq=/}"
        if grep -q -E "@" <<<"${version_match_pattern}"; then
            # `jq=.tag_name@([0-9]{1,}\.)+[0-9]{1,}`
            jq_match_pattern=$(awk -F@ '{print $1}' <<<"${version_match_pattern}")
            version_match_pattern=$(awk -F@ '{print $2}' <<<"${version_match_pattern}")
        else
            jq_match_pattern="${version_match_pattern}"
            version_match_pattern=""
        fi
    fi

    if [[ -z "${INSTALLER_VER_REMOTE}" && -n "${jq_match_pattern}" ]]; then
        INSTALLER_VER_REMOTE=$(jq -r "${jq_match_pattern}//empty" 2>/dev/null <<<"${INSTALLER_REMOTE_CONTENT}" | cut -d'v' -f2)
        [[ -n "${version_match_pattern}" ]] && INSTALLER_VER_REMOTE=$(grep -Eo "${version_match_pattern}" <<<"${INSTALLER_VER_REMOTE}")
    fi

    [[ -z "${INSTALLER_VER_REMOTE}" && -n "${version_match_pattern}" ]] && \
        INSTALLER_VER_REMOTE=$(grep -Eo "${version_match_pattern}" <<<"${INSTALLER_REMOTE_CONTENT}" | grep -Eo '([0-9]{1,}\.)+[0-9]{1,}' | sort -rV | head -n1)

    [[ -z "${INSTALLER_VER_REMOTE}" ]] && INSTALLER_VER_REMOTE=$(grep -Eo '([0-9]{1,}\.)+[0-9]{1,}' <<<"${INSTALLER_REMOTE_CONTENT}" | sort -rV | head -n1)

    [[ -n "${INSTALLER_VER_REMOTE}" ]] && return 0 || return 1
}

# Get remote file download address from given url that match running platform
function App_Installer_Get_Remote_URL() {
    # INSTALLER_VER_REMOTE: release version
    # INSTALLER_DOWNLOAD_URL: download address that match running platform
    # The download filename should contain at least one of the platform type or architecture, like: `rclone-v1.56.2-linux-amd64.zip`
    # Usage:
    # App_Installer_Get_Remote_URL "https://api.github.com/repos/rclone/rclone/releases/latest"
    # App_Installer_Get_Remote_URL "https://api.github.com/repos/jarun/nnn/releases/latest" "nnn-nerd-.*\.tar\.gz"
    # App_Installer_Get_Remote_URL "https://dev.yorhel.nl/ncdu" 'ncdu-[^<>:;,?"*|/]+\.tar\.gz' "ncdu-.*\.tar\.gz"
    local remote_url=$1
    local file_match_pattern=$2
    local version_match_pattern=$3
    local multi_match_filter=$4
    local match_urls match_result match_cnt jq_match_pattern
    local match_result_release match_result_type match_result_arch match_result_float match_result_cpu_level

    [[ -z "${remote_url}" ]] && colorEcho "${FUCHSIA}REMOTE URL${RED} can't empty!" && return 1

    INSTALLER_DOWNLOAD_URL=""

    [[ -z "${CURL_CHECK_OPTS[*]}" ]] && Get_Installer_CURL_Options
    [[ -z "${AXEL_DOWNLOAD_OPTS[*]}" ]] && Get_Installer_AXEL_Options

    # Get app version
    if [[ -z "${INSTALLER_REMOTE_CONTENT}" ]]; then
        [[ -n "${INSTALLER_APP_NAME}" ]] && colorEcho "${BLUE}Checking ${FUCHSIA}${INSTALLER_APP_NAME}${BLUE}..."
        App_Installer_Get_Remote_Version "${remote_url}" "${version_match_pattern}"
    fi

    [[ -z "${INSTALLER_REMOTE_CONTENT}" ]] && return 1

    if [[ "${remote_url}" == "https://api.github.com/repos/"* ]]; then
        # Extract download urls from github release expanded_assets
        if [[ "${INSTALLER_FROM_GITHUB_RELEASE}" == "yes" ]]; then
            jq_match_pattern=""
            remote_url=$(grep '/expanded_assets/' <<<"${INSTALLER_REMOTE_CONTENT}" \
                | grep -o -P "(((ht|f)tps?):\/\/)+[\w-]+(\.[\w-]+)+([\w.,@?^=%&:/~+#-]*[\w@?^=%&/~+#-])?" \
                | head -n1)
            [[ -n "${remote_url}" ]] && INSTALLER_REMOTE_CONTENT=$(curl "${CURL_CHECK_OPTS[@]}" "${remote_url}" 2>/dev/null)

            if [[ -n "${INSTALLER_REMOTE_CONTENT}" ]]; then
                INSTALLER_REMOTE_CONTENT=$(sed 's|<a href="/|<a href="https://github.com/|g' <<<"${INSTALLER_REMOTE_CONTENT}" | grep '/releases/download/')
            fi
        else
            jq_match_pattern=".assets[].browser_download_url"
        fi

        [[ -z "${INSTALLER_REMOTE_CONTENT}" ]] && return 1
    fi

    # use `jq` if start with `jq=`
    # `jq=.assets[].browser_download_url#\.tar\.gz` `jq=.channels.Stable.downloads.chrome[].url`
    if grep -q -E "^jq=" <<<"${file_match_pattern}"; then
        file_match_pattern="${file_match_pattern/jq=/}"
        if grep -q -E "#" <<<"${file_match_pattern}"; then
            jq_match_pattern=$(awk -F# '{print $1}' <<<"${file_match_pattern}")
            file_match_pattern=$(awk -F# '{print $2}' <<<"${file_match_pattern}")
        else
            jq_match_pattern="${file_match_pattern}"
            file_match_pattern=".*"
        fi
    fi

    # Default match pattern & filter
    if [[ -z "${file_match_pattern}" ]]; then
        if [[ -n "${INSTALLER_ARCHIVE_EXT}" ]]; then
            file_match_pattern="\.${INSTALLER_ARCHIVE_EXT//./\\.}"
        else
            file_match_pattern="\.zip|\.bz|\.gz|\.xz|\.tbz|\.tgz|\.txz|\.7z"
        fi
    fi

    # [[ -z "${multi_match_filter}" ]] && multi_match_filter="musl|static"
    if [[ -z "${multi_match_filter}" ]]; then
        if check_os_musl; then
            multi_match_filter="musl|static"
        else
            multi_match_filter="gnu|glibc"
        fi
    fi

    # Get download urls
    if [[ -n "${jq_match_pattern}" ]]; then
        match_urls=$(jq -r "${jq_match_pattern}//empty" 2>/dev/null <<<"${INSTALLER_REMOTE_CONTENT}")
    fi

    if [[ -n "${file_match_pattern}" ]]; then
        if [[ -z "${match_urls}" ]]; then
            match_urls=$(grep -E "${file_match_pattern}" <<<"${INSTALLER_REMOTE_CONTENT}" \
                | grep -o -P "(((ht|f)tps?):\/\/)+[\w-]+(\.[\w-]+)+([\w.,@?^=%&:/~+#-]*[\w@?^=%&/~+#-])?")
        else
            match_urls=$(grep -E "${file_match_pattern}" <<<"${match_urls}")
        fi
    fi

    [[ -z "${match_urls}" ]] && match_urls=$(grep -Eo "${file_match_pattern}" <<<"${INSTALLER_REMOTE_CONTENT}")

    # All download urls
    INSTALLER_ALL_DOWNLOAD_URLS=$(sort -u <<<"${match_urls}")
    INSTALLER_FILENAME_PATTERN="${file_match_pattern}"
    INSTALLER_VERSION_PATTERN="${version_match_pattern}"
    INSTALLER_MULITPLE_PATTERN="${multi_match_filter}"

    # Get urls which match running platform
    [[ -z "${OS_INFO_MATCH_TYPE}" ]] && App_Installer_Get_OS_Info_Match_Cond

    # Filter download urls by unmatching condition
    if [[ -n "${OS_INFO_UNMATCH_COND}" ]]; then
        match_urls=$(grep -Evi "${OS_INFO_UNMATCH_COND}" <<<"${match_urls}")
    fi

    match_result_release=""
    match_result_type=""
    match_result_arch=""
    match_result_float=""
    match_result_cpu_level=""

    if [[ -n "${OS_INFO_MATCH_RELEASE}" ]]; then
        match_result_release=$(grep -Ei "${OS_INFO_MATCH_RELEASE}" <<<"${match_urls}")
        [[ -n "${match_result_release}" ]] && match_urls="${match_result_release}"
        # openwrt arch
        if [[ -n "${OS_INFO_MATCH_OPENWRT_ARCH}" ]]; then
            match_result_release=$(grep -Ei "${OS_INFO_MATCH_OPENWRT_ARCH}" <<<"${match_urls}")
            [[ -n "${match_result_release}" ]] && match_urls="${match_result_release}"
        fi
    fi

    if [[ -n "${OS_INFO_MATCH_TYPE}" ]]; then
        match_result_type=$(grep -Ei "${OS_INFO_MATCH_TYPE}" <<<"${match_urls}")
        [[ -n "${match_result_type}" ]] && match_urls="${match_result_type}"
    fi

    if [[ -n "${OS_INFO_MATCH_ARM_ARCH}" ]]; then
        match_result_arch=$(grep -Ei "${OS_INFO_MATCH_ARM_ARCH}" <<<"${match_urls}")
        [[ -n "${match_result_arch}" ]] && match_urls="${match_result_arch}"
    fi

    if [[ -n "${OS_INFO_MATCH_ARCH}" ]]; then
        match_result_arch=$(grep -Ei "${OS_INFO_MATCH_ARCH}" <<<"${match_urls}")
        [[ -n "${match_result_arch}" ]] && match_urls="${match_result_arch}"
    fi

    # Not match any of the platform type & architecture
    # [[ -z "${match_result_type}" && -z "${match_result_arch}" ]] && match_urls=""

    if [[ -n "${OS_INFO_MATCH_FLOAT}" ]]; then
        match_result_float=$(grep -Ei "${OS_INFO_MATCH_FLOAT}" <<<"${match_urls}")
        [[ -n "${match_result_float}" ]] && match_urls="${match_result_float}"
    fi

    if [[ -n "${OS_INFO_MATCH_CPU_LEVEL}" ]]; then
        match_result_cpu_level=$(grep -Ei "${OS_INFO_MATCH_CPU_LEVEL}" <<<"${match_urls}")
        [[ -n "${match_result_cpu_level}" ]] && match_urls="${match_result_cpu_level}"
    fi

    # Filter more than one file
    match_cnt=$(wc -l <<<"${match_urls}")
    if [[ ${match_cnt} -gt 1 ]] && [[ -n "${multi_match_filter}" ]]; then
        if grep -Eq '!' <<<"${multi_match_filter}"; then
            match_result=$(grep -Eiv "${multi_match_filter//\!/}" <<<"${match_urls}")
        else
            match_result=$(grep -Ei "${multi_match_filter}" <<<"${match_urls}")
        fi
        [[ -n "${match_result}" ]] && match_urls="${match_result}"
    fi

    [[ -n "${match_urls}" ]] && INSTALLER_DOWNLOAD_URL=$(head -n1 <<<"${match_urls}")

    [[ -n "${INSTALLER_DOWNLOAD_URL}" ]] && return 0 || return 1
}

# Download
function App_Installer_Download() {
    local download_url=$1
    local download_filename=$2
    local workdir
    local aria2_dir aria2_file
    local github_url="https://github.com"

    [[ -z "${download_url}" ]] && colorEcho "${FUCHSIA}Download URL${RED} can't empty!" && return 1

    workdir=$(dirname "${download_filename}")
    [[ -z "${workdir}" ]] && workdir="$(pwd)"

    if [[ -z "${download_filename}" ]]; then
        # extract filename from URL
        # scheme:[//authority][/path][?query][#fragment]
        download_filename=$(awk -F"/" '{print $NF}' <<<"${download_url}")
        download_filename="${workdir}/${download_filename%%[?#]*}"
    fi

    # Load downloaded file from cache
    App_Installer_Load_from_Cache "${INSTALLER_APP_NAME}" "${INSTALLER_VER_REMOTE}" "${download_filename}" && return 0
    [[ -f "${download_filename}" ]] && rm -f "${download_filename}"

    # Download
    [[ -n "${GITHUB_DOWNLOAD_URL}" ]] && download_url="${download_url//${github_url}/${GITHUB_DOWNLOAD_URL}}"
    colorEcho "${BLUE}  From ${ORANGE}${download_url}"
    aria2_dir="$(dirname "${download_filename}")"
    aria2_file="$(basename "${download_filename}")"
    aria2-next -d "${aria2_dir}" -o "${aria2_file}" "${download_url}" || \
        curl "${CURL_DOWNLOAD_OPTS[@]}" -o "${download_filename}" "${download_url}" || \
        axel "${AXEL_DOWNLOAD_OPTS[@]}" -o "${download_filename}" "${download_url}"
    curl_rtn_code=$?

    if [[ ${curl_rtn_code} -gt 0 && -n "${GITHUB_DOWNLOAD_URL}" ]]; then
        download_url="${download_url//${GITHUB_DOWNLOAD_URL}/${github_url}}"
        colorEcho "${BLUE}  From ${ORANGE}${download_url}"
        aria2-next -d "${aria2_dir}" -o "${aria2_file}" "${download_url}" || \
            curl "${CURL_DOWNLOAD_OPTS[@]}" -o "${download_filename}" "${download_url}" || \
            axel "${AXEL_DOWNLOAD_OPTS[@]}" -o "${download_filename}" "${download_url}"
        curl_rtn_code=$?
    fi

    [[ ${curl_rtn_code} -eq 0 ]] && return 0 || return 1
}

# Download & Extract
function App_Installer_Download_Extract() {
    local download_url=$1
    local download_filename=$2
    local workdir=$3
    local aria2_dir aria2_file
    local github_url="https://github.com"
    local curl_rtn_code

    [[ -z "${download_url}" ]] && colorEcho "${FUCHSIA}Download URL${RED} can't empty!" && return 1

    [[ -z "${workdir}" ]] && workdir="$(pwd)"

    if [[ -z "${download_filename}" ]]; then
        # extract filename from URL
        # scheme:[//authority][/path][?query][#fragment]
        download_filename=$(awk -F"/" '{print $NF}' <<<"${download_url}")
        download_filename="${workdir}/${download_filename%%[?#]*}"
    fi

    # Load downloaded file from cache
    if App_Installer_Load_from_Cache "${INSTALLER_APP_NAME}" "${INSTALLER_VER_REMOTE}" "${download_filename}"; then
        Archive_File_Extract "${download_filename}" "${workdir}" && return 0
    fi
    [[ -f "${download_filename}" ]] && rm -f "${download_filename}"

    # Download
    [[ -n "${GITHUB_DOWNLOAD_URL}" ]] && download_url="${download_url//${github_url}/${GITHUB_DOWNLOAD_URL}}"
    colorEcho "${BLUE}  From ${ORANGE}${download_url}"
    aria2_dir="$(dirname "${download_filename}")"
    aria2_file="$(basename "${download_filename}")"
    aria2-next -d "${aria2_dir}" -o "${aria2_file}" "${download_url}" || \
        curl "${CURL_DOWNLOAD_OPTS[@]}" -o "${download_filename}" "${download_url}" || \
        axel "${AXEL_DOWNLOAD_OPTS[@]}" -o "${download_filename}" "${download_url}"
    curl_rtn_code=$?

    if [[ ${curl_rtn_code} -gt 0 && -n "${GITHUB_DOWNLOAD_URL}" ]]; then
        download_url="${download_url//${GITHUB_DOWNLOAD_URL}/${github_url}}"
        colorEcho "${BLUE}  From ${ORANGE}${download_url}"
        aria2-next -d "${aria2_dir}" -o "${aria2_file}" "${download_url}" || \
            curl "${CURL_DOWNLOAD_OPTS[@]}" -o "${download_filename}" "${download_url}" || \
            axel "${AXEL_DOWNLOAD_OPTS[@]}" -o "${download_filename}" "${download_url}"
        curl_rtn_code=$?
    fi

    # Extract
    if [[ ${curl_rtn_code} -eq 0 ]]; then
        Archive_File_Extract "${download_filename}" "${workdir}" && return 0 || return 1
    else
        return 1
    fi
}

# Get archive file extension
function App_Installer_Get_Archive_File_Extension() {
    local filename=$1
    local archive_ext_list archive_ext TargetExt

    [[ -z "${filename}" ]] && colorEcho "${FUCHSIA}Filename${RED} can't empty!" && return 1

    archive_ext=""
    archive_ext_list=(
        ".tar.bz2"
        ".tar.bz"
        ".tar.gz"
        ".tar.xz"
        ".tar.zst"
        ".tbz2"
        ".tbz"
        ".tgz"
        ".txz"
        ".tar"
        ".bz2"
        ".bz"
        ".gz"
        ".xz"
        ".zip"
        ".zst"
        ".7z"
    )
    for TargetExt in "${archive_ext_list[@]}"; do
        if grep -q "${TargetExt}$" <<<"${filename}"; then
            archive_ext="${TargetExt}"
            break
        fi
    done

    INSTALLER_ARCHIVE_EXT="${archive_ext}"

    [[ -n "${INSTALLER_ARCHIVE_EXT}" ]] && return 0 || return 1
}

# Extract archive file
function Archive_File_Extract() {
    local filename=$1
    local workdir=$2
    local archive_ext_list archive_ext TargetExt
    local extract_rtn_code

    [[ -z "${filename}" ]] && colorEcho "${FUCHSIA}Filename${RED} can't empty!" && return 1

    [[ -z "${workdir}" ]] && workdir="$(pwd)"

    extract_rtn_code=0
    archive_ext=""
    archive_ext_list=(
        ".tar.bz2"
        ".tar.bz"
        ".tar.gz"
        ".tar.xz"
        ".tar.zst"
        ".tbz2"
        ".tbz"
        ".tgz"
        ".txz"
        ".tar"
        ".bz2"
        ".bz"
        ".gz"
        ".xz"
        ".zip"
        ".zst"
        ".7z"
    )
    for TargetExt in "${archive_ext_list[@]}"; do
        if grep -q "${TargetExt}$" <<<"${filename}"; then
            archive_ext="${TargetExt}"
            break
        fi
    done

    case "${archive_ext}" in
        ".zip")
            unzip -qo "${filename}" -d "${workdir}" || extract_rtn_code=$?
            ;;
        ".tar.bz2" | ".tar.bz" | ".tbz2" | ".tbz")
            tar -xjf "${filename}" -C "${workdir}" || extract_rtn_code=$?
            ;;
        ".tar.gz" | ".tgz")
            tar -xzf "${filename}" -C "${workdir}" || extract_rtn_code=$?
            ;;
        ".tar.xz" | ".txz")
            tar -xJf "${filename}" -C "${workdir}" || extract_rtn_code=$?
            ;;
        ".tar.zst")
            tar -I zstd -xf "${filename}" -C "${workdir}" || extract_rtn_code=$?
            ;;
        ".tar")
            tar -xf "${filename}" -C "${workdir}" || extract_rtn_code=$?
            ;;
        ".bz2" | ".bz")
            cd "${workdir}" || return 1
            bzip2 -dkf "${filename}" || extract_rtn_code=$?
            ;;
        ".gz")
            cd "${workdir}" || return 1
            gzip -dkf "${filename}" || extract_rtn_code=$?
            ;;
        ".xz")
            cd "${workdir}" || return 1
            xz -dkf "${filename}" || extract_rtn_code=$?
            ;;
        ".zst")
            zstd -dq "${filename}" --output-dir-flat "${workdir}" || extract_rtn_code=$?
            ;;
        ".7z")
            if [[ -x "$(command -v 7zz)" ]]; then
                7zz e "${filename}" -o"${workdir}" || extract_rtn_code=$?
            else
                7z e "${filename}" -o"${workdir}" || extract_rtn_code=$?
            fi
            ;;
    esac

    if [[ ${extract_rtn_code} -eq 0 ]]; then
        return 0
    else
        return 1
    fi
}

# Reset app installer variables
function App_Installer_Reset() {
    INSTALLER_APP_NAME=""
    INSTALLER_GITHUB_REPO=""

    INSTALLER_IS_INSTALL="yes"
    INSTALLER_IS_UPDATE="no"

    if [[ -n "$PREFIX" ]]; then
        # Termux for Android
        INSTALLER_INSTALL_PATH="$PREFIX/bin"
        INSTALLER_MANPAGE_PATH="$PREFIX/share/man"
        INSTALLER_ZSH_FUNCTION_PATH="$PREFIX/share/zsh/site-functions"
    else
        INSTALLER_INSTALL_PATH="/usr/local/bin"
        INSTALLER_MANPAGE_PATH="/usr/share/man"
        INSTALLER_ZSH_FUNCTION_PATH="/usr/local/share/zsh/site-functions"
    fi

    INSTALLER_INSTALL_METHOD=""
    INSTALLER_INSTALL_NAME=""
    INSTALLER_INSTALL_PACKAGE=""
    INSTALLER_EXEC_FULLNAME=""

    INSTALLER_CHECK_URL=""
    INSTALLER_REMOTE_CONTENT=""
    INSTALLER_DOWNLOAD_URL=""
    INSTALLER_DOWNLOAD_FILE=""

    INSTALLER_VER_CURRENT="0.0.0"
    INSTALLER_VER_REMOTE=""
    INSTALLER_VER_FILE=""

    INSTALLER_ARCHIVE_EXT=""
    INSTALLER_ARCHIVE_ROOT=""
    INSTALLER_ARCHIVE_EXEC_DIR=""
    INSTALLER_ARCHIVE_EXEC_NAME=""

    INSTALLER_FILE_PATH=""
    INSTALLER_FILE_NAME=""
    INSTALLER_FILE_SUFFIX=""

    INSTALLER_ZSH_COMP_FILE=""
    INSTALLER_ZSH_COMP_INSTALL=""

    INSTALLER_MATCH_PATTERN=""
    INSTALLER_FILENAME_PATTERN=""
    INSTALLER_VERSION_PATTERN=""
    INSTALLER_MULITPLE_PATTERN=""

    INSTALLER_CHOICE="N"
    INSTALLER_FROM_GITHUB_RELEASE="no"

    # additional downloads: Filename#URL#Install_File_Full_Path
    # e.g.: `cross/mihomo_installer.sh`
    INSTALLER_ADDON_FILES=()

    INSTALLER_INSTALL_LOGFILE="$HOME/.dotfiles.installer.log"

    INSTALLER_VERSION_TO_FILE="no"
    INSTALLER_INSTALL_VERSIONFILE="$HOME/.dotfiles.installer.version"

    INSTALLER_ALL_DOWNLOAD_URLS=""

    [[ -z "${CURL_CHECK_OPTS[*]}" ]] && Get_Installer_CURL_Options
    [[ -z "${AXEL_DOWNLOAD_OPTS[*]}" ]] && Get_Installer_AXEL_Options
}

# find executable file in archive
function App_Installer_find_executable() {
    local find_dir=$1
    local file_pattern=$2

    if [[ -n "${INSTALLER_ARCHIVE_EXT}" ]]; then
        if [[ -n "${INSTALLER_ZSH_COMP_FILE}" ]]; then
            INSTALLER_ARCHIVE_EXEC_NAME=$(find "${find_dir}" -type f -name "${file_pattern}" \
                -not \( -name "*.${INSTALLER_ARCHIVE_EXT}" -or -name "${INSTALLER_ZSH_COMP_FILE}" \
                        -or -name "*completion*" -or -path "*completion*" \) )
        else
            INSTALLER_ARCHIVE_EXEC_NAME=$(find "${find_dir}" -type f -name "${file_pattern}" \
                -not \( -name "*.${INSTALLER_ARCHIVE_EXT}" -or -name "*completion*" -or -path "*completion*" \) )
        fi
    else
        if [[ -n "${INSTALLER_ZSH_COMP_FILE}" ]]; then
            INSTALLER_ARCHIVE_EXEC_NAME=$(find "${find_dir}" -type f -name "${file_pattern}" \
                -not \( -name "${INSTALLER_ZSH_COMP_FILE}" -or -name "*completion*" -or -path "*completion*" \) )
        else
            INSTALLER_ARCHIVE_EXEC_NAME=$(find "${find_dir}" -type f -name "${file_pattern}" \
                -not \( -name "*completion*" -or -path "*completion*" \) )
        fi
    fi

    # Maybe regex expression, use `fd` to find executable file
    if [[ -z "${INSTALLER_ARCHIVE_EXEC_NAME}" && -x "$(command -v fd)" ]]; then
        if [[ -n "${INSTALLER_ARCHIVE_EXT}" ]]; then
            if [[ -n "${INSTALLER_ZSH_COMP_FILE}" ]]; then
                INSTALLER_ARCHIVE_EXEC_NAME=$(fd --type f "${file_pattern}" "${find_dir}" \
                    --exclude='*completion*' --exclude="*\.${INSTALLER_ARCHIVE_EXT//./\\.}" --exclude="${INSTALLER_ZSH_COMP_FILE}")
            else
                INSTALLER_ARCHIVE_EXEC_NAME=$(fd --type f "${file_pattern}" "${find_dir}" \
                    --exclude='*completion*' --exclude="*\.${INSTALLER_ARCHIVE_EXT//./\\.}")
            fi
        else
            if [[ -n "${INSTALLER_ZSH_COMP_FILE}" ]]; then
                INSTALLER_ARCHIVE_EXEC_NAME=$(fd --type f "${file_pattern}" "${find_dir}" \
                    --exclude='*completion*' --exclude="${INSTALLER_ZSH_COMP_FILE}")
            else
                INSTALLER_ARCHIVE_EXEC_NAME=$(fd --type f "${file_pattern}" "${find_dir}" \
                    --exclude='*completion*')
            fi
        fi
    fi

    return 0
}

# Install app from github releases or given url
function App_Installer_Install() {
    # Usage:
    # App_Installer "https://api.github.com/repos/rclone/rclone/releases/latest"
    #
    # The following variables need to be set before executing the function:
    # WORKDIR INSTALLER_APP_NAME INSTALLER_GITHUB_REPO INSTALLER_INSTALL_NAME
    # INSTALLER_ARCHIVE_EXT INSTALLER_ARCHIVE_EXEC_DIR INSTALLER_ARCHIVE_EXEC_NAME
    #
    # Check `installer/zoxide_installer.sh` or `installer/ncdu_installer.sh` or `installer/earthly_installer.sh` or `installer/lazygit_installer.sh` as example
    local remote_url=$1
    local exec_list exec_name app_installed finded_file finded_cnt install_files install_filename
    local addon_download addon_name addon_url addon_file addon_dir addon_installed

    [[ "${INSTALLER_IS_INSTALL}" != "yes" ]] && return 0

    [[ -z "${remote_url}" ]] && remote_url="https://api.github.com/repos/${INSTALLER_GITHUB_REPO}/releases/latest"

    # get app remote version & download link that match running platform
    if [[ -z "${INSTALLER_DOWNLOAD_URL}" ]]; then
        if [[ -z "${INSTALLER_ARCHIVE_EXT}" && -n "${INSTALLER_ARCHIVE_EXEC_NAME}" ]]; then
            App_Installer_Get_Remote_URL "${remote_url}" "${INSTALLER_ARCHIVE_EXEC_NAME}"
        else
            App_Installer_Get_Remote_URL "${remote_url}"
        fi
    fi

    if [[ -z "${INSTALLER_VER_REMOTE}" || -z "${INSTALLER_DOWNLOAD_URL}" ]]; then
        INSTALLER_IS_INSTALL="nomatch"
    else
        version_le "${INSTALLER_VER_REMOTE}" "${INSTALLER_VER_CURRENT}" && INSTALLER_IS_INSTALL="no"
    fi

    [[ "${INSTALLER_IS_INSTALL}" != "yes" ]] && return 0

    colorEcho "${BLUE}  Installing ${FUCHSIA}${INSTALLER_APP_NAME} ${YELLOW}${INSTALLER_VER_REMOTE}${BLUE}..."
    [[ -z "${WORKDIR}" ]] && WORKDIR="$(pwd)"

    # extract filename from URL
    # scheme:[//authority][/path][?query][#fragment]
    if [[ -z "${INSTALLER_DOWNLOAD_FILE}" ]]; then
        INSTALLER_DOWNLOAD_FILE=$(awk -F"/" '{print $NF}' <<<"${INSTALLER_DOWNLOAD_URL}")
        INSTALLER_DOWNLOAD_FILE="${INSTALLER_DOWNLOAD_FILE%%[?#]*}"
        if [[ -z "${INSTALLER_DOWNLOAD_FILE}" ]]; then
            [[ -n "${INSTALLER_INSTALL_NAME}" ]] && INSTALLER_DOWNLOAD_FILE="${INSTALLER_INSTALL_NAME}" || INSTALLER_DOWNLOAD_FILE="${INSTALLER_APP_NAME}"

            [[ -n "${INSTALLER_ARCHIVE_EXT}" ]] && INSTALLER_DOWNLOAD_FILE="${INSTALLER_DOWNLOAD_FILE}.${INSTALLER_ARCHIVE_EXT}"
        fi

        # full download filename
        INSTALLER_DOWNLOAD_FILE="${WORKDIR}/${INSTALLER_DOWNLOAD_FILE}"
    fi

    # archive file extension
    [[ -z "${INSTALLER_ARCHIVE_EXT}" ]] && App_Installer_Get_Archive_File_Extension "${INSTALLER_DOWNLOAD_FILE}"

    # execute filename in archive file
    if [[ -n "${INSTALLER_INSTALL_NAME}" ]]; then
        [[ -z "${INSTALLER_ARCHIVE_EXEC_NAME}" ]] && INSTALLER_ARCHIVE_EXEC_NAME="${INSTALLER_INSTALL_NAME}"
    else
        [[ -z "${INSTALLER_ARCHIVE_EXEC_NAME}" ]] && INSTALLER_ARCHIVE_EXEC_NAME="${INSTALLER_APP_NAME}"
    fi

    # download & extract file
    if App_Installer_Download_Extract "${INSTALLER_DOWNLOAD_URL}" "${INSTALLER_DOWNLOAD_FILE}" "${WORKDIR}"; then
        [[ -n "${INSTALLER_ARCHIVE_EXEC_DIR}" ]] && INSTALLER_ARCHIVE_EXEC_DIR=$(find "${WORKDIR}" -type d -name "${INSTALLER_ARCHIVE_EXEC_DIR}")
        [[ -z "${INSTALLER_ARCHIVE_EXEC_DIR}" || ! -d "${INSTALLER_ARCHIVE_EXEC_DIR}" ]] && INSTALLER_ARCHIVE_EXEC_DIR="${WORKDIR}"

        [[ -z "${INSTALLER_ARCHIVE_ROOT}" || ! -d "${INSTALLER_ARCHIVE_ROOT}" ]] && INSTALLER_ARCHIVE_ROOT="${INSTALLER_ARCHIVE_EXEC_DIR}"

        # wildchar match
        if grep -q '\*' <<<"${INSTALLER_ARCHIVE_EXEC_NAME}"; then
            App_Installer_find_executable "${INSTALLER_ARCHIVE_EXEC_DIR}" "${INSTALLER_ARCHIVE_EXEC_NAME}"
            # Maybe more than one files
            finded_cnt=$(wc -l <<<"${INSTALLER_ARCHIVE_EXEC_NAME}")
            if [[ ${finded_cnt} -gt 1 ]]; then
                [[ -n "${INSTALLER_INSTALL_NAME}" ]] && install_filename="${INSTALLER_INSTALL_NAME}" || install_filename="${INSTALLER_APP_NAME}"
                App_Installer_find_executable "${INSTALLER_ARCHIVE_EXEC_DIR}" "${install_filename}"
                finded_cnt=$(wc -l <<<"${INSTALLER_ARCHIVE_EXEC_NAME}")
                if [[ ${finded_cnt} -gt 1 ]]; then
                    INSTALLER_ARCHIVE_EXEC_NAME=$(grep -Ev '\.[[:digit:]]+$|\.*sh|\.d' <<<"${INSTALLER_ARCHIVE_EXEC_NAME}" | head -n1)
                fi
            fi

            if [[ -f "${INSTALLER_ARCHIVE_EXEC_NAME}" ]]; then
                INSTALLER_ARCHIVE_EXEC_DIR=$(dirname "${INSTALLER_ARCHIVE_EXEC_NAME}")
                INSTALLER_ARCHIVE_EXEC_NAME=$(basename "${INSTALLER_ARCHIVE_EXEC_NAME}")
            else
                INSTALLER_ARCHIVE_EXEC_DIR="${WORKDIR}"
                if [[ -n "${INSTALLER_INSTALL_NAME}" ]]; then
                    INSTALLER_ARCHIVE_EXEC_NAME="${INSTALLER_INSTALL_NAME}"
                else
                    INSTALLER_ARCHIVE_EXEC_NAME="${INSTALLER_APP_NAME}"
                fi
            fi
        fi

        # maybe more than one execute file
        # INSTALLER_ARCHIVE_EXEC_NAME="trzsz trz tsz"
        exec_list=()
        if grep -q ' ' <<<"${INSTALLER_ARCHIVE_EXEC_NAME}"; then
            [[ -z "${READ_ARRAY_OPTS[*]}" ]] && Get_Read_Array_Options

            if ! IFS=" " read -r "${READ_ARRAY_OPTS[@]}" exec_list <<<"${INSTALLER_ARCHIVE_EXEC_NAME}" 2>/dev/null; then
                while read -r exec_name; do
                    exec_list+=("${exec_name}")
                done < <(tr ' ' '\n' <<<"${INSTALLER_ARCHIVE_EXEC_NAME}")
            fi
        else
            if [[ ! -f "${INSTALLER_ARCHIVE_EXEC_DIR}/${INSTALLER_ARCHIVE_EXEC_NAME}" ]]; then
                if [[ -n "${INSTALLER_INSTALL_NAME}" ]]; then
                    INSTALLER_ARCHIVE_EXEC_NAME="${INSTALLER_INSTALL_NAME}"
                else
                    INSTALLER_ARCHIVE_EXEC_NAME="${INSTALLER_APP_NAME}"
                fi
            fi

            if [[ ! -f "${INSTALLER_ARCHIVE_EXEC_DIR}/${INSTALLER_ARCHIVE_EXEC_NAME}" ]]; then
                App_Installer_find_executable "${INSTALLER_ARCHIVE_EXEC_DIR}" "${INSTALLER_ARCHIVE_EXEC_NAME}"

                [[ -z "${INSTALLER_ARCHIVE_EXEC_NAME}" && -n "${INSTALLER_MATCH_PATTERN}" ]] && \
                    App_Installer_find_executable "${INSTALLER_ARCHIVE_EXEC_DIR}" "${INSTALLER_MATCH_PATTERN}"

                [[ -z "${INSTALLER_ARCHIVE_EXEC_NAME}" && -n "${INSTALLER_FILENAME_PATTERN}" ]] && \
                    App_Installer_find_executable "${INSTALLER_ARCHIVE_EXEC_DIR}" "${INSTALLER_FILENAME_PATTERN}"

                [[ -z "${INSTALLER_ARCHIVE_EXEC_NAME}" && -n "${INSTALLER_INSTALL_NAME}" ]] && \
                    App_Installer_find_executable "${INSTALLER_ARCHIVE_EXEC_DIR}" "${INSTALLER_INSTALL_NAME}.*"

                [[ -z "${INSTALLER_ARCHIVE_EXEC_NAME}" && -n "${INSTALLER_APP_NAME}" ]] && \
                    App_Installer_find_executable "${INSTALLER_ARCHIVE_EXEC_DIR}" "${INSTALLER_APP_NAME}.*"

                # Maybe more than one files
                finded_cnt=$(wc -l <<<"${INSTALLER_ARCHIVE_EXEC_NAME}")
                if [[ ${finded_cnt} -gt 1 ]]; then
                    INSTALLER_ARCHIVE_EXEC_NAME=$(grep -Ev '\.[[:digit:]]+$|\.*sh|\.d' <<<"${INSTALLER_ARCHIVE_EXEC_NAME}" | head -n1)
                fi

                INSTALLER_ARCHIVE_EXEC_DIR=$(dirname "${INSTALLER_ARCHIVE_EXEC_NAME}")
                INSTALLER_ARCHIVE_EXEC_NAME=$(basename "${INSTALLER_ARCHIVE_EXEC_NAME}")
            fi
        fi
        [[ -z "${exec_list[*]}" ]] && exec_list=("${INSTALLER_ARCHIVE_EXEC_NAME}")

        # install app
        app_installed="no"
        echo "[$(date +%FT%T%:z)] ${INSTALLER_APP_NAME} ${INSTALLER_VER_REMOTE} ${INSTALLER_DOWNLOAD_URL}" >> "${INSTALLER_INSTALL_LOGFILE}"
        for exec_name in "${exec_list[@]}"; do
            [[ -z "${exec_name}" ]] && continue

            if [[ ! -f "${INSTALLER_ARCHIVE_EXEC_DIR}/${exec_name}" ]]; then
                exec_name=$(find "${INSTALLER_ARCHIVE_EXEC_DIR}" -type f -name "${exec_name}")
                INSTALLER_ARCHIVE_EXEC_DIR=$(dirname "${exec_name}") && exec_name=$(basename "${exec_name}")
            fi
            [[ -z "${exec_name}" ]] && continue

            finded_file="${INSTALLER_ARCHIVE_EXEC_DIR}/${exec_name}"
            [[ ! -f "${finded_file}" ]] && continue

            # check if file is executable or shell script or starts with a shebang
            # if ! file -Lb "${finded_file}" 2>/dev/null | grep -Eiq "application|executable|binary|sharedlib|shellscript"; then
            # [Comparison of executable file formats](https://en.wikipedia.org/wiki/Comparison_of_executable_file_formats)
            if ! file -Lb "${finded_file}" 2>/dev/null | grep -Eiq 'ELF|Mach-O'; then
                if file -Lbi "${finded_file}" 2>/dev/null | grep -Eiq "text"; then
                    ! head -n1 "${finded_file}" 2>/dev/null | grep -q '^#!' && continue
                fi
            fi

            install_filename="${exec_name}"
            if [[ -n "${INSTALLER_INSTALL_NAME}" ]]; then
                [[ ${#exec_list[@]} -eq 1 ]] && install_filename="${INSTALLER_INSTALL_NAME}"
            fi

            sudo cp -f "${finded_file}" "${INSTALLER_INSTALL_PATH}/${install_filename}" && \
                sudo chmod +x "${INSTALLER_INSTALL_PATH}/${install_filename}" && \
                app_installed="yes" && \
                colorEcho "${GREEN}  Installed: ${YELLOW}${INSTALLER_INSTALL_PATH}/${install_filename}" && \
                echo "[$(date +%FT%T%:z)] ${INSTALLER_APP_NAME} ${INSTALLER_INSTALL_PATH}/${install_filename}" >> "${INSTALLER_INSTALL_LOGFILE}"
        done

        # man pages, zsh completions
        if [[ "${app_installed}" == "yes" ]]; then
            # write version to file
            if [[ "${INSTALLER_VERSION_TO_FILE}" == "yes" ]]; then
                if [[ -n "${INSTALLER_INSTALL_NAME}" ]]; then
                    App_Installer_Update_Installed_Version "${INSTALLER_INSTALL_NAME}" "${INSTALLER_VER_REMOTE}"
                else
                    App_Installer_Update_Installed_Version "${INSTALLER_APP_NAME}" "${INSTALLER_VER_REMOTE}"
                fi
            fi

            # man pages (man1..man8)
            for ((i=1; i <= 8; ++i)); do
                [[ ! -d "${INSTALLER_MANPAGE_PATH}/man${i}" ]] && sudo mkdir -p "${INSTALLER_MANPAGE_PATH}/man${i}"
                [[ ! -d "${INSTALLER_MANPAGE_PATH}/man${i}" ]] && continue
                install_files=$(find "${INSTALLER_ARCHIVE_ROOT}" -type f -name "*.${i}" -or -name "*.${i}.gz")
                while read -r finded_file; do
                    [[ ! -f "${finded_file}" ]] && continue
                    ! file -Lbi "${finded_file}" | grep -q "text" && continue
                    install_filename=$(basename "${finded_file}")
                    sudo cp -f "${finded_file}" "${INSTALLER_MANPAGE_PATH}/man${i}/${install_filename}" && \
                        colorEcho "${GREEN}  Installed: ${YELLOW}${INSTALLER_MANPAGE_PATH}/man${i}/${install_filename}" && \
                        echo "[$(date +%FT%T%:z)] ${INSTALLER_APP_NAME} ${INSTALLER_MANPAGE_PATH}/man${i}/${install_filename}" >> "${INSTALLER_INSTALL_LOGFILE}"

                    rm -f "${finded_file}"
                done <<<"${install_files}"
            done

            # zsh completions
            if [[ -n "${INSTALLER_ZSH_COMP_FILE}" ]]; then
                [[ ! -d "${INSTALLER_ZSH_FUNCTION_PATH}" ]] && sudo mkdir -p "${INSTALLER_ZSH_FUNCTION_PATH}"
                install_files=$(find "${INSTALLER_ARCHIVE_ROOT}" -type f -name "${INSTALLER_ZSH_COMP_FILE}")
                while read -r finded_file; do
                    [[ ! -f "${finded_file}" ]] && continue
                    [[ ! -d "${INSTALLER_ZSH_FUNCTION_PATH}" ]] && continue
                    [[ -n "${INSTALLER_ZSH_COMP_INSTALL}" ]] && install_filename="${INSTALLER_ZSH_COMP_INSTALL}" || install_filename=$(basename "${finded_file}")
                    sudo cp -f "${finded_file}" "${INSTALLER_ZSH_FUNCTION_PATH}/${install_filename}" && \
                        sudo chmod 644 "${INSTALLER_ZSH_FUNCTION_PATH}/${install_filename}" && \
                        sudo chown "$(id -u)":"$(id -g)" "${INSTALLER_ZSH_FUNCTION_PATH}/${install_filename}" && \
                        colorEcho "${GREEN}  Installed: ${YELLOW}${INSTALLER_ZSH_FUNCTION_PATH}/${install_filename}" && \
                        echo "[$(date +%FT%T%:z)] ${INSTALLER_APP_NAME} ${INSTALLER_ZSH_FUNCTION_PATH}/${install_filename}" >> "${INSTALLER_INSTALL_LOGFILE}"

                    rm -f "${finded_file}"
                done <<<"${install_files}"
            fi

            # additional downloads
            for addon_download in "${INSTALLER_ADDON_FILES[@]}"; do
                [[ -z "${addon_download}" ]] && continue

                addon_name=$(awk -F# '{print $1}' <<<"${addon_download}")
                addon_url=$(awk -F# '{print $2}' <<<"${addon_download}")
                addon_file=$(awk -F# '{print $3}' <<<"${addon_download}")

                if [[ -z "${addon_file}" ]]; then
                    colorEcho "${BLUE}  Downloading ${FUCHSIA}${addon_name}${BLUE}..."
                    if App_Installer_Download "${addon_url}" "${WORKDIR}/${addon_name}"; then
                        colorEcho "${GREEN}  Downloaded: ${YELLOW}${addon_name}" && \
                        echo "[$(date +%FT%T%:z)] ${INSTALLER_APP_NAME} ${addon_name}" >> "${INSTALLER_INSTALL_LOGFILE}"
                    fi
                else
                    addon_dir=$(dirname "${addon_file}")
                    if [[ ! -d "${addon_dir}" ]]; then
                        if ! mkdir -p "${addon_dir}" 2>/dev/null; then
                            if ! sudo mkdir -p "${addon_dir}" 2>/dev/null; then
                                colorEcho "${RED}  Failed to create directory ${YELLOW}${addon_dir}${RED} for ${FUCHSIA}${addon_name}${RED}!"
                                echo "[$(date +%FT%T%:z)] Failed to create directory ${addon_dir} for ${addon_name}" >> "${INSTALLER_INSTALL_LOGFILE}"
                                continue
                            fi
                        fi
                    fi

                    colorEcho "${BLUE}  Installing ${FUCHSIA}${addon_name}${BLUE}..."
                    if App_Installer_Download "${addon_url}" "${WORKDIR}/${addon_name}"; then
                        addon_installed="no"
                        if cp -f "${WORKDIR}/${addon_name}" "${addon_file}" 2>/dev/null; then
                            addon_installed="yes"
                        else
                            if sudo cp -f "${WORKDIR}/${addon_name}" "${addon_file}" 2>/dev/null; then
                                addon_installed="yes"
                            fi
                        fi

                        if [[ "${addon_installed}" == "yes" ]]; then
                            colorEcho "${GREEN}  Installed: ${YELLOW}${addon_file}" && \
                            echo "[$(date +%FT%T%:z)] ${INSTALLER_APP_NAME} ${addon_file}" >> "${INSTALLER_INSTALL_LOGFILE}"
                        else
                            colorEcho "${RED}  Failed to copy ${YELLOW}${addon_name}${RED} to ${FUCHSIA}${addon_file}${RED}!"
                            echo "[$(date +%FT%T%:z)] Failed to copy ${addon_name} to ${addon_file}" >> "${INSTALLER_INSTALL_LOGFILE}"
                        fi
                    fi
                fi
            done

            # Save downloaded file to cache
            if [[ -n "${INSTALLER_DOWNLOAD_CACHE_DIR}" ]]; then
                App_Installer_Save_to_Cache "${INSTALLER_APP_NAME}" "${INSTALLER_VER_REMOTE}" "${INSTALLER_DOWNLOAD_FILE}"
            fi
        else
            colorEcho "${RED}  Can't find ${FUCHSIA}${INSTALLER_ARCHIVE_EXEC_NAME}${RED} in ${YELLOW}${INSTALLER_DOWNLOAD_FILE}${RED}!"
            echo "[$(date +%FT%T%:z)] ${INSTALLER_APP_NAME} Can't find ${INSTALLER_ARCHIVE_EXEC_NAME} in ${INSTALLER_DOWNLOAD_FILE}" >> "${INSTALLER_INSTALL_LOGFILE}"
            echo "" >> "${INSTALLER_INSTALL_LOGFILE}"
            return 1
        fi
        echo "" >> "${INSTALLER_INSTALL_LOGFILE}"
    else
        colorEcho "${RED}  Download failed from ${ORANGE}${INSTALLER_DOWNLOAD_URL}${RED}!"
        return 1
    fi

    return 0
}

# Save downloaded file to cache
function App_Installer_Save_to_Cache() {
    local app_name=$1
    local app_version=$2
    local app_file=$3
    local app_info_file app_filename app_json app_options json_app_name json_app_version json_app_options current_dir
    local filename_pattern version_pattern multiple_pattern
    local url_protocol url_domain url_download addon_url addon_name

    [[ -z "${app_name}" ]] && return 0
    [[ -z "${app_version}" ]] && return 0
    [[ -z "${app_file}" || ! -f "${app_file}" ]] && return 0

    [[ -z "${INSTALLER_DOWNLOAD_CACHE_DIR}" || ! -d "${INSTALLER_DOWNLOAD_CACHE_DIR}" ]] && return 0

    [[ -z "${INSTALLER_ALL_DOWNLOAD_URLS}" && -n "${INSTALLER_DOWNLOAD_URL}" ]] && INSTALLER_ALL_DOWNLOAD_URLS="${INSTALLER_DOWNLOAD_URL}"
    [[ -z "${INSTALLER_ALL_DOWNLOAD_URLS}" ]] && return 0

    app_filename=$(basename "${app_file}")

    current_dir=$(pwd)
    app_info_file="${INSTALLER_DOWNLOAD_CACHE_DIR}/apps.json"

    [[ ! -f "${app_info_file}" ]] && echo -e '[]' | tee "${app_info_file}" >/dev/null

    # Cached app version
    json_app_version=$(jq -r ".[] | select(.name == \"${app_name}\").version//empty" "${app_info_file}")
    [[ -z "${json_app_version}" ]] && json_app_version="0.0.0"

    # Check if app is already cached
    if version_le "${app_version}" "${json_app_version}"; then
        [[ -f "${INSTALLER_DOWNLOAD_CACHE_DIR}/${app_filename}" ]] && return 0
    fi

    app_json="$(cat "${app_info_file}")"
    [[ -z "${app_json}" ]] && app_json="[]"

    # App info
    json_app_name=$(jq -r ".[] | select(.name == \"${app_name}\").name//empty" <<< "${app_json}")
    [[ -z "${json_app_name}" ]] && app_json=$(jq -r ". += [{\"name\": \"${app_name}\"}]" <<< "${app_json}")

    [[ -n "${INSTALLER_CHECK_URL}" ]] && \
        app_json=$(jq -r "(.[] | select(.name == \"${app_name}\")).source |= \"${INSTALLER_CHECK_URL}\"" <<< "${app_json}")

    if [[ -n "${INSTALLER_GITHUB_REPO}" ]]; then
        app_json=$(jq -r "(.[] | select(.name == \"${app_name}\")).repository |= \"${INSTALLER_GITHUB_REPO}\"" <<< "${app_json}")
        app_options="${INSTALLER_GITHUB_REPO}"
        filename_pattern="jq=.assets[].browser_download_url"
        version_pattern="jq=.tag_name"
    else
        app_options="${app_name}"
        filename_pattern="${INSTALLER_FILENAME_PATTERN}"
        version_pattern="${INSTALLER_VERSION_PATTERN}"
    fi
    multiple_pattern="${INSTALLER_MULITPLE_PATTERN}"

    app_options="${app_options}#${INSTALLER_CHECK_URL}#${INSTALLER_ARCHIVE_EXT}#${filename_pattern}#${version_pattern}#${multiple_pattern}"
    json_app_options=$(sed 's/[\\\"]/\\&/g' <<<"${app_options}")
    app_json=$(jq -r "(.[] | select(.name == \"${app_name}\")).options |= \"${json_app_options}\"" <<< "${app_json}")

    # App version
    app_json=$(jq -r "(.[] | select(.name == \"${app_name}\")).version |= \"${app_version}\"" <<< "${app_json}")

    # App download URLs
    INSTALLER_ALL_DOWNLOAD_URLS=$(sort -u <<<"${INSTALLER_ALL_DOWNLOAD_URLS}")
    if grep -q "^/" <<<"${INSTALLER_ALL_DOWNLOAD_URLS}"; then
        url_protocol=$(awk -F/ '{print $1}' <<<"${INSTALLER_CHECK_URL}")
        url_domain=$(awk -F/ '{print $3}' <<<"${INSTALLER_CHECK_URL}")
        INSTALLER_ALL_DOWNLOAD_URLS=$(sed "s|^|${url_protocol}//${url_domain}|" <<<"${INSTALLER_ALL_DOWNLOAD_URLS}")
    fi

    app_json=$(jq -r "(.[] | select(.name == \"${app_name}\")).urls |= []" <<< "${app_json}")
    while read -r url_download; do
        [[ -z "${url_download}" ]] && continue
        app_json=$(jq -r "(.[] | select(.name == \"${app_name}\")).urls += [\"${url_download}\"]" <<< "${app_json}")
    done <<<"${INSTALLER_ALL_DOWNLOAD_URLS}"

    # App additional downloads
    app_json=$(jq -r "(.[] | select(.name == \"${app_name}\")).addons |= []" <<< "${app_json}")
    for addon_url in "${INSTALLER_ADDON_FILES[@]}"; do
        [[ -z "${addon_url}" ]] && continue
        ! grep -q '#' <<<"${addon_url}" && continue
        app_json=$(jq -r "(.[] | select(.name == \"${app_name}\")).addons += [\"${addon_url}\"]" <<< "${app_json}")
    done

    # Copy downloaded file to cache
    if cp -f "${app_file}" "${INSTALLER_DOWNLOAD_CACHE_DIR}" 2>/dev/null; then
        [[ -x "$(command -v sha256sum)" ]] && \
            cd "${INSTALLER_DOWNLOAD_CACHE_DIR}" && \
            sha256sum "${app_filename}" > "${app_filename}.sha256" 2>/dev/null && \
            cd "${current_dir}" || return 0

        colorEcho "${CYAN}  Cached: ${YELLOW}${INSTALLER_DOWNLOAD_CACHE_DIR}/${app_filename}"
    fi

    # Copy downloaded addon files to cache
    for addon_url in "${INSTALLER_ADDON_FILES[@]}"; do
        [[ -z "${addon_url}" ]] && continue
        addon_name=$(awk -F# '{print $1}' <<<"${addon_url}")
        if [[ -f "${WORKDIR}/${addon_name}" ]]; then
            if cp -f "${WORKDIR}/${addon_name}" "${INSTALLER_DOWNLOAD_CACHE_DIR}/${addon_name}" 2>/dev/null; then
                [[ -x "$(command -v sha256sum)" ]] && \
                    cd "${INSTALLER_DOWNLOAD_CACHE_DIR}" && \
                    sha256sum "${addon_name}" > "${addon_name}.sha256" 2>/dev/null && \
                    cd "${current_dir}" || return 0

                colorEcho "${CYAN}  Cached: ${YELLOW}${INSTALLER_DOWNLOAD_CACHE_DIR}/${addon_name}"
            fi
        fi
    done

    # Save JSON to file
    echo "${app_json}" > "${app_info_file}"

    # Replace `$HOME` with `~`
    sed -i "s|$HOME|~|g" "${app_info_file}"

    return 0
}

# Load downloaded file from cache
function App_Installer_Load_from_Cache() {
    local app_name=$1
    local app_version=$2
    local app_file=$3
    local download_filename app_info_file json_app_version

    [[ -z "${app_name}" ]] && return 1
    [[ -z "${app_version}" ]] && return 1
    [[ -z "${app_file}" ]] && return 1

    [[ -z "${INSTALLER_DOWNLOAD_CACHE_DIR}" || ! -d "${INSTALLER_DOWNLOAD_CACHE_DIR}" ]] && return 1

    app_info_file="${INSTALLER_DOWNLOAD_CACHE_DIR}/apps.json"
    [[ ! -f "${app_info_file}" ]]  && return 1

    json_app_version=$(jq -r ".[] | select(.name == \"${app_name}\").version//empty" "${app_info_file}")
    version_gt "${app_version}" "${json_app_version}" && return 1

    download_filename=$(basename "${app_file}")
    [[ ! -f "${INSTALLER_DOWNLOAD_CACHE_DIR}/${download_filename}" ]] && return 1

    colorEcho "${CYAN}  From cache ${ORANGE}${INSTALLER_DOWNLOAD_CACHE_DIR}/${download_filename}"
    cp -f "${INSTALLER_DOWNLOAD_CACHE_DIR}/${download_filename}" "${app_file}" 2>/dev/null || return 1

    return 0
}

# Clear old version downloaded file from cache
function App_Installer_Clear_Cache() {
    local app_info_file app_urls app_addons url app_filename addon_name finded_file finded_name
    local keep_files=()

    [[ -z "${INSTALLER_DOWNLOAD_CACHE_DIR}" || ! -d "${INSTALLER_DOWNLOAD_CACHE_DIR}" ]] && return 1

    app_info_file="${INSTALLER_DOWNLOAD_CACHE_DIR}/apps.json"
    [[ ! -f "${app_info_file}" ]]  && return 1

    app_urls=$(jq -r ".[] | .urls[]" "${app_info_file}")
    [[ -z "${app_urls}" ]] && return 1

    while read -r url; do
        [[ -z "${url}" ]] && continue

        app_filename=$(awk -F"/" '{print $NF}' <<<"${url}")
        app_filename="${app_filename%%[?#]*}"
        [[ -z "${app_filename}" ]] && continue

        if [[ -f "${INSTALLER_DOWNLOAD_CACHE_DIR}/${app_filename}" ]]; then
            keep_files+=("${app_filename}")
        fi
    done <<<"${app_urls}"

    # additional downloads
    app_addons=$(jq -r ".[] | select(has(\"addons\")) | .addons[]" "${app_info_file}")
    while read -r url; do
        [[ -z "${url}" ]] && continue

        addon_name=$(awk -F# '{print $1}' <<<"${url}")
        [[ -z "${addon_name}" ]] && continue

        if [[ -f "${INSTALLER_DOWNLOAD_CACHE_DIR}/${addon_name}" ]]; then
            keep_files+=("${addon_name}")
        fi
    done <<<"${app_addons}"

    find "${INSTALLER_DOWNLOAD_CACHE_DIR}" -type f -not \( -name "*.json" -or -name "*.sha256" \) -print0 | while IFS= read -r -d '' finded_file; do
        finded_name=$(basename "${finded_file}")
        [[ -z "${finded_name}" ]] && continue

        if [[ " ${keep_files[*]} " != *" ${finded_name} "* ]]; then
            rm -f "${finded_file}"
            [[ -f "${finded_file}.sha256" ]] && rm -f "${finded_file}.sha256"
            colorEcho "${RED}Deleted: ${YELLOW}${finded_file}"
        fi
    done

    return 0
}

# Get installed app version
function App_Installer_Get_Installed_Version() {
    local appBinary=$1
    local binaryFile versionFile

    [[ -z "${appBinary}" ]] && colorEcho "${FUCHSIA}App binary name${RED} can't empty!" && return 1

    [[ -n "${INSTALLER_INSTALL_PATH}" ]] && binaryFile="${INSTALLER_INSTALL_PATH}/${appBinary}"
    if ! sudo test -f "${binaryFile}"; then
        binaryFile=$(which "${appBinary}" 2>/dev/null)
        sudo test -f "${binaryFile}" && binaryFile=$(readlink -f "${appBinary}" 2>/dev/null)
        [[ -n "${binaryFile}" && "$(basename "${binaryFile}")" != "${appBinary}" ]] && binaryFile=""
    fi
    [[ -z "${binaryFile}" ]] && INSTALLER_VER_CURRENT="0.0.0" && return 1

    # Get version from version file
    if [[ -f "${INSTALLER_INSTALL_VERSIONFILE}" ]]; then
        INSTALLER_VER_CURRENT=$(grep -E "${appBinary}[[:space:]]+" "${INSTALLER_INSTALL_VERSIONFILE}" 2>/dev/null | awk '{print $2}' | head -n1)
    fi

    if [[ -z "${INSTALLER_VER_CURRENT}" || "${INSTALLER_VER_CURRENT}" == "0.0.0" ]]; then
        versionFile="${binaryFile}.version"
        [[ -f "${versionFile}" ]] && INSTALLER_VER_CURRENT=$(sudo head -n1 "${versionFile}")
    fi

    # Get version from binary
    if [[ -z "${INSTALLER_VER_CURRENT}" || "${INSTALLER_VER_CURRENT}" == "0.0.0" ]]; then
        INSTALLER_VER_CURRENT=$(${binaryFile} --version 2>/dev/null | grep -Eo '([0-9]{1,}\.)+[0-9]{1,}' | head -n1)
        [[ -z "${INSTALLER_VER_CURRENT}" ]] && INSTALLER_VER_CURRENT=$(${binaryFile} -v 2>/dev/null | grep -Eo '([0-9]{1,}\.)+[0-9]{1,}' | head -n1)
        [[ -z "${INSTALLER_VER_CURRENT}" ]] && INSTALLER_VER_CURRENT=$(${binaryFile} -V 2>/dev/null | grep -Eo '([0-9]{1,}\.)+[0-9]{1,}' | head -n1)
        [[ -z "${INSTALLER_VER_CURRENT}" ]] && INSTALLER_VER_CURRENT=$(${binaryFile} version 2>/dev/null | grep -Eo '([0-9]{1,}\.)+[0-9]{1,}' | head -n1)
    fi

    if [[ -z "${INSTALLER_VER_CURRENT}" || "${INSTALLER_VER_CURRENT}" == "0.0.0" ]]; then
        INSTALLER_VER_CURRENT=$(${appBinary} --version 2>/dev/null | grep -Eo '([0-9]{1,}\.)+[0-9]{1,}' | head -n1)
        [[ -z "${INSTALLER_VER_CURRENT}" ]] && INSTALLER_VER_CURRENT=$(${appBinary} -v 2>/dev/null | grep -Eo '([0-9]{1,}\.)+[0-9]{1,}' | head -n1)
        [[ -z "${INSTALLER_VER_CURRENT}" ]] && INSTALLER_VER_CURRENT=$(${appBinary} -V 2>/dev/null | grep -Eo '([0-9]{1,}\.)+[0-9]{1,}' | head -n1)
        [[ -z "${INSTALLER_VER_CURRENT}" ]] && INSTALLER_VER_CURRENT=$(${appBinary} version 2>/dev/null | grep -Eo '([0-9]{1,}\.)+[0-9]{1,}' | head -n1)
    fi

    [[ -z "${INSTALLER_VER_CURRENT}" ]] && INSTALLER_VER_CURRENT="0.0.0" && return 1

    return 0
}

# Update installed app version
function App_Installer_Update_Installed_Version() {
    local appBinary=$1
    local appVersion=$2
    local versionFile

    [[ -z "${appBinary}" ]] && return 1
    [[ -z "${appVersion}" ]] && return 1

    binaryFile=$(which "${appBinary}" 2>/dev/null)
    [[ -z "${binaryFile}" ]] && return 1

    if [[ -n "${INSTALLER_INSTALL_VERSIONFILE}" ]]; then
        if grep -Eq "${appBinary}[[:space:]]+" "${INSTALLER_INSTALL_VERSIONFILE}" 2>/dev/null; then
            sed -i "s|${appBinary}[[:space:]]\+.*|${appBinary} ${appVersion}|" "${INSTALLER_INSTALL_VERSIONFILE}"
        else
            echo "${appBinary} ${appVersion}" >> "${INSTALLER_INSTALL_VERSIONFILE}"
        fi
    else
        versionFile="${binaryFile}.version"
        echo "${appVersion}" | sudo tee "${versionFile}" >/dev/null
    fi

    return 0
}

# Auto extract download address, decompress and install prebuilt binary from given URL
function installPrebuiltBinary() {
    # Usage:
    # installPrebuiltBinary rclone "rclone/rclone" # github releases
    # installPrebuiltBinary nnn "jarun/nnn" "nnn-nerd-.*\.tar\.gz" # github releases
    # installPrebuiltBinary earthly "earthly/earthly" "earthly-*" # github releases
    # installPrebuiltBinary "https://dev.yorhel.nl/ncdu" "/download/ncdu-[^<>:;,?\"*|/]+\.tar\.gz" "ncdu-.*\.tar\.gz" # full URL

    # Or separated by #: binary_name#remote_url#archive_file_extension#file_match_pattern#version_match_pattern#multi_match_filter
    # installPrebuiltBinary 'tspin#bensadeh/tailspin#tar.gz#tspin*' # github releases
    # installPrebuiltBinary 'ncdu#https://dev.yorhel.nl/ncdu#tar.gz#ncdu-[^<>:;,?"*|/]+\.tar\.gz#ncdu-.*\.tar\.gz' # full URL

    # Or use in script, for example: `cross/mihomo_installer.sh`, `installer/ffsend_installer.sh`, `installer/tailsping_installer.sh`
    local binary_name=$1
    local remote_url=$2
    local file_match_pattern=$3
    local version_match_pattern=$4
    local multi_match_filter=$5
    local workdir_self_created="no"
    local binary_installed="no"
    local binary_url_pattern

    [[ -z "${binary_name}" ]] && colorEcho "${FUCHSIA}Binary name${RED} can't empty!" && return 1

    # Update only
    [[ "${IS_UPDATE_ONLY}" == "yes" && ! "$(command -v "${binary_name}")" ]] && return 0

    # Reset ENV vars if there is an application installed before
    if [[ -n "${INSTALLER_APP_NAME}" || "${INSTALLER_IS_INSTALL}" != "yes" ]]; then
        App_Installer_Reset
        [[ "${INSTALLER_BINARY_NO_VERSION_COMMAND}" == "yes" ]] && INSTALLER_VERSION_TO_FILE="yes"
    fi

    if [[ -z "${WORKDIR}" || "${WORKDIR}" != "/tmp/"* || ! -d "${WORKDIR}" ]]; then
        WORKDIR="$(mktemp -d)"
        [[ -z "${CURRENT_DIR}" || ! -d "${CURRENT_DIR}" ]] && CURRENT_DIR=$(pwd)
        workdir_self_created="yes"
    fi

    # maybe: binary_name#remote_url#archive_file_extension#file_match_pattern#version_match_pattern#multi_match_filter
    # tspin#bensadeh/tailspin#tar.gz#tspin*
    # ncdu#https://dev.yorhel.nl/ncdu#tar.gz#ncdu-[^<>:;,?"*|/]+\.tar\.gz#ncdu-.*\.tar\.gz
    if [[ -z "${remote_url}" ]]; then
        binary_url_pattern="${binary_name}"

        binary_name=$(awk -F'#' '{print $1}' <<<"${binary_url_pattern}")
        remote_url=$(awk -F'#' '{print $2}' <<<"${binary_url_pattern}")

        [[ -z "${remote_url}" ]] && colorEcho "${FUCHSIA}URL${RED} can't empty!" && return 1

        INSTALLER_ARCHIVE_EXT=$(awk -F'#' '{print $3}' <<<"${binary_url_pattern}")
        file_match_pattern=$(awk -F'#' '{print $4}' <<<"${binary_url_pattern}")
        version_match_pattern=$(awk -F'#' '{print $5}' <<<"${binary_url_pattern}")
        multi_match_filter=$(awk -F'#' '{print $6}' <<<"${binary_url_pattern}")
    fi

    # file match pattern with archive_file_extension
    if [[ -n "${file_match_pattern}" ]]; then
        grep -Eq '\$$|\*$' <<<"${file_match_pattern}" || file_match_pattern="${file_match_pattern}*"

        if [[ -n "${INSTALLER_ARCHIVE_EXT}" ]]; then
            if ! grep -q "${INSTALLER_ARCHIVE_EXT//./\\\.}" <<<"${file_match_pattern}"; then
                file_match_pattern="${file_match_pattern}\.${INSTALLER_ARCHIVE_EXT//./\\.}"
            fi
        fi

        file_match_pattern="${file_match_pattern//\*/.*}"
    fi

    INSTALLER_APP_NAME="${binary_name}"
    # [[ -z "${file_match_pattern}" ]] && INSTALLER_INSTALL_NAME="${binary_name}"
    [[ -z "${INSTALLER_INSTALL_NAME}" ]] && INSTALLER_INSTALL_NAME="${binary_name}"

    if [[ "${remote_url}" =~ ^(https?://|ftp://) ]]; then
        INSTALLER_CHECK_URL="${remote_url}"
    else
        # github releases
        INSTALLER_GITHUB_REPO="${remote_url}"
        remote_url="https://api.github.com/repos/${INSTALLER_GITHUB_REPO}/releases/latest"
        INSTALLER_CHECK_URL="${remote_url}"
    fi

    # remote version
    if [[ -z "${INSTALLER_VER_REMOTE}" ]]; then
        colorEcho "${BLUE}Checking ${FUCHSIA}${INSTALLER_APP_NAME}${BLUE}..."
        App_Installer_Get_Remote_Version "${INSTALLER_CHECK_URL}"
    fi

    # installed version
    if [[ -n "${INSTALLER_VER_REMOTE}" && "${INSTALLER_VER_CURRENT}" == "0.0.0" ]]; then
        App_Installer_Get_Installed_Version "${INSTALLER_APP_NAME}"
        if version_le "${INSTALLER_VER_REMOTE}" "${INSTALLER_VER_CURRENT}"; then
            # colorEcho "${FUCHSIA}${INSTALLER_APP_NAME} ${YELLOW}${INSTALLER_VER_REMOTE}${BLUE} already installed!"
            return 0
        fi
    fi

    [[ -z "${INSTALLER_ARCHIVE_EXEC_NAME}" ]] && INSTALLER_ARCHIVE_EXEC_NAME="${binary_name}*"

    if App_Installer_Get_Remote_URL "${remote_url}" "${file_match_pattern}" "${version_match_pattern}" "${multi_match_filter}"; then
        [[ "${INSTALLER_DOWNLOAD_URL}" =~ ^(https?://|ftp://) ]] || INSTALLER_DOWNLOAD_URL="${remote_url}${INSTALLER_DOWNLOAD_URL}"
        if App_Installer_Install "${remote_url}"; then
            binary_installed="yes"
        fi
    fi

    if [[ "${workdir_self_created}" == "yes" ]]; then
        cd "${CURRENT_DIR}" || return 1
        rm -rf "${WORKDIR}"
    fi

    if [[ "${binary_installed}" == "yes" ]]; then
        return 0
    else
        colorEcho "${RED}  Install ${FUCHSIA}${INSTALLER_APP_NAME}${RED} failed!"
        return 1
    fi
}

# Install app using brew, cargo, go...
function installBuildBinary() {
    # installBuildBinary sd sd cargo
    # installBuildBinary fvm fvm brew
    # installBuildBinary protoc-gen-go protoc-gen-go go "google.golang.org/protobuf/cmd/protoc-gen-go@latest"
    local app_name=$1
    local binary_name=$2
    local install_method=$3
    local install_url=$4
    local update_binary="no"
    local binary_full binary_go current_dir

    [[ -z "${binary_name}" ]] && binary_name="${app_name}"

    if [[ -x "$(command -v "${binary_name}")" ]]; then
        update_binary="yes"
        binary_full=$(readlink -f "$(which "${binary_name}")")

        # GOPATH
        [[ -x "$(command -v go)" ]] && binary_go=$(go env GOPATH 2>/dev/null)
        [[ -z "${binary_go}" && -n "${GOPATH}" ]] && binary_go="${GOPATH}"
        [[ -z "${binary_go}" ]] && binary_go="/go/"

        case "${binary_full}" in
            *cargo*)
                [[ -x "$(command -v cargo)" ]] && install_method="cargo"
                ;;
            *brew*)
                [[ -x "$(command -v brew)" ]] && install_method="brew"
                ;;
            *${binary_go}*)
                [[ -x "$(command -v go)" ]] && install_method="go"
                ;;
        esac
    fi

    if [[ -z "${install_method}" ]]; then
        if [[ -x "$(command -v cargo)" ]]; then
            install_method="cargo"
        elif [[ -x "$(command -v brew)" ]]; then
            install_method="brew"
        fi

        [[ -n "${install_url}" && -x "$(command -v go)" ]] && install_method="go"
    fi

    if [[ ! -x "$(command -v "${install_method}")" ]]; then
        colorEcho "${FUCHSIA}${install_method}${RED} is not installed!"
        return 1
    fi

    current_dir=$(pwd)

    case "${install_method}" in
        cargo)
            # Install via rust cargo from source on crates.io
            if [[ -x "$(command -v cargo-binstall)" ]]; then
                if ! cargo binstall --no-confirm "${app_name}" 2>/dev/null; then
                    cargo install "${app_name}"
                fi
            else
                cargo install "${app_name}"
            fi
            ;;
        brew)
            # Install via Homebrew
            if [[ "${update_binary}" == "yes" ]]; then
                brew upgrade "${app_name}"
            else
                brew install "${app_name}"
            fi
            ;;
        go)
            # Install via go
            go install "${install_url}"
            ;;
        zig)
            # Install via zig
            if [[ -d "${install_url}" ]]; then
                cd "${install_url}" || return 0

                if zig build --release=fast -Dstrip; then
                    if [[ -f "${install_url}/zig-out/bin/${binary_name}" ]]; then
                        [[ -z "${INSTALLER_INSTALL_PATH}" ]] && INSTALLER_INSTALL_PATH="/usr/local/bin"
                        [[ -z "${binary_full}" ]] && binary_full="${INSTALLER_INSTALL_PATH}/${binary_name}"
                        sudo install -m0755 "${install_url}/zig-out/bin/${binary_name}" "${binary_full}"
                    fi
                fi

                cd "${current_dir}" || return 0
            fi
            ;;
    esac
}

## Download and decrypt file that encrypt with OpenSSL
## Using the AES-256-CBC algorithm with key file
## Create a key-file
# openssl rand 256 > keyfile.key
# openssl rand -hex 256 > keyfile.key
# openssl rand -base64 256 > keyfile.key
## Encryption
# openssl enc -e -aes256 -pbkdf2 -in file.txt -out file.enc -kfile keyfile.key
## Decryption
# openssl enc -d -aes256 -pbkdf2 -in file.enc -out file.txt -kfile keyfile.key
function downloadDecryptFile() {
    # Usage: downloadDecryptFile "https://transfer.sh/xxxx/file.enc" "file.enc" "$HOME/keyfile.key" "file.txt"
    local download_url=$1
    local download_filename=$2
    local encrypt_keyfile=$3
    local decrypt_filename=$4
    local SaltedStartLine

    [[ -z "${download_url}" ]] && colorEcho "${FUCHSIA}Download URL${RED} can't empty!" && return 1

    if [[ -z "${download_filename}" ]]; then
        # scheme:[//authority][/path][?query][#fragment]
        download_filename=$(awk -F"/" '{print $NF}' <<<"${download_url}")
        download_filename="${download_filename%%[?#]*}"
    fi

    # Download
    colorEcho "${BLUE}Downloading ${FUCHSIA}${download_url}${BLUE} to ${ORANGE}${download_filename}${BLUE}..."
    curl "${CURL_DOWNLOAD_OPTS[@]}" --noproxy "*" -o "${download_filename}" "${download_url}"
    curl_rtn_code=$?

    if [[ ${curl_rtn_code} -eq 0 ]]; then
        if [[ -n "${encrypt_keyfile}" && -n "${decrypt_filename}" ]]; then
            colorEcho "${BLUE}Decrypting ${FUCHSIA}${download_url}${BLUE} to ${ORANGE}${decrypt_filename}${BLUE} using ${CYAN}${encrypt_keyfile}${BLUE}..."
            if ! openssl enc -d -aes256 -pbkdf2 -in "${download_filename}" -out "${decrypt_filename}" -kfile "${encrypt_keyfile}"; then
                return 1
            fi
        fi
    else
        return 1
    fi

    return 0
}
