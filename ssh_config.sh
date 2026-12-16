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


## Giving a user sudo privileges
## You will need to logout and back in for changes to take effect
# sudo usermod -aG sudo <username>

# grep -Ei 'Forward|Authentication' "/etc/ssh/sshd_config"

# /etc/ssh/ssh_config.d/
SSH_CONFIG_D="NO"
SSH_CONFIG_HARDEN=""
SSH_CONFIG_PQC=""

# ssh
if systemctl is-enabled ssh >/dev/null 2>&1; then
    sudo test -d "/etc/ssh/ssh_config.d" && \
        SSH_CONFIG_HARDEN="/etc/ssh/ssh_config.d/99-hardening.conf" && \
        SSH_CONFIG_PQC="/etc/ssh/ssh_config.d/99-post-quantum-kex.conf"
fi

# sshd
if systemctl is-enabled sshd >/dev/null 2>&1; then
    sudo test -d "/etc/ssh/sshd_config.d" && \
        SSH_CONFIG_HARDEN="/etc/ssh/sshd_config.d/99-hardening.conf" && \
        SSH_CONFIG_PQC="/etc/ssh/sshd_config.d/99-post-quantum-kex.conf"
fi

# Hardening SSH configuration
if ! sudo test -f "${SSH_CONFIG_HARDEN}"; then
    if [[ -f "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/conf/ssh/99-hardening.conf" ]]; then
        sudo cp "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/conf/ssh/99-hardening.conf" "${SSH_CONFIG_HARDEN}"

        [[ -f "/etc/ssh/ssh_config.d/00-only-ssh-login.conf" ]] && sudo rm -f "/etc/ssh/ssh_config.d/00-only-ssh-login.conf"
        [[ -f "/etc/ssh/sshd_config.d/00-only-ssh-login.conf" ]] && sudo rm -f "/etc/ssh/sshd_config.d/00-only-ssh-login.conf"

        SSH_CONFIG_D="YES"
    fi
fi

# If `/etc/ssh/sshd_config.d` not exists, use the main configuration file
if [[ "${SSH_CONFIG_D}" == "NO" ]]; then
    # Disable Password Authentication
    sudo sed -i 's/[#]*[ ]*PasswordAuthentication.*/PasswordAuthentication no/g' "/etc/ssh/sshd_config"
    sudo sed -i 's/[#]*[ ]*ChallengeResponseAuthentication.*/ChallengeResponseAuthentication no/g' "/etc/ssh/sshd_config"

    # Disable Forwarding
    sudo sed -i 's/[#]*[ ]*AllowAgentForwarding.*/AllowAgentForwarding no/g' "/etc/ssh/sshd_config"
    sudo sed -i 's/[#]*[ ]*AllowTcpForwarding.*/AllowTcpForwarding no/g' "/etc/ssh/sshd_config"
    sudo sed -i 's/[#]*[ ]*X11Forwarding.*/X11Forwarding no/g' "/etc/ssh/sshd_config"
fi

# Post-Quantum Key Exchange (PQC) SSH configuration
SSH_VERSION=$(ssh -V 2>&1 | grep -Eo '([0-9]{1,}\.)+[0-9]{1,}' | head -n1)
if version_ge "${SSH_VERSION}" "10.0"; then
    if ! sudo test -f "${SSH_CONFIG_PQC}"; then
        if [[ -f "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/conf/ssh/99-pqc-with-ed25519.conf" ]]; then
            sudo cp "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/conf/ssh/99-pqc-with-ed25519.conf" "${SSH_CONFIG_PQC}"
        fi
    fi
fi

## Enable Post-Quantum Key Exchange (PQC) SSH configuration for OpenSSH 10.6+ in future
## Requires both client and server to support hybrid Post-Quantum Cryptography (PQC) key exchange algorithms
## That means both the client and server must be running OpenSSH 10.6 or later, and both must have the necessary PQC algorithms enabled in their configuration files.
# if version_ge "${SSH_VERSION}" "10.6"; then
#     if ! sudo test -f "${SSH_CONFIG_PQC}"; then
#         if [[ -f "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/conf/ssh/99-pqc-restrict.conf" ]]; then
#             sudo cp "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/conf/ssh/99-pqc-restrict.conf" "${SSH_CONFIG_PQC}"
#         fi
#     fi
# else
#     if version_ge "${SSH_VERSION}" "10.0"; then
#         if ! sudo test -f "${SSH_CONFIG_PQC}"; then
#             if [[ -f "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/conf/ssh/99-pqc-with-ed25519.conf" ]]; then
#                 sudo cp "${MY_SHELL_SCRIPTS:-$HOME/.dotfiles}/conf/ssh/99-pqc-with-ed25519.conf" "${SSH_CONFIG_PQC}"
#             fi
#         fi
#     fi
# fi

# Restart ssh service
systemctl is-enabled ssh >/dev/null 2>&1 && sudo systemctl restart ssh
systemctl is-enabled sshd >/dev/null 2>&1 && sudo systemctl restart sshd

# output the effective configuration
sudo sshd -T | grep -Ei 'Forward|Authentication|ClientAlive|PermitEmptyPasswords|PermitRootLogin|LoginGraceTime|MaxAuthTries|AllowUsers'


## Generate ssh key
## https://linux.die.net/man/1/ssh-keygen
## ssh-keygen [-q] [-b bits] -t type [-N new_passphrase] [-C comment] [-f output_keyfile]
# ssh-keygen -o -a 100 -t ed25519 -f ~/.ssh/id_ed25519 -C "<username@remote-server.org>"
# ssh-keygen -t rsa -b 4096 -C "$(whoami)@$(hostname)-$(date -I)"

## Fix: Load key ... bad permissions
# chmod 600 ~/.ssh/id_ed25519


## Install public key in remote machine's authorized_keys
# ssh-copy-id -i ~/.ssh/id_ed25519.pub username@remote-server.org
## or
# rsync -avzP ~/.ssh/id_ed25519.pub username@remote-server.org:
# ssh username@remote-server.org
# mkdir ~/.ssh && \
#     cat ~/id_ed25519.pub >> ~/.ssh/authorized_keys && \
#     rm -f ~/id_ed25519.pub && \
#     chmod 700 ~/.ssh/ && \
#     chmod 600 ~/.ssh/authorized_keys


## [How to Check Failed SSH Login Attempts in Linux](https://operavps.com/docs/check-failed-ssh-login-in-linux/)
# grep -E "Failed|Failure" /var/log/auth.log
# grep -E "Failed|Failure" /var/log/secure
# sudo journalctl -u ssh --since "yesterday"
# sudo journalctl -u sshd --since "yesterday"

cd "${CURRENT_DIR}" || exit