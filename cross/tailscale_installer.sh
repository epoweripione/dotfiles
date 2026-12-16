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

# # [Tailscale - The easiest, most secure way to use WireGuard and 2FA](https://github.com/tailscale/tailscale)
INSTALLER_APP_NAME="Tailscale"
INSTALLER_GITHUB_REPO="tailscale/tailscale"
INSTALLER_BINARY_NAME="tailscale"

curl -fsSL https://tailscale.com/install.sh | sh

## After installation completes, start the Tailscale client:
# sudo tailscale up

## The output will display a URL that you can use to authenticate to your Tailscale network (known as a tailnet).
## After you authenticate, check the Machines page of the admin console to confirm the device appears in your tailnet.

## To display the Tailscale IPv4 and IPv6 addresses for your device, run:
# tailscale ip

## Check the connection status:
# tailscale status

## Disable key expiry
## To disable key expiry for a device, go to the `Machines` page of the admin console,
## select the `ellipsis` icon icon next to the device, then select `Disable key expiry`.

## If your device's key is already expired, you can use the following command to force re-authentication:
# sudo tailscale up --force-reauth

## Enable Tailscale SSH on your machine by running the following:
# tailscale set --ssh
