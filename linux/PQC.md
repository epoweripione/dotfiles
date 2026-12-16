# Post-Quantum Cryptography, PQC
- [Best practices for using post-quantum SSH](https://docs.cloud.google.com/compute/docs/connect/ssh-best-practices/post-quantum-ssh)
- [必须用 SSH 怎么防住“后量子与256位椭圆曲线危机”？一文讲透 SSH 密码机制、已知风险与各系统升级 OpenSSH 实战](https://www.dongvps.com/2026-12-04/ssh-cryptography-risks-and-openssh-upgrade-guide/)
- [SSH Cheatsheet](https://linuxize.com/cheatsheet/ssh/)

## Security Recommendations

最狠的物理/网络兜底：端口都连不上，数学再强也零攻击面：
- 永远不要把 `SSH` 端口直接暴露在公网 `0.0.0.0`
- 建议通过云防火墙只放行你自己的办公 IP
- 或者干脆关闭公网 SSH 端口，改由配置了 `PresharedKey`（PSK 对称预共享密钥）的 `WireGuard` 或内网跳板机进入后再连 SSH

## OpenSSH 10.0+ Configuration
### Server & Jump Server
```bash
# Verify OpenSSH version is 10.0+
ssh -V
ssh -Q kex | grep -i mlkem

# [SSH Hardening Guide: Best Practices for Linux Servers](https://linuxize.com/post/ssh-hardening-best-practices/)
sudo tee "/etc/ssh/sshd_config.d/99-hardening.conf" >/dev/null <<-'EOF'
# Force key-based authentication
PasswordAuthentication no

# Disable keyboard-interactive password prompts
KbdInteractiveAuthentication no

# Use Key-Based Authentication
PubkeyAuthentication yes

# Disable Empty Passwords
PermitEmptyPasswords no

# Disable root login
# PermitRootLogin no

# Allows root login only with SSH keys, not passwords
PermitRootLogin prohibit-password

# Restrict SSH access to listed users
# AllowUsers deploy admin

# How long the server waits for a user to authenticate before disconnecting
LoginGraceTime 30

# Limit Authentication Attempts
MaxAuthTries 3

# Agent forwarding lets a remote server use your local SSH agent for onward connections
# Disable it unless users need to connect from this server to other hosts with forwarded credentials
AllowAgentForwarding no

# TCP Forwarding for create SSH tunnels
AllowTcpForwarding no

# X11 forwarding for forward graphical applications over SSH
X11Forwarding no

# Idle Timeout: keep-alive message every 300 seconds (5 minutes)
ClientAliveInterval 300

# Disconnect after 2 missed keep-alives
ClientAliveCountMax 2
EOF

# OpenSSH 10.0+
# Strictly require post-quantum algorithms
sudo tee "/etc/ssh/sshd_config.d/99-post-quantum-kex.conf" >/dev/null <<-'EOF'
# 仅允许混合后量子密钥交换算法
# Require post-quantum key exchange algorithms only
KexAlgorithms mlkem768x25519-sha256,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com

# 配合现代对称加密与消息认证算法（保持高强度）
# Encryption algorithms allowed for SSH traffic
Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com

# Message authentication codes used to verify data integrity
MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com

# 主机与用户公钥仍使用当前最稳妥的 Ed25519
# Specifies the public key algorithms the server uses to prove its identity to clients (and restricts which HostKey files sshd uses)
HostKeyAlgorithms ssh-ed25519,ssh-ed25519-cert-v01@openssh.com

# Specifies the public key algorithms the server accepts from clients during user key-based login
PubkeyAcceptedAlgorithms ssh-ed25519,ssh-ed25519-cert-v01@openssh.com

# OpenSSH 10.6+: 只放行 RSA-SHA2 与 P-384/P-521 或混合 PQC 认证
# OpenSSH 10.6+: Restrict to RSA-SHA2, ECDSA P-384/P-521, and hybrid Post-Quantum Cryptography (PQC)
# HostKeyAlgorithms rsa-sha2-512,rsa-sha2-256,ecdsa-sha2-nistp384,ecdsa-sha2-nistp521,ssh-mldsa44-ed25519
# PubkeyAcceptedAlgorithms rsa-sha2-512,rsa-sha2-256,ecdsa-sha2-nistp384,ecdsa-sha2-nistp521,ssh-mldsa44-ed25519
EOF

# Test the SSH daemon configuration for syntax errors
sudo sshd -t

# Reload the SSH daemon to apply the change without dropping active sessions
sudo systemctl reload ssh || sudo systemctl reload sshd
```

### Client
- `~/.ssh/config`
- `/etc/ssh/sshd_config.d/99-post-quantum-kex.conf`

```toml
# 全局配置
Host *
    # 优先并强制使用混合后量子密钥交换
    KexAlgorithms mlkem768x25519-sha256,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com
    HostKeyAlgorithms ssh-ed25519,ssh-ed25519-cert-v01@openssh.com
    # 跳板机转发建议开启连接复用，降低频繁握手开销
    # Windows 版 OpenSSH 对 ControlMaster Unix Socket 支持不完善
    # Windows 配置文件中不要加 `ControlMaster auto`
    ControlMaster auto
    ControlPath ~/.ssh/cm-%r@%h:%p
    ControlPersist 10m
    # macOS 专属：将私钥密码存入钥匙串（Windows 需注释掉以下两行）
    UseKeychain yes
    AddKeysToAgent yes

# 跳板机
Host bastion
    HostName 10.0.1.10
    User deploy
    IdentityFile ~/.ssh/id_ed25519

# 内网目标机网段（通过跳板机端到端 PQC 转发）
Host 10.0.2.*
    ProxyJump bastion
    User deploy
    IdentityFile ~/.ssh/id_ed25519
```

### ProxyJump
```bash
ssh -J
ssh -v -J user@bastion user@target exit 2>&1 | grep 'kex: algorithm:'
```

### Logs
```bash
sudo journalctl -u ssh -u sshd --since "10 minutes ago" --no-pager
```

## Securely Rotate Ed25519 Login Keys
- 生成新密钥（务必设置 Passphrase 口令）
- 先把新公钥（`.pub`）追加进服务器 `~/.ssh/authorized_keys` 
- 新开终端窗口实测用新密钥登录成功
- 确认无误后再从服务器与 GitHub 等平台删掉旧的 `ssh-ed25519` 公钥

```bash
# OpenSSH version lower than 10.6
ssh-keygen -t rsa -b 4096 -f ~/ssh/id_rsa4096 -C "username@mail.com"
ssh-copy-id -i $HOME/.ssh/id_rsa4096.pub <user>@<host>

sudo ssh-keygen -t ecdsa -b 384 -f /etc/ssh/id_ecdsa_p384 -C "username@mail.com"
ssh-copy-id -i $HOME/.ssh/id_ecdsa_p384.pub <user>@<host>

sudo ssh-keygen -t ecdsa -b 512 -f /etc/ssh/id_ecdsa_p512 -C "username@mail.com"
ssh-copy-id -i $HOME/.ssh/id_ecdsa_p512.pub <user>@<host>

# OpenSSH 10.6+: Hybrid post-quantum host key algorithm `ssh-mldsa44-ed25519`
ssh -Q key | grep mldsa

# Generate a hybrid user key alongside the existing Ed25519 key
ssh-keygen -t mldsa44-ed25519 -f ~/.ssh/id_mldsa44_ed25519 -C "username@mail.com"
ssh-copy-id -i $HOME/.ssh/id_mldsa44_ed25519.pub <user>@<host>

# How can non-post-quantum SSH connections be found?
ssh -vv <user>@<host> 2>&1 | grep -iE "kex:|mlkem|host key"

# On a 10.6 server, list recent non-PQ clients (adjust the pattern to the exact log text on the build in use)
sudo journalctl -u ssh -u sshd --since "7 days ago" | grep -iE 'quantum|WarnWeakCrypto'
```

## macOS
```bash
brew install openssh
```

## Windows
```pwsh
winget search "openssh"
winget install --ID Microsoft.OpenSSH.Preview
```

## Ansible
### inventory.ini
```ini
[bastions]
bastion-01 ansible_host=10.0.1.10

[targets]
web-01 ansible_host=10.0.2.11
db-01  ansible_host=10.0.2.12

[targets:vars]
# 让 Ansible 控制机通过跳板机自动转发连接目标机
ansible_ssh_common_args='-o ProxyJump=deploy@10.0.1.10'
```

### deploy_ssh_pqc.yml
```yaml
---
- name: 部署 Debian 13 SSH 后量子密码 (PQC) 策略
  hosts: bastions:targets
  become: true
  gather_facts: true

  vars:
    pqc_kex: "mlkem768x25519-sha256,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com"
    sshd_dropin: "/etc/ssh/sshd_config.d/10-pqc.conf"
    ssh_client_dropin: "/etc/ssh/ssh_config.d/10-pqc.conf"

  tasks:
    - name: 校验目标系统为 Debian 13 (Trixie) 且 OpenSSH 版本达标
      ansible.builtin.assert:
        that:
          - ansible_distribution == "Debian"
          - ansible_distribution_major_version | int >= 13
        fail_msg: "当前主机非 Debian 13+，跳过强制 PQC 策略以防断连。"

    - name: 下发服务端与跳板机客户端 PQC 配置（带自动回滚）
      block:
        - name: 写入 sshd 后量子配置
          ansible.builtin.copy:
            dest: "{{ sshd_dropin }}"
            owner: root
            group: root
            mode: "0644"
            content: |
              # Managed by Ansible - Post-Quantum SSH Policy
              KexAlgorithms {{ pqc_kex }}
              Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com
              MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com
              HostKeyAlgorithms ssh-ed25519,ssh-ed25519-cert-v01@openssh.com
              PubkeyAcceptedAlgorithms ssh-ed25519,ssh-ed25519-cert-v01@openssh.com

        - name: 写入跳板机/本地出站客户端 PQC 配置
          ansible.builtin.copy:
            dest: "{{ ssh_client_dropin }}"
            owner: root
            group: root
            mode: "0644"
            content: |
              # Managed by Ansible - Outbound PQC Policy
              Host *
                  KexAlgorithms {{ pqc_kex }}

        - name: 测试 sshd 配置语法合法性
          ansible.builtin.command: sshd -t
          changed_when: false

        - name: 平滑重载 SSH 服务
          ansible.builtin.systemd:
            name: ssh
            state: reloaded

        - name: 验证生效的 KexAlgorithms 包含 mlkem768x25519-sha256
          ansible.builtin.command: sshd -T
          register: sshd_effective
          changed_when: false
          failed_when: "'mlkem768x25519-sha256' not in sshd_effective.stdout"

      rescue:
        - name: 配置校验失败，触发紧急回滚删除 drop-in 文件
          ansible.builtin.file:
            path: "{{ item }}"
            state: absent
          loop:
            - "{{ sshd_dropin }}"
            - "{{ ssh_client_dropin }}"

        - name: 重载恢复原 SSH 配置
          ansible.builtin.systemd:
            name: ssh
            state: reloaded

        - name: 抛出失败告警
          ansible.builtin.fail:
            msg: "PQC 配置在 {{ inventory_hostname }} 上验证失败，已自动回滚！"
```

### Verify
```bash
ansible-playbook -i inventory.ini deploy_ssh_pqc.yml --limit bastions
```
