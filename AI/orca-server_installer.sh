#!/usr/bin/env bash

trap 'rm -rf "${WORKDIR}"' EXIT

[[ -z "${WORKDIR}" || "${WORKDIR}" != "/tmp/"* || ! -d "${WORKDIR}" ]] && WORKDIR="$(mktemp -d)"
[[ -z "${CURRENT_DIR}" || ! -d "${CURRENT_DIR}" ]] && CURRENT_DIR=$(pwd)

# Load custom functions
if type 'colorEcho' 2>/dev/null | grep -q 'function'; then
    :
else
    if [[ -s "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/custom_functions.sh" ]]; then
        source "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/custom_functions.sh"
    else
        echo "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/custom_functions.sh does not exist!"
        exit 0
    fi
fi

App_Installer_Reset

# [Orca - Bots inside your agent IDE](https://github.com/stablyai/orca)
INSTALLER_APP_NAME="orca-server"
INSTALLER_GITHUB_REPO="stablyai/orca"
INSTALLER_BINARY_NAME="orca-ide"

INSTALLER_INSTALL_DIR="/opt/orca-server"

if [[ -f "${INSTALLER_INSTALL_DIR}/${INSTALLER_BINARY_NAME}" ]]; then
    INSTALLER_IS_UPDATE="yes"
    INSTALLER_VER_CURRENT=$("${INSTALLER_INSTALL_DIR}/${INSTALLER_BINARY_NAME}" --version 2>&1 | grep -Eo '([0-9]{1,}\.)+[0-9]{1,}' | head -n1)
else
    [[ "${IS_UPDATE_ONLY}" == "yes" ]] && INSTALLER_IS_INSTALL="no"
fi

if [[ "${INSTALLER_IS_INSTALL}" == "yes" ]]; then
    colorEcho "${BLUE}Checking ${FUCHSIA}${INSTALLER_APP_NAME}${BLUE}..."

    INSTALLER_CHECK_URL="https://api.github.com/repos/${INSTALLER_GITHUB_REPO}/releases/latest"
    App_Installer_Get_Remote_Version "${INSTALLER_CHECK_URL}"
    if version_le "${INSTALLER_VER_REMOTE}" "${INSTALLER_VER_CURRENT}"; then
        INSTALLER_IS_INSTALL="no"
    fi
fi

if [[ "${INSTALLER_IS_INSTALL}" == "yes" ]]; then
    [[ -z "${OS_INFO_TYPE}" ]] && get_os_type
    [[ -z "${OS_INFO_ARCH}" ]] && get_arch

    case "${OS_INFO_ARCH}" in
        amd64)
            INSTALLER_FILE_NAME="orca-server-${OS_INFO_TYPE}-x64.tar.gz"
            ;;
        arm64)
            INSTALLER_FILE_NAME="orca-server-${OS_INFO_TYPE}-${OS_INFO_ARCH}.tar.gz"
            ;;
    esac

    if [[ -n "${INSTALLER_FILE_NAME}" ]]; then
        colorEcho "${BLUE}  Installing ${FUCHSIA}${INSTALLER_APP_NAME} ${YELLOW}${INSTALLER_VER_REMOTE}${BLUE}..."
        INSTALLER_DOWNLOAD_URL="${GITHUB_DOWNLOAD_URL:-https://github.com}/${INSTALLER_GITHUB_REPO}/releases/download/v${INSTALLER_VER_REMOTE}/${INSTALLER_FILE_NAME}"
        INSTALLER_DOWNLOAD_FILE="${WORKDIR}/${INSTALLER_FILE_NAME}"
        if App_Installer_Download "${INSTALLER_DOWNLOAD_URL}" "${INSTALLER_DOWNLOAD_FILE}"; then
            sudo mkdir -p "${INSTALLER_INSTALL_DIR}"
            sudo tar -xzf "${INSTALLER_DOWNLOAD_FILE}" -C "${INSTALLER_INSTALL_DIR}" --strip-components=1

            # Save downloaded file to cache
            App_Installer_Save_to_Cache "${INSTALLER_APP_NAME}" "${INSTALLER_VER_REMOTE}" "${INSTALLER_DOWNLOAD_FILE}"
        fi
    fi
fi

if [[ -d "/opt/orca-server/bin" ]]; then
    [[ ":$PATH:" != *":/opt/orca-server/bin:"* ]] && export PATH=$PATH:/opt/orca-server/bin
fi

## [Remote Orca Servers](https://orca.dev/docs/remote-servers)
# orca-ide serve --pairing-address <server-tailscale-ip-or-hostname>

## orca serve as a service
# orca-ide serve service install --port 6768
# orca-ide serve service status
# orca-ide serve service uninstall

## Limit terminal memory on a Linux server
## By default, nothing caps how much memory a terminal's processes use,
## so one runaway job can push the whole server into the kernel's out-of-memory killer.
## On Linux you can cap each terminal by setting these variables in the environment that starts orca serve (or in its service unit):
# export ORCA_TERMINAL_MEMORY_MAX=16G      # memory per terminal, 256M or more
# export ORCA_TERMINAL_MEMORY_SWAP_MAX=0   # swap per terminal; 0 means no swap
# orca-ide serve --pairing-address 100.64.1.20

## Use the GPU on a Linux server
# export ORCA_SERVE_GPU=1
# orca-ide serve --pairing-address 100.64.1.20

## Mobile from a headless server
## For the Orca mobile app, request a mobile-scoped QR code and link:
# orca-ide serve --pairing-address 100.64.1.20 --mobile-pairing

## Pair without restarting the server
# orca-ide pair --mobile --address 100.64.1.20   # QR code and link for Orca Mobile
# orca-ide pair --address 100.64.1.20            # access link for another Orca
