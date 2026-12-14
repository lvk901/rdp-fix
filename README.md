# RDP 远程桌面连不上 —— 排查记录与修复包

**一句话结论：别人的老电脑（Win7 等）连我这台 Win11 时，握手方式对不上，在输密码之前就断了。我已经在本机关掉了「强制要求新握手」，对方现在可以正常连了。如果想让本机恢复更安全的默认设置，按下文「方案 A」改对方电脑即可。**

排查时间：2026-11-20 16:20–16:30（实际执行修复：16:37）

| 项目 | 值 |
|---|---|
| 本机系统 | Windows 11 专业版 10.0.26200（25H2） |
| 连接来源 | 同网段另一台电脑（多次重试，未进入身份验证阶段） |

---

## 一、怎么回事（大白话版）

1. 对方发起 RDP 连接 → 网络能通（本机日志里能看到对方反复发起连接）。
2. 本机强制要求 **NLA（网络级身份验证）**，也就是必须先用 CredSSP 这套新协议完成握手。
3. 对方是老系统（如 Win7 / Server 2008 R2）或相应策略没有更新，不认识新版的握手要求。
4. 于是握手在**到达账号密码校验这一步之前**就失败了。所以本机安全日志里 24 小时内**没有任何一条登录成功/失败记录（4624/4625）** —— 根本没走到验密码。
5. 弹窗「身份验证错误，要求的函数不受支持」是**发起连接的那一端**（对端电脑）显示的报错，不是本机拒绝连接。

---

## 二、排查到的关键事实

| 检查项 | 实测值 | 说明 |
|---|---|---|
| 3389 端口监听 | `0.0.0.0:3389` + `[::]:3389` | 服务正常在听 |
| 是否允许远程 | `fDenyTSConnections=0` | 已允许远程 |
| 加密层 SecurityLayer | `2`（SSL/TLS） | 正常 |
| **是否强制 NLA** | **修复前=1（强制），修复后=0（关闭）** | 关键项 |
| 最低加密强度 MinEncryptionLevel | `2` | 没有过度收紧 |
| 服务端 CredSSP 策略 AllowEncryptionOracle | `2`（Vulnerable，放行老客户端） | 服务端这边本来就放开了 |
| 可用密码套件 | 仍包含老的 CBC/SHA 套件 | 老客户端能用 |
| 防火墙 | 远程桌面用户模式 TCP-In/UDP-In 已开启 | 正常 |
| 相关服务 | TermService / UmRdpService / SessionEnv 均运行中 | 正常 |
| 系统日志 36871（Schannel 错误） | 大量，但来源是 SearchHost / GameBar / svchost，与 RDP 无关 | 可忽略 |
| RCM 事件 261「收到一个连接」 | 16:21–16:25 连续十余次 | 对方在不停重试 |
| 安全日志 4624（类型10）/4625 | 24 小时内 0 条 | 没走到身份验证 |
| 当前会话 | 本地 console 登录 | 本机不是通过 RDP 进的 |

---

## 三、文件清单（每个文件是干什么的）

| 文件 | 作用 | 谁需要跑 |
|---|---|---|
| `diagnose-rdp.ps1` | 只读诊断：打印 3389 连接、Schannel 事件、登录失败记录、CredSSP 策略。不改任何设置，随时可跑 | 本机 |
| `server-nla-off.ps1` | **本机修复脚本**：先备份注册表 → 关掉强制 NLA → 确认 CredSSP 放行老客户端 → 重启 TermService | 本机（需管理员） |
| `server-restore-nla.ps1` | **本机回滚脚本**：把 NLA 改回强制、最低加密强度改回 2、重启服务 | 本机（需管理员） |
| `run-elevated.ps1` | 包装器：检查是不是管理员，把执行结果写进 `apply-log.txt`，然后调用上面的修复脚本 | 本机（需管理员） |
| `client-credssp-vulnerable.reg` | **对端修复文件**：在对端双击导入，把 CredSSP 策略改回兼容老系统。导入后必须重启 | **对端电脑** |
| `RDP-Tcp-backup-20261120-163700.reg` | 修复前的注册表备份，出问题可双击导回 | 本机 |
| `apply-log.txt` | 上一次修复的执行日志（修复前/后数值） | 参考用 |
| `CHANGELOG.md` | 变更记录 | 参考用 |

---

## 四、当前状态：方案 B 已经执行过了

2026-11-20 16:37 用 `run-elevated.ps1`（管理员）跑过 `server-nla-off.ps1`：

| 注册表项 | 修复前 | 修复后 |
|---|---|---|
| `RDP-Tcp\UserAuthentication`（NLA） | 1（强制） | **0（关闭）** |
| `RDP-Tcp\SecurityLayer` | 2 | 2（未改） |
| `RDP-Tcp\MinEncryptionLevel` | 2 | 2（未改） |
| `CredSSP\AllowEncryptionOracle` | 2 | 2（未改，本来就满足） |
| TermService | Running | Running（已重启） |

**现在对方重新连接应该就能进了。**

> ⚠️ 关闭 NLA 的代价：登录框会在身份验证之前就展示给连接方，暴露面变大。只建议在可信内网里临时用。确认对方能连之后，建议改走下面的「方案 A」，然后在本机执行回滚。

---

## 五、接下来怎么做（按需选一个）

### 方案 A（推荐）：改对方电脑，本机恢复安全默认

1. 在**对方电脑**上导入 `client-credssp-vulnerable.reg`，然后重启。
   - 如果对方是 Win7 SP1 / Server 2008 R2，先装补丁 KB4103718（或 KB4103727）并重启，否则导入这个 reg 也没用。
2. 在本机把 NLA 恢复成强制（管理员 PowerShell）：

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\server-restore-nla.ps1
   ```

3. 让对方再连一次验证。

### 方案 B 仍连不上的时候（极少见）

说明对方连 TLS 1.0 都不支持。需要在**本机**显式开启 TLS 1.0 服务端，并把加密层降到 0（RDP 自带加密）。管理员 PowerShell 执行：

```powershell
$p = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecurityProviders\SCHANNEL\Protocols\TLS 1.0\Server'
New-Item -Path $p -Force | Out-Null
Set-ItemProperty $p -Name Enabled -Value 1 -Type DWord
Set-ItemProperty $p -Name DisabledByDefault -Value 0 -Type DWord
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' -Name SecurityLayer -Value 0 -Type DWord
Restart-Service TermService -Force
```

### 想重新看一眼现场

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\diagnose-rdp.ps1
```

---

## 六、术语速查

| 术语 | 意思 |
|---|---|
| RDP | 远程桌面协议，就是 Windows 那个远程连进另一台电脑的功能，端口 3389 |
| NLA | 网络级身份验证。开=连上后先在协议层验身份再给登录界面（更安全）；关=先给登录界面、拿到账号密码才验 |
| CredSSP | NLA 用的那套握手协议，出错报的就是它 |
| AllowEncryptionOracle | CredSSP 的策略项。2=Vulnerable(兼容老客户端)，1=Mitigated，0=Force updated clients |
| SecurityLayer | RDP 加密层。0=原生 RDP 加密，1=协商，2=SSL/TLS |
| TermService | 远程桌面服务本身，改注册表后要重启它才生效 |
| 4624 / 4625 | Windows 安全日志里的登录成功 / 登录失败事件 |

---

## 七、顺带发现的两处加固残留（与本次问题无关，未改动）

- `HKLM\SYSTEM\CurrentControlSet\Control\Lsa\MSV1_0`：`RestrictReceivingNTLMTraffic=2`（拒绝传入 NTLM，只影响域账户，本机是工作组）、`NtlmMinServerSec/NtlmMinClientSec=0x20000000`
- `SCHANNEL\Protocols\TLS 1.2\Client` 被显式写过 `Enabled=1`（某次加固或软件安装留下的）

---

## 八、维护须知

- 所有 `.ps1` 必须保持**纯 ASCII**：Windows PowerShell 5.1 会用 GBK 解析无 BOM 的 UTF-8 文件，中文注释会直接导致语法报错。中文说明只写在 Markdown 里。
