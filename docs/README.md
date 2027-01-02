# Codex Web UI 部署文档

面向部署与运维的完整手册。只想快速跑起来的话，先看[部署仓库 README](../README.md)。

## 声明

- [法律声明](./LEGAL_NOTICE.md) —— 第三方 Codex 兼容服务与非官方声明、部署站点固定展示位置、不可移除策略与自定义邮件模板边界

## 安装与升级

- [安装指南](./install/README.md) —— 前置条件、系统准备、一键/手动安装、首个管理员、反向代理与 HTTPS（v75 官方 Images API 需 ≥64 MiB/≥300s）、防火墙、常用命令、升级概览、v76 使用记录核对
- [升级与回滚](./config/upgrade.md) —— 升级前备份、安全等待、固定版本 tag、**版本与更新检查/升级提示（v71，不自动升级）**、回滚限制（含 v76→v75 使用记录/迁移 76 索引、v75→v74 官方 Images API/远程图片标记、v74→v73 站点品牌、v73→v72 发信服务、v72→v71、v71→v70、v70→v69 Share 回滚与 v68/v67 远程上游）、可选 watchtower/cron、整目录打包迁移、从自建/命名卷部署迁移
- [CHANGELOG](../CHANGELOG.md) —— 影响部署步骤、配置项与升级操作的版本变更

## 配置

- [部署配置](./config/README.md) —— `.env` 环境变量全表（含可选 `UPDATE_CHECK_SOURCE`、`CLOUDFLARE_EMAIL_API_BASE`）、密钥生成/约束、外部 PostgreSQL、镜像 tag、`./data` 数据目录、健康与可观测、安全边界
- [管理后台配置指南](./config/admin.md) —— 首次配置顺序、21 个管理页逐项说明（含 `/admin/users` 远程上游权限/计费、`/admin/share` Share 对接、`/admin/about` 版本与更新、`/admin/email` 发信服务与 Cloudflare Email Service v73、`/admin/site` 站点信息与品牌 v74、`/admin/images` 隐藏 `gpt-image-2` 与官方新版 Codex Images API v75、`/admin/accounts` 远程账号「支持 Images API」开关/徽标 v75、`/admin/usage` 使用记录与 `/admin/request-logs` 请求日志/内容审计关联 v76）、默认值、最小上线清单与安全建议
- [Share 对接指南](./config/share.md) —— chatgpt-share-server 使用码登录、首次强制绑定邮箱+密码、套餐映射/同步、本地购买转换、未绑定导出、**结束对接/独立运行/重新接入/回滚 v69 runbook**、安全与排障
- [上游接入点指南（XYHELPER 接入点）](./config/upstream.md) —— 获取/配置 XYHELPER 接入点（`/admin/gateway`）、Codex 账号导入与健康、**远程 Codex Web UI 上游账号（v67 起；v68 用户级权限；v69 套餐计费选项；v72 文件接口开关；v75 「支持 Images API」开关/图片选择与远程上游信任校验；最多 8 跳）**、常见症状与 FAQ
- [备份与恢复](./config/backup.md) —— 必须备份的内容、脚本与手动命令、恢复演练、S3/R2、密钥与迁移
- [故障排查](./config/troubleshooting.md) —— 健康/指标/日志语义、常见错误对照（含 v76 使用记录/提示词审计/CSV 导出）、诊断命令与不要做的事

## 预览

- [界面预览](./preview/README.md) —— 登录/注册/对话与管理后台截图（含 v68/v69 远程上游账号、用户级权限与套餐计费、v70 Share 对接、v71 版本与更新页面/横幅、v72 远程账号文件接口开关/徽标、v73 Cloudflare Email Service 发信设置/错误或队列、v74 站点信息管理与登录品牌；v75 无新增界面截图，`/admin/images` 自动列出隐藏 `gpt-image-2`、`/admin/accounts` 远程账号弹窗新增「支持 Images API（/v1/images）」开关与「支持图片接口」徽标；v76 使用记录 `/admin/usage` 列表/详情/错误请求/用户排行/提示词审计带入，5 张截图已加入）
