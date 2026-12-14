# 变更记录

## 2026-11-20 16:37 已执行「方案 B」

执行者：`run-elevated.ps1`（管理员权限）

| 项 | 执行前 | 执行后 |
|---|---|---|
| RDP-Tcp\**UserAuthentication**（NLA） | 1（强制） | **0（关闭）** |
| RDP-Tcp\SecurityLayer | 2 | 2（未改） |
| RDP-Tcp\MinEncryptionLevel | 2 | 2（未改） |
| CredSSP\AllowEncryptionOracle | 2 | 2（未改，已满足） |
| TermService | Running | Running（已重启，PID 32368） |

备份：`RDP-Tcp-backup-20261120-163700.reg`（本目录，可直接双击导入回滚）
回滚：`server-restore-nla.ps1`

## 注意

- 关闭 NLA 后登录界面在身份验证之前渲染，暴露面变大；确认对端能进后，建议改用方案 A（在对端导入 `client-credssp-vulnerable.reg`）再把本机 NLA 打开。
- 排查脚本 `.ps1` 必须保持纯 ASCII：Windows PowerShell 5.1 会用 GBK 解析无 BOM 的 UTF-8 文件，中文注释会导致语法报错。
