# 升级与回滚

升级只需要拉取新镜像并重建容器，**不会覆盖 `.env`、`docker-compose.yml` 或 `./data` 数据目录**；数据库迁移由应用启动时自动执行。日常升级请用 `./deploy.sh`，不要用 `git reset --hard`、删除 `data/` 等破坏性操作。

## 1. 升级前检查

1. **备份**：`./deploy.sh --backup`，或先手动 `scripts/backup.sh`；同时确认 `.env`（尤其 `CREDENTIALS_ENCRYPTION_KEY`）已单独保存。备份/恢复说明见 [备份与恢复](./backup.md)。
2. **阅读变更**：[CHANGELOG](../../CHANGELOG.md) 与当前 GHCR tag；关注默认值、配置项、升级注意事项。
3. **确认空闲**：升级会等待进行中的生成结束（默认最长 180 秒）；低峰执行。`--force` 会中断生成。
4. **确认磁盘**：镜像、备份、`data/` 与日志需要空间；可用 `df -h`、`du -sh data backups` 检查。
5. **确认 XYHELPER 接入点可用**：本机 Codex 账号与远程链末端仅支持 XYHELPER 接入点；升级前确认接入点地址可从容器访问（若接入点有变更，按 xyhelper 官方说明操作）；详见 [上游接入点指南](./upstream.md)。
6. **如使用链式远程上游（v67 起；v68 用户级权限；v69 套餐计费选项）**：v68 起远程上游权限改为用户级（迁移 68），v69 起可设置「远程上游不使用套餐/订阅」（迁移 69）。升级顺序建议 **先升级 A 到 v69**（或 A 与 B/C 同时升级），再将 B/C 等下游升级到 **v69+** 并确认链末端接入点/账号可用；升级不会自动创建/修改远程账号或开启用户权限/计费选项，已有远程账号、加密保存的对端 API Key、验证状态、用户级权限与 「不使用套餐」设置随数据库保留。**v67→v68 升级会把旧按 Key 权限合并到所属用户**（任一 Key 曾开启→用户开启→该用户全部 Key 继承），升级后请在 B/C 的 `/admin/users` 复核“远程上游”列并关闭不需要的用户；**v68→v69 只新增「远程上游不使用套餐/订阅」默认关闭列**，不改变既有行为。**启用该计费选项需 B/C 为 v69+**；开启后 peer 请求只扣 B/C 用户钱包、不消耗套餐/订阅，钱包余额不足会 402，请先在 B/C 准备并监控钱包余额。v69 未改变 B 的 403/文案；v68 A 可识别旧 v67 B 的权限拒绝提示；若 A 仍为 v67 而 B 已升 v68+，“测试连接”对权限错误可能显示为其他错误，建议先升级 A 或同步升级 A/B/C。升级后如对端升级、改地址或撤销 Key，请按[上游接入点指南 §4](./upstream.md#4-远程-codex-web-ui-上游账号链式v67)重新测试/验证或清除错误；Key 轮换/新建无需重新开启用户权限/计费方式。
7. **如使用 Share 对接（v70，迁移 70）**：升级前备份数据库/`./data`/`.env`；记录 `/admin/share` 配置/映射/绑定/未绑定与 `CREDENTIALS_ENCRYPTION_KEY`（APIAUTH 密文依赖它）；Share 迁移只新增表/列，默认关闭，不改变既有登录/套餐；升级后再到 `/admin/share` 复核配置并启用。**若计划关停 Share，优先在升级/停机窗口按 [Share 对接指南 §8](./share.md#8-结束-share-对接retire与独立运行-runbook) 执行结束对接（可离线），不要依赖回滚 v69。**
8. **版本与更新（v71，迁移 71）**：升级前可在后台顶栏/`/admin/about`「版本与更新」记录当前版本/提交/迁移版本与检查设置；更新提示**只提示、不自动升级**，仍需按本流程 `./deploy.sh --backup`。迁移 71 仅新增更新检查设置（默认开启自动检查、每 6 小时，只访问公开 GHCR 标签）；升级不改变登录/聊天/计费/Share/远程上游；离线/内网可升级后关闭自动检查或设置 `UPDATE_CHECK_SOURCE`（仅测试/自建公开镜像源；默认官方 GHCR）。若升级前固定了 `CODEX_WEB_UI_TAG`，更新提示不会改动 tag。
9. **如使用远程上游文件/附件（v72，迁移 72）**：v72 仅新增远程账号「支持文件接口（/v1/files）」开关（默认开启；既有远程账号升级后保持开启，行为不变；**不改其他能力**，图片/联网/工具/MCP 仍默认按上游支持处理）。升级前可在 `/admin/accounts` 记录哪些远程账号实际不支持文件/需要关闭该开关；升级后按对端/端到端文件支持情况在 A 侧设置（A 需 v72+；B/C 无需为该开关升级）。迁移 72 为纯新增，**v71 镜像可在迁移 72 数据库上运行**；回滚 v71 通常无需回滚数据库。升级前照常备份；v72 不改登录/聊天/计费/Share/版本更新行为。
10. **如使用邮件/发信服务（v73，迁移 73）**：升级前记录 `/admin/email` 当前发信服务（默认 SMTP）、SMTP 配置/启用状态与模板/事件/Outbox；升级后既有发信服务仍为 **SMTP**、SMTP 配置/密码/启用状态/模板/事件/Outbox 不变。如需使用 **Cloudflare Email Service（REST）**，先准备 Cloudflare 侧：域名已 onboard、API Token 具备 `Email Sending: Edit`（只写存储）、免费套餐目标地址已验证；升级后在 `/admin/email` 切换并测试连接/发送测试邮件。迁移 73 仅新增发信服务设置列（additive）；**v72 镜像可在迁移 73 库上运行**（忽略新列、按 SMTP 发送）。**回滚 v72 前必须先在 `/admin/email` 切回 SMTP 并配置/验证 SMTP**（v72 不识别 Cloudflare 提供商）；`CLOUDFLARE_EMAIL_API_BASE` 仅测试/私有网关需要，通常不设（默认官方；非法启动失败）。v73 同时包含 v72 的更新检查启动刷新修复。
11. **如使用站点信息/品牌（v74，迁移 74）**：升级前记录 `/admin/site` 当前是否已自定义（升级前 v73 无该页）及现有邮件「发件人名称」（v74 迁移会把站点名称初始化为该值，超 60 字符截断；为空则 `Codex Web UI`）与现有邮件站点名使用；升级后既有页面品牌默认不变（`Codex Web UI`/`Codex`/内置图标/默认 favicon/无自定义页脚），无新增环境变量；如需自定义在 `/admin/site` 设置并刷新验证。迁移 74 仅新增站点信息表（additive）；**v73 镜像可在迁移 74 库上运行**（忽略站点信息；页面回退内置品牌，邮件 `{{site_name}}` 回退发件人名称）。回滚 v73 前备份数据库（品牌文本与 LOGO/Favicon 存 DB，随备份/恢复）；回滚后品牌/自定义页脚不显示、邮件站名回退发件人名称属预期；迁移 74 可保持（如手工 down 会删品牌与图片，SMTP/Cloudflare 等保留）。

12. **如使用官方新版 Codex 图片生成（v75，迁移 75）**：升级前记录 `/admin/images` 当前图片生成全局开关/单张价格（默认 `$0.05`/张）、本地 Codex 账号与 `/admin/gateway` 的 CHATPROXY 配置，以及 `/admin/accounts` 远程账号当前「支持 Images API（/v1/images）」标记（升级前 v74 无该开关与 `/v1/images/*`）。迁移 75 新增隐藏图片模型 `gpt-image-2` 的计费/隐藏种子，以及远程账号「支持 Images API」标记（默认关闭；additive；无新表/无新 env/无新页面）。升级后 `/admin/images` 自动出现 `gpt-image-2` 策略（`/v1/models` 隐藏、聊天不可选）；图片上游按标记选择：**有任一远程账号标记时只走已标记远程账号（需已验证/可调度、对端实现 Images API 并通过应用的远程上游信任校验；无可用 503、不回退本地）**；无标记时走本地 Codex 账号 + CHATPROXY（无本地账号/CHATPROXY → 503）。**若使用远程图片**：先确认受支持的远程上游对端已部署/升级到支持 Images API 与远程上游信任校验的版本 → 再部署本应用 v75 → 最后打开远程账号的「支持 Images API」开关；用测试账号/小请求分别验证文本与图片路径；接入点验证只测 Responses，不验证图片可用性；切换开关不重置验证；修改地址/API Key 仍重置验证。官方客户端需配置 `base_url`、用户 API Key 与 actor 头（`x-openai-actor-authorization`）并开启 `image_generation` 功能。**回滚 v74 后 `/v1/images/*` 消失，官方新版客户端图片调用 404，但文本/网页聊天/原始 `/v1/responses` 图片生成与远程 Responses 链仍正常**；**回滚远程上游对端前先取消全部远程图片标记（或回滚本应用）**，否则已标记远程不可用会 503 且不回退本地；迁移 75 可保持向前（v74 忽略远程图片标记，隐藏 `gpt-image-2` 不出现在 v74 `/v1/models`）；如手工迁移 75 Down 会删除远程图片标记与隐藏模型/价格种子（管理员改过其价格/策略需评估），不影响账号/CHATPROXY/文本；生产反代需允许 ≥64 MiB 请求体与 ≥300 秒超时；真实官方客户端/账号及受支持的远程上游对端联调以发布记录为准。

13. **如使用使用记录/请求日志排查（v76，迁移 76）**：升级前记录 `/admin/request-logs` 的采集开关与保留天数（默认开启、30 天）、是否有依赖请求日志的排查/导出流程；升级前 v75 无 `/admin/usage`。迁移 76 **仅新增查询索引**（无新表/字段/数据回填/env/权限），既有用量/请求日志/计费数据不变、无需额外 SQL；升级后打开 `/admin/usage` 核对使用记录/错误请求/用户排行/详情/CSV/提示词审计跳转（`/admin/request-logs` 保留不变）；用量记录不自动清理，请求日志按现有保留期；**回滚 v75 后 `/admin/usage` 页面/新接口消失、导航恢复 20 页，但请求日志/用量/计费数据不变；迁移 76 索引可保留（仅性能）或手工 Down 删除（不丢数据），通常无需回滚数据库/恢复备份**；预览截图 5 张已加入（测试环境 E2E）；E2E spec 38 5/5（legacy + strict）；完整回归/真实生产 smoke 以发布记录为准。

14. **如使用 Responses Lite/网页聊天本地工具（v77，无迁移）**：升级前备份并确认 `/admin/gateway` 的接入点/CHATPROXY 支持 Responses Lite 与 Codex 搜索/Images 端点（自建接入点时先升级接入点）；升级后确认 `/admin/about`（schema 76）、官方 Lite 客户端与网页聊天文本/图片/搜索、图片保存/计费、搜索来源与 `web_search_requests`；v76 无 `/v1/alpha/search`、网页聊天恢复 hosted 工具、独立搜索不可用，图片/搜索历史与用量数据不变，无迁移、无需还原数据库，回滚应用无需回滚已升级的接入点。
15. **如使用远程账号联网搜索（v78，迁移 77）**：升级前备份，并记录 `/admin/accounts` 各远程账号是否已通过验证、`remote_models` 与现有搜索配置；迁移 77 仅新增远程账号「支持联网搜索」开关（默认关闭；既有账号升级后保持关闭，行为不变；无新 env/管理页面）。如需把搜索交给远程账号承担，**先确认/升级远程上游对端到支持搜索并通过应用的远程上游信任校验的版本**，再部署本应用 v78，最后在 `/admin/accounts` 开启开关；升级后确认 `/admin/about`（schema 77）、远程账号开关/徽标，并用临时用户验证 `/v1/alpha/search` 与网页聊天 `web.run`（本应用只写请求日志、不写 usage；远程对端可能按其规则计费）。回滚 v77 时迁移可保持向前（v77 忽略该列）；关闭开关即可恢复本地搜索路径。

## 2. 标准升级

```bash
cd codex-web-ui
./deploy.sh --backup
```

`deploy.sh` 顺序：

1. 检查/补齐 `.env`（保留真实密钥；检测到已有 `data/` 数据目录但 `.env` 缺失或密钥为空/占位时会拒绝启动）；
2. 若指定 `--backup`：执行 `scripts/backup.sh`（失败则中止）；
3. 拉取 `CODEX_WEB_UI_TAG` 对应镜像（默认 `latest`；外部数据库只拉 app）；
4. 准备 `./data` 目录并修正 `data/objects` 属主（`10001:101`）；
5. 等待进行中的生成结束（查询 `messages` 中 `role='assistant' AND status='streaming'`；全新安装/外部库/`--force` 跳过或提示）；
6. `docker compose up -d --remove-orphans`（外部库 `--no-deps app`）；
7. 轮询 `http://<127.0.0.1 或 APP_BIND_IP>:APP_PORT/healthz`（最长 120 秒）；失败则打印 app 日志并退出非 0；
8. 清理悬空镜像并打印状态。

常用选项：

```bash
./deploy.sh                       # 升级（不预备份；推荐至少手动备份）
./deploy.sh --backup              # 升级前备份 DB + ./data/objects
./deploy.sh --wait-seconds 300    # 等待生成结束最长 300 秒
./deploy.sh --force               # 不等待，直接重建（会中断进行中的生成）
./deploy.sh --no-pull             # 不拉镜像（调试/离线）
./deploy.sh --help
```

升级后检查：

```bash
docker compose ps
curl -fsS http://127.0.0.1:8002/healthz
docker compose logs --tail=100 app
```

并在管理后台验证登录、用户/额度、Codex 账号、XYHELPER 接入点（发起真实聊天确认可用）以及关键业务（对话、附件、支付/邮件如启用）。如使用远程 Codex Web UI 上游账号（v69）：确认各跳远程账号仍为「已验证」；在 B/C 的 `/admin/users` 复核“远程上游”列（v67→v68 合并后的用户权限）与 v69「远程上游不使用套餐/订阅」设置、钱包/套餐余额；纯远程/远程优先时 A 的 `/admin/gateway` 可保持未配置，但链末端必须连接 XYHELPER 接入点；必要时自下而上重新测试/验证；Key 轮换无需重开用户权限/计费方式。

如使用 **Share 对接（v70）**：确认 `/admin/share` 配置/阶段（运行中/已结束）、Share 地址/APIAUTH 已配置（不回显）、套餐映射、最近同步状态/错误、已绑定/未绑定/Share 管理/本地管理；抽样已绑定用户邮箱+密码/Share 使用码登录与套餐到期；如升级前已结束对接或计划关停，确认结束摘要/已迁移账号与原 Share 同步套餐已本地化保留；Share 不可达时登录失败但邮箱+密码/本地功能应正常。

**v71 版本与更新**：打开顶栏版本链接或 `/admin/about`「版本与更新」，确认当前版本/提交/构建时间与升级镜像一致、数据库迁移版本=**76**（预期 76，无迁移落后警告）、更新状态与最近检查；需要时点「立即检查」；离线/内网可在页面关闭自动检查；若看到旧缓存/未更新，刷新或点「立即检查」（比较基于当前二进制实时计算）。**更新横幅不是升级完成标志**：升级后应以顶栏/`/admin/about` 的当前版本、提交、构建时间和迁移 71 为准。

**从 v70 升级注意**：迁移 71 只新增更新检查设置，既有用户/订阅/Share/远程上游/钱包等不变；升级后自动检查默认开启（首次启动后异步执行，失败只记录安全警告、不阻塞）。若 `AUTO_MIGRATE=false`，迁移 71 需自行执行；版本页会提示迁移落后。

**v72 远程文件接口开关**：打开 `/admin/accounts` 确认远程账号列表/编辑弹窗中的「支持文件接口（/v1/files）」开关与列表徽标符合预期（既有远程账号默认仍开启、无「不支持文件接口」徽标）；按对端实际文件支持情况关闭相应账号后，确认普通聊天正常、带附件请求有本机 Codex 或其他支持文件接口的远程账号兜底；已上传文件所属账号被关闭时原生 pinned 报错不切号、聊天附件按故障切换重传，重新开启后原文件映射可继续使用；确认修改开关未重置验证。**从 v71 升级注意**：迁移 72 只新增该开关（默认开启），既有远程账号/验证/文件映射/聊天/附件行为不变；迁移 72 为纯新增，v71 镜像可在迁移 72 库上运行。

**v73 Cloudflare Email Service 发信**：打开 `/admin/email`「发信服务」确认服务提供商仍为 **SMTP**、既有 SMTP 配置/密码/启用状态/模板/事件/队列不变；如启用 Cloudflare Email Service（REST）：填写 Account ID 与只写 API Token（Email Sending: Edit）、发件人/Reply-To，先「测试连接」（仅校验 Token）再「发送测试邮件」（真实发信）→ 确认 Outbox 记录/安全错误/重试行为 → 再启用注册/验证码登录；免费套餐需先验证目标地址、域名需 onboard；SMTP 替代路径可继续使用 `smtp.mx.cloudflare.net:465/tls/api_token/API Token`。迁移 73 仅新增设置列，既有 SMTP 数据保留；v72 镜像可在迁移 73 库上运行（忽略新列）；回滚 v72 前先切回 SMTP。**v73 含更新检查启动刷新修复**：升级后 `/admin/about` 应能自动刷新最新镜像缓存（如仍显示旧 latest，点「立即检查」或重启应用确认）。

**v76 管理员使用记录**：打开 `/admin/usage` 确认导航出现「使用记录」（管理页 21；`/admin/request-logs` 保留）、3 个 Tab（使用记录/错误请求/用户排行）、统计卡/趋势与分布图、筛选/排序/分页、详情、CSV 导出与 chat/responses 详情「查看提示词审计」跳转（内容审计页带入 `user_id/model/start_at/end_at` 并显示带入提示/清除；±120 秒时间窗，非精确请求 ID）；核对无请求日志的用量记录仍显示 Tokens/费用/图片数但请求元数据不可用、API Key 仅来自请求日志、错误请求独立且受请求日志保留期限制、导出上限 50,000 行且不含正文/Key/Header；`/admin/request-logs` 页面/设置/数据不变；迁移 76 仅索引、无需数据回填；回滚 v75 后页面/接口消失、数据不变、索引可保留或 down 删除。**v75 官方新版 Codex 图片生成**：打开 `/admin/images` 确认自动出现隐藏图片模型 `gpt-image-2`（策略按用户 > 模型 > 全局 > 系统默认；`/v1/models` 不展示、聊天不可选）；打开 `/admin/accounts` 确认远程账号「支持 Images API（/v1/images）」开关默认关闭、开启后显示「支持图片接口」徽标；验证/查看图片上游选择：**无远程标记 → 本地 Codex 账号 + `/admin/gateway` 的 CHATPROXY**（无本地账号/CHATPROXY 时 `/v1/images/*` 返回 503 `当前没有可用的本地 Codex 图片上游`，属预期）；**有任一远程账号标记 → 只走已标记远程账号**（需已验证/可调度、对端已部署/升级到支持 Images API 与远程上游信任校验的版本；已标记不可用 → 503 `当前没有可用的远程图片上游`，不回退本地；信任校验未通过 → 502 `图片上游响应校验失败`；取消全部标记恢复本地）；若使用远程图片，按“先受支持的远程上游对端 → 再本应用 v75 → 最后标记账号”的顺序部署，并用测试账号/小请求分别验证文本（`/responses`/聊天）与图片（`/v1/images/*`）路径；接入点验证只测 Responses，不验证图片可用性；切换开关不重置验证（改地址/API Key 仍重置）。官方客户端配置 `base_url`（建议带 `/v1`）、用户 API Key、actor 头（`x-openai-actor-authorization`）并开启 `image_generation` 功能后，先用小请求验证生成/编辑：确认请求打到 `/v1/images/generations|edits`（或根别名）、图片由客户端本地保存、应用不保存图片/不展示历史、日志无 prompt/base64（仅安全元数据）、按张计费/0 张结算 0/失败/信任校验未通过释放、远程路径计费归属所选远程账号、`/v1/responses` 本地 `image_gen` 只按文本计费；既有网页聊天/原始 `/v1/responses` 图片、文本、远程 Responses 链不受影响；反代需 ≥64 MiB/≥300 秒（否则反代 413/504）；迁移 75；真实官方客户端/账号及受支持的远程上游对端联调以发布记录为准；回滚 v74 注意 `/v1/images/*` 404，回滚远程上游对端前先取消全部远程图片标记。**v74 站点信息与品牌**：打开 `/admin/site` 确认默认站点名称（新装 `Codex Web UI`；从 v73 升级时优先继承现有邮件发件人名称，超过 60 字符截断）与短名称 `Codex`、无自定义 LOGO、Favicon 默认、空页脚；既有 SMTP/Cloudflare 邮件设置/模板/队列不变。可选配置站点名称/短名/描述、LOGO/深色 LOGO（PNG/JPEG/WebP ≤1 MiB）、Favicon（PNG/ICO ≤256 KiB）、页脚文本/最多 5 条链接；保存/上传后检查登录/注册页、公开分享、聊天侧栏、管理后台、浏览器标题/favicon/页脚与 `/api/public/site`；其他已打开标签页需刷新；LOGO 更新后如仍显示旧图，强制刷新/清浏览器缓存（资源 URL 按 revision 缓存破坏）。**邮件 `{{site_name}}`**：现在优先取站点名称→邮件发件人名称→`Codex Web UI`；发件人显示名仍取邮件「发件人名称」；升级后如改了站点名称，测试发送/预览/通知/Share 模板应使用新站名。迁移 74 仅新增站点信息，既有邮件/注册/套餐/聊天不受影响；**v73 镜像可在迁移 74 库上运行**（忽略站点信息、页面回退内置品牌、邮件站名回退发件人名称）；回滚 v73 前备份数据库（品牌资产存 DB）；`/admin/about` 应显示 schema 74/74。

**v77 Responses Lite 与网页聊天本地工具**：打开 `/admin/about` 确认版本与 schema 76；用官方 Lite 客户端与网页聊天分别验证文本、图片生成/编辑与联网搜索；确认图片保存到聊天历史、按张计费（`gpt-image-2`/usage 图片数/费用）正常；确认联网搜索来源可见、下一轮 Responses usage 的 `web_search_requests` 计数正常；`POST /v1/alpha/search` 成功返回时只写请求日志、不写 usage、不扣费；若接入点为旧版导致 Lite/搜索/图片端点不可用，请先升级接入点（不会静默降级）；回滚 v76 后独立搜索不可用、网页聊天恢复 hosted 工具，数据不变。
**v78 远程账号联网搜索**：打开 `/admin/about` 确认版本与 schema 77；在 `/admin/accounts` 远程账号弹窗/列表确认「支持联网搜索（/v1/alpha/search）」开关与「支持搜索」徽标（默认关闭）；仅对支持搜索并通过远程上游信任校验的远程账号开启；确认本地 Codex 与已开启远程账号共同参与搜索、未开启远程不参与、远程响应信任校验失败/未实现搜索只轮换候选不标账号异常；用临时用户验证 `/v1/alpha/search` 成功只写请求日志、不写 usage，网页聊天 `web.run` 来源写入消息且 `web_search_requests` 计数正常；远程对端费用按对端规则核对。

## 3. 版本与更新检查（v71）

v71 起管理后台可以查看**当前运行版本/数据库迁移版本**，并检查公开 GHCR 上的官方最新镜像；**只提示、不下载镜像、不重启、不自动升级**。升级仍按本文 §2/§4 手动执行。

### 3.1 查看版本与更新

- 入口：任意管理页顶栏版本链接（如 `v20261227-xxxxxxx`，开发构建显示 `dev`）或左侧导航「版本」→ **`/admin/about`「版本与更新」**；有可用更新时导航显示提示点，所有管理页显示更新横幅（「发现新版本 `<最新版本>`（当前 `<当前版本>`）」+「查看更新」+「忽略此版本」）。
- **当前版本**：镜像版本 tag、Git 提交、构建时间、数据库迁移版本与预期迁移版本（当前 76）；迁移版本落后时显示警告（`AUTO_MIGRATE=false`/迁移失败），本页不自动执行迁移；`dev`/缺少构建元数据标记「开发构建」。
- **更新状态**：已是最新 / 有可用更新 / 无法比较 / 尚未检查 / 检查失败 / 已忽略此版本；显示最新版本/发布时间/镜像 digest、最近检查时间、检查源（`ghcr.io/xyhelper/codex-web-ui:latest`）与本地化错误码（检查超时/网络错误/上游返回异常状态/上游响应异常/更新源无效）/安全错误；操作：**立即检查**、**忽略此版本** / **取消忽略**、刷新；页面每 5 分钟刷新状态，也可手动检查。
- **比较规则**：提交或版本相同→已是最新；最新镜像 `created` 晚于当前构建时间→有可用更新；`dev`/缺少构建元数据、自定义/领先构建、最新镜像缺标签→无法比较（不提示更新）；同提交重建不误报。检查失败时保留上次成功的最新信息但暂不弹横幅（避免旧数据催升级），下次成功检查恢复。
- **忽略**：忽略状态保存在服务端（所有管理员/浏览器一致）；只忽略该最新版本，出现更新版本会重新提示；`/admin/about` 可取消忽略。忽略仅隐藏提示，不改变升级流程。
- **升级入口**：页面提供 `./deploy.sh --backup` 与本仓库升级/CHANGELOG 链接；**没有**自动升级/下载/重启按钮，也不会修改 `CODEX_WEB_UI_TAG`。

### 3.2 自动检查、隐私与离线

- **默认行为**：「启用自动检查」默认开启、「检查间隔（小时）」默认 **6 小时**（可在 `/admin/about` 关闭或改为 1–168 小时）；关闭后后台不再自动访问 GHCR，**手动「立即检查」仍可用**；后台/手动检查共享单次进行中请求，启动后首次检查异步执行、不阻塞启动。
- **访问范围**：仅服务端匿名读取 `ghcr.io/xyhelper/codex-web-ui:latest` 的 OCI 标签与 digest（不使用 GitHub Releases，主仓库私有；token/manifest/config 元数据；总超时约 10 秒；不拉取镜像层、不下载镜像）；不访问其他站点、不发送站点 URL/用户/会话/数据、无遥测；仅管理员可见；错误只记录安全摘要（超时/网络/HTTP 状态/响应异常等），不记录令牌/请求头/响应体；`/api/admin/system/version*` 仅管理员会话或 `X-Admin-Key`，不新增公开 API。出站遵循 `HTTPS_PROXY` 等标准 Go 代理环境变量。
- **离线/内网**：可关闭自动检查（升级后首次失败只记录安全警告，不影响登录/聊天/管理/计费）；或指向内网公开的 GHCR 兼容镜像源（见 3.3）。更新检查失败不影响核心功能、不阻塞升级。
- **失败/边界**：检查失败时 HTTP 仍返回 200（页面显示「检查失败」+ 本地化错误码/安全摘要，保留上次最新信息；仅鉴权/校验/DB 错误非 2xx）；`uncomparable` 属正常（开发/自定义/领先构建不误报）；详见[故障排查](./troubleshooting.md#314-版本与更新v71)。

### 3.3 自定义更新源 `UPDATE_CHECK_SOURCE`（可选 bootstrap）

默认源为 `https://ghcr.io/xyhelper/codex-web-ui`（官方公开 GHCR）。仅测试/自建公开镜像源时在 `.env` 设置：

```bash
# 留空/不设置 = 官方源；示例仅用于测试或自建公开镜像源
UPDATE_CHECK_SOURCE=https://ghcr.example.com/owner/codex-web-ui
```

- 格式：`http(s)://host[:port]/<owner>/<repo>`；除 loopback（`localhost`/`127.0.0.1`/`::1`）外**必须 HTTPS**；不可含用户名/密码、查询参数、片段；非法值会导致**应用启动失败**。
- **不支持需要认证的私有 registry**（只做匿名读取）；镜像源需支持匿名 token、`/v2/<repo>/manifests/latest` 与 `/v2/<repo>/blobs/<digest>`（GHCR 兼容）。自建源请确保为公开/匿名可读，或关闭自动检查/忽略提示。
- 这是**运维 bootstrap 环境变量**（写入 `.env`，`.env.example` 有注释）；管理后台不提供 URL 输入、不可在页面修改；修改后执行 `./deploy.sh` 或 `docker compose up -d app` 重建应用容器生效（保留数据与密钥）。
- 更新源展示只显示 `host/repo:latest`，不返回/记录凭据；后台/接口不会返回源 URL 以外的敏感信息。

### 3.4 从「发现新版本」到升级（手动）

1. 在 `/admin/about` 确认当前版本/提交/构建时间与迁移版本（77），点「立即检查」核对最新版本；如需可先「忽略此版本」。
2. 按本文 §2 在低峰执行 `./deploy.sh --backup`（或固定 `CODEX_WEB_UI_TAG` 做受控升级，见 §4）；更新提示不会自动执行任何步骤。
3. 升级后刷新/点「立即检查」核对顶栏版本、提交、构建时间与迁移版本 77；页面/横幅随后反映新状态；离线环境可关闭自动检查。
4. 如升级后仍显示旧版本：确认镜像 tag/容器已重建（`docker compose images app`）、浏览器刷新/等待最多 5 分钟或手动检查；比较基于当前运行二进制实时计算，不会因旧缓存误报；必要时查看 `/admin/about` 检查错误与 `docker compose logs app`。

## 4. 固定版本与回滚

### 固定版本（推荐用于生产）

在 `.env` 中把 `CODEX_WEB_UI_TAG` 固定为具体 GHCR 版本 tag（例如 `v20261226-c93880a`），确认稳定后再升级到下一个版本：

```bash
# 查看当前运行镜像（部署目录执行）
docker compose images app

# 编辑 .env 固定版本后升级
CODEX_WEB_UI_TAG=v20261226-c93880a
./deploy.sh --backup
```

- GHCR 包页面或 `docker pull ghcr.io/xyhelper/codex-web-ui:<tag>` 可查看可用版本；`latest` 跟随最新发布。
- `./deploy.sh` 只清理悬空镜像，带 tag 的旧版本仍可从 GHCR 拉取；回滚时把 `CODEX_WEB_UI_TAG` 改回旧 tag 再 `./deploy.sh`。

### 回滚镜像

```bash
# 1) 如升级前已备份，先确认备份与加密密钥可用
# 2) 将 .env 的 CODEX_WEB_UI_TAG 改为旧版本 tag，重建应用
./deploy.sh
```

**重要限制**：

- 数据库迁移**只向前执行**，没有自动降级；新版本可能已修改表结构/数据。仅回滚镜像不一定安全，尤其是跨迁移版本回滚。
- 若新版本与旧版本数据库不兼容，使用升级前备份恢复：`scripts/restore.sh --backup backups/<升级前时间戳> --apply --yes`（会覆盖当前 DB 与 `./data/objects`；先确认已备份当前状态）；或者使用升级前整目录归档恢复。
- 回滚前先看 CHANGELOG/迁移说明，或在测试环境验证；不要在业务高峰执行。
- **远程上游账号、v68 用户级权限与 v69 计费选项**：远程 Codex Web UI 上游账号是 v67 新增能力，旧镜像（< v67）无法识别/使用；v68 起权限改为用户级（迁移 68）；v69 起新增「远程上游不使用套餐/订阅」（迁移 69，仅新增用户列）。回滚到 **v68** 时，迁移 69 down 会移除该计费设置（**设置丢失**），远程账号、用户级权限与验证状态保留；peer 请求恢复按套餐/订阅（若有效）或钱包；已发生费用不重算/不退还。回滚到 **v67** 时，再执行迁移 68 down 会把用户级权限写回该用户现有各 Key（用户开启时这些 Key 全部置 true；无 Key 的用户该标记不保留），远程账号与验证状态保留；回滚后 v67 新建 Key 默认无远程上游权限，需按 Key 重新开启。回滚到 **< v67** 仍会通过迁移 67 down 删除远程账号。回滚前先备份，优先使用升级前备份恢复；回滚后请确认远程账号、对端权限/计费状态、钱包/套餐余额，必要时重新配置/验证（回滚限制见下方）。
- **v78 远程账号联网搜索（迁移 77）**：迁移 77 仅新增远程账号「支持联网搜索」开关（默认关闭）；v77 镜像可在迁移 77 的数据库上运行（v77 忽略该列），回滚 v77 通常只需关闭远程账号搜索开关（或回滚应用）即可恢复本地搜索路径；账号/历史/usage 与远程验证状态不变；无需回滚数据库（按常规保留升级前备份）；如手工执行迁移 77 down 会丢失开关值（不影响账号数据）。
- **v77 Responses Lite 与网页聊天本地工具（无迁移）**：v77 无数据库迁移（schema 76），v76 镜像可直接在 v77 数据库上运行；回滚 v76 后 `POST /v1/alpha/search` 消失、`/v1/models` 的 `use_responses_lite=false`，网页聊天恢复 hosted 工具（`image_generation`/`web_search`），独立搜索不可用；图片/搜索历史、`web_search` 数据、usage 与请求日志不变；无需还原数据库（按常规保留升级前备份）；已升级的接入点向前兼容旧应用，回滚应用无需回滚接入点；若接入点不支持 Lite 导致功能失败，先升级接入点而不是回滚应用。
- **v76 管理员使用记录（迁移 76）**：迁移 76 **仅新增查询索引**（无新表/字段/数据/回填/env/权限；既有用量/请求日志/计费数据不变）。**v75 镜像没有 `/admin/usage` 页面/新接口**：回滚 v75 后导航恢复 20 页，使用记录/错误请求/用户排行/CSV 导出/提示词审计跳转不可用，但 `/admin/request-logs` 请求日志与用量/计费数据完整保留；迁移 76 索引可保持向前（仅性能优化，v75 忽略）或手工执行迁移 76 Down 删除索引（不丢数据）；通常无需回滚数据库/恢复备份；再升级 v76 自动重建索引；不改请求日志页面/设置/保留期；预览截图 5 张已加入（测试环境 E2E）；E2E spec 38 5/5（legacy + strict）；完整回归/真实生产 smoke 以发布记录为准。
- **v75 官方新版 Codex 图片生成（迁移 75）**：迁移 75 新增隐藏图片模型 `gpt-image-2` 的计费/隐藏种子，以及远程账号「支持 Images API（/v1/images）」标记（默认关闭；无新表/无新 env/无新页面；既有文本、远程 Web UI Responses 链、网页聊天/原始 `/v1/responses` 图片生成不变）。**v74 镜像没有 `/v1/images/*`**：回滚 v74 后官方新版客户端图片调用 404，文本、旧图片生成与远程 Responses 链仍工作；v74 忽略远程图片标记，隐藏 `gpt-image-2` 不出现在 v74 `/v1/models`；迁移 75 可保持向前；如手工执行迁移 75 Down，会删除远程图片标记与隐藏模型/价格种子（管理员若改过其价格/策略需评估），不影响账号/CHATPROXY/文本；回滚无需恢复图片（Images API 不保存图片）；再升级 v75 无需重新迁移；若未执行 Down，远程图片标记保留（按需重新确认/取消），若执行 Down 则需重新开启远程图片标记并验证；**回滚受支持的远程上游对端前，先在 `/admin/accounts` 取消全部远程账号的「支持 Images API」开关（或回滚本应用）**，否则已标记远程不可用会 503 且不回退本地；真实官方客户端/账号及受支持的远程上游对端联调以发布记录为准。
- **v74 站点信息与品牌（迁移 74）**：迁移 74 仅新增站点信息（站点名称/短名称/描述/页脚文本与链接/LOGO/深色 LOGO/Favicon），并将站点名称初始化为现有邮件发件人名称（为空则 `Codex Web UI`，超 60 字符截断）；既有页面默认品牌、邮件/注册/套餐/聊天等不变。**v73 镜像可在迁移 74 的数据库上运行**（v73 忽略站点信息）：页面回退内置 `Codex Web UI`/`Codex`/内置图标/默认 favicon、无自定义页脚；**邮件 `{{site_name}}` 回退发件人名称/`Codex Web UI`**（升级后改过站点名会“变回”发件人名称）；SMTP/Cloudflare/注册等配置保留。回滚通常**无需回滚数据库**（迁移保持向前；如确需清理由维护者手工执行迁移 74 Down，会删除品牌文本与 LOGO/Favicon 图片；SMTP/Cloudflare 等保留）；品牌资产存 DB，回滚前备份数据库；未执行 Down 时再升级 v74 会恢复原品牌（revision/URL 生效）；执行 Down 或从升级前备份恢复则品牌需重配。
- **v73 Cloudflare Email Service 发信（迁移 73）**：迁移 73 仅新增发信服务设置（服务提供商/Cloudflare Account ID/Token 密文，SMTP 配置与既有行默认 SMTP 不变）。**v72 镜像可在迁移 73 的数据库上运行**（v72 忽略新列、按 SMTP 字段发送）。**回滚到 v72 前务必先在 `/admin/email` 切回 SMTP 并配置/验证 SMTP**（否则 v72 会忽略 Cloudflare 提供商、按可能未配置的 SMTP 字段发送导致邮件不可用）；回滚通常**无需回滚数据库**（迁移保持向前；如确需清理由维护者手工执行迁移 73 Down，会删除 Cloudflare 配置（服务提供商/Account ID/Token），SMTP 配置保留）；使用升级前备份恢复会同时还原。已入队待发送/重试中的 Outbox 行回滚后需按 SMTP 配置人工重试/处理；如再升级 v73 需重新配置 Cloudflare（若执行了 Down）。v73 含更新检查启动刷新修复；回滚旧 v72 镜像后若版本页仍显示旧 latest，可手动「立即检查」/重启。
- **v72 远程文件接口开关（迁移 72）**：迁移 72 仅新增远程账号「支持文件接口」开关（默认开启）。**v71 镜像可在迁移 72 的数据库上运行**（v71 不读取该设置），回滚到 **v71** 通常**无需回滚数据库**（迁移保持向前；如确需清理由维护者手工执行迁移 72 Down，非必需；使用升级前备份恢复会同时还原）；回滚后所有远程账号按 v71 行为均支持文件接口，开关/「不支持文件接口」徽标消失，属预期；未执行迁移 72 Down 时已关闭的开关值仍保留在库中（再升级 v72 会恢复生效），执行了 Down 或使用升级前备份恢复则会丢失、需重新设置。回滚前先备份。
- **v71 版本与更新（迁移 71）**：迁移 71 仅新增更新检查设置（自动检查/间隔/忽略版本/上次检查与最新版本缓存），v70 不读取该表。回滚到 **v70** 镜像通常**无需回滚数据库**（迁移保持向前；如确需清理由维护者手工执行迁移 71 Down，非必需；使用升级前备份恢复会同时还原）；回滚后 `/admin/about` 与更新横幅消失、更新检查设置被忽略，属预期；本地账号/订阅/Share/远程上游/钱包等不受影响。回滚前先备份，升级前固定 tag 的按 §4 切回旧 tag。
- **v70 Share 对接（迁移 70）**：v70 新增 Share 配置/绑定/票据/验证码与账号来源、Share 同步订阅标记。回滚到 **v69** 时，迁移 70 down 会：把 Share 同步订阅转为本地管理员订阅（保留到期/窗口/用量）、删除 Share 表与账号来源/同步标记列；本地账号/密码/本地套餐保留；Share 配置/APIAUTH/绑定关系/票据/来源标记**丢失**，v69 不识别 Share 登录/绑定/同步；回滚后再升级 v70 需重新配置且绑定关系不恢复（同邮箱再绑定会冲突）。**优先用「结束 Share 对接」而非回滚**（结束对接保留绑定/已迁移账号列表、可重新接入；改 Share 地址重置则删除旧绑定；详见 [Share 对接指南](./share.md)）。
- 回滚后再次确认：`/healthz`、管理员登录、账号解密、XYHELPER 接入点真实聊天、附件、支付/邮件；如使用远程上游，确认各跳远程账号验证、用户权限/计费方式、钱包/套餐余额与真实聊天正常；如从 v70 回滚，确认原 Share 账号可用邮箱+密码登录、原 Share 同步套餐已变成本地管理员订阅（到期/用量保留）、Share 登录/管理页消失；如从 v71 回滚，确认管理页/登录/聊天/计费正常、版本与更新页和横幅消失（属预期），更新检查设置表不被 v70 使用；如从 v72 回滚，确认远程账号/验证/文件映射/附件正常（v71 均按支持文件处理）、列表无文件接口开关/「不支持文件接口」徽标，属预期；如从 v73 回滚，确认已切回 SMTP、邮件可正常发送/接收、Outbox 可人工重试，Cloudflare 配置消失（或按备份恢复）；如从 v74 回滚，确认页面回退内置品牌、无自定义 LOGO/Favicon/页脚、邮件 `{{site_name}}` 回退发件人名称，品牌设置仍在 DB（未 down 时再升级 v74 可恢复），属预期；如从 v75 回滚，确认 `/v1/images/*` 返回 404、官方新版生图不可用，但文本/网页聊天/原始 `/v1/responses` 图片仍正常，`/admin/images` 的 `gpt-image-2` 不再用于 Images API，属预期。

## 5. 数据库迁移

- 镜像启动时自动执行 goose 迁移（`AUTO_MIGRATE=true`，保持默认）；当前镜像 **v78** 对应迁移版本 **77**（v67 新增远程 Codex Web UI 上游账号；v68 将远程上游权限改为用户级并迁移旧按 Key 权限；v69 新增用户级「远程上游不使用套餐/订阅」；v70 新增 Share 对接表/列；v71 新增更新检查设置；v72 新增远程账号「支持文件接口」开关；v73 新增 Cloudflare Email Service 发信设置；v74 新增站点信息/品牌设置；v75 新增隐藏图片模型 `gpt-image-2` 的计费/隐藏种子与远程账号「支持 Images API」标记；v76 仅新增使用记录查询索引；v77 Responses Lite/网页聊天本地工具无迁移（schema 仍 76）；v78 迁移 77 新增远程账号「支持联网搜索」开关；无新增环境变量，仅可选 bootstrap `UPDATE_CHECK_SOURCE` 与 `CLOUDFLARE_EMAIL_API_BASE`）。
- 迁移在应用启动阶段执行，失败会导致 app 容器重启循环；查看 `docker compose logs app`/`postgres`。常见原因：数据库凭据不对、`data/postgres` 与 `.env` 不匹配、磁盘满、数据库不可达、迁移被手动改坏。
- 恢复迁移失败：**不要**删除 `data/`；先修数据库连接/磁盘；必要时用升级前备份恢复；必要时保留现场（`docker compose logs app > app.log`）。
- 生产不建议关闭 `AUTO_MIGRATE`；如确需手工控制，需自行执行迁移并在维护窗口验证，风险自负。
- 查看当前迁移版本：

```bash
docker compose exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tAc "SELECT max(version_id) FROM goose_db_version"'
```

- 迁移前请先备份；升级后不要删除 `data/` 或 `data/postgres` 目录。

## 6. 自动更新（可选，不推荐生产）

本仓库**默认不启用**自动更新（watchtower）；v71「版本与更新检查」只提示、**不会**自动升级，与本节自动更新无关。升级推荐手动 `./deploy.sh --backup` 或用宿主机 cron：

```cron
# 每天 04:00 升级并备份（示例；生产请确认低峰与告警）
0 4 * * * cd /opt/codex-web-ui && ./deploy.sh --backup >>/var/log/codex-web-ui-deploy.log 2>&1
```

如确需 watchtower，可在 `.env` 设置 `COMPOSE_PROFILES=watchtower` 后执行 `./deploy.sh`：

- 仅更新带 `com.centurylinklabs.watchtower.scope=codex-web-ui` 标签的 `app` 服务（不会更新 postgres），每小时轮询 `latest`。
- **风险**：不会等待进行中的生成结束、不会自动备份、可能中断用户对话并直接触发数据库迁移；与固定 `CODEX_WEB_UI_TAG` 的受控升级不兼容（watchtower 只拉 `latest`）。
- 关闭：`.env` 清空 `COMPOSE_PROFILES`，执行 `docker compose --profile watchtower rm -sf watchtower`，再 `./deploy.sh`。

## 整目录迁移

本部署**不使用 Docker 命名卷**，数据（`./data/postgres`、`./data/objects`）、配置（`.env`）与备份（`backups/`）都在部署目录内；停止服务后可直接打包整个目录搬到新主机或新路径，无需逐项导入导出。

### 步骤

```bash
# 旧主机（部署目录示例：/opt/codex-web-ui）
cd /opt/codex-web-ui

# 1) 停止 app + postgres（只移除容器/网络；./data 保留在目录中）
docker compose down

# 2) 以 root 打包整个部署目录（保留 data/postgres 与 data/objects 的属主）
#    归档包含 .env（密钥）与业务数据，请妥善保管
tar -czpf /root/codex-web-ui-$(date -u +%Y%m%d-%H%M%S).tgz -C /opt codex-web-ui

# 3) 复制到新主机（scp/rsync 均可），在新主机解包；建议解包到同一路径
tar -xzpf codex-web-ui-*.tgz -C /opt
cd /opt/codex-web-ui

# 4) 直接启动（使用原 .env 与 ./data；自动迁移到当前镜像版本）
./deploy.sh --no-pull     # 若新主机还没有镜像，去掉 --no-pull 让脚本拉取
```

### 注意

- **迁移前先停服务**：运行中打包 `data/postgres` 可能得到不一致的数据库副本；`docker compose down` 即可（`./data` 不会被删除）。
- **属主/权限**：`data/postgres` 属主为 Postgres 用户（当前镜像如 `70:0`），`data/objects` 为 `10001:101`；请用 **root** 执行 `tar -czpf` / `tar -xzpf` 以保留属主。若用非 root 打包导致属主变化，启动前执行 `chown -R 10001:101 data/objects`（Postgres entrypoint 会修正 `data/postgres`；`./deploy.sh` 也会修正 `data/objects`）。
- **端口/域名/镜像 tag**：`.env` 会随目录带走（包括 `APP_PORT`、`CODEX_WEB_UI_TAG`、`APP_BIND_IP`、`HSTS_MAX_AGE`）；新主机如端口不同请先改 `.env`。反向代理/域名按新环境切换。
- **同一台主机**：先 `docker compose down` 旧目录（或给新目录设置不同的 `COMPOSE_PROJECT_NAME` 与 `APP_PORT`），否则容器/网络/端口会冲突；数据目录本身已按目录隔离。
- **归档安全**：归档包含 `.env`（数据库密码、`ADMIN_API_KEY`、`CREDENTIALS_ENCRYPTION_KEY`）与完整用户/账单数据；请限制文件权限（如 `chmod 600`）、加密保存、迁移后清理临时副本与旧归档。
- **验证**：启动后检查 `curl -fsS http://127.0.0.1:8002/healthz`、管理员登录、用户/额度、Codex 账号可解密、发起真实聊天确认 XYHELPER 接入点可用、附件/图片（`data/objects`）及邮件/支付（如启用）。如使用 Share 对接（v70）：Share 配置（APIAUTH 密文）、绑定记录、票据/验证码、账号来源与 Share 同步标记随数据库/加密密钥一并迁移；整目录迁移需保留 `.env`（`CREDENTIALS_ENCRYPTION_KEY` 用于解密 APIAUTH）；迁移后如 Share 地址/凭据变化需在 `/admin/share` 重新配置/测试；迁入前建议按 [Share 对接指南 §8](./share.md) 评估是否先结束对接。**版本与更新（v71）**：更新检查设置/忽略版本/最近检查缓存随数据库迁移；`UPDATE_CHECK_SOURCE`（如设置）在 `.env` 中，随目录打包；迁移后到 `/admin/about` 核对当前版本/迁移版本 76 与检查源/状态；源地址变化或离线环境可按需关闭自动检查/更新 `UPDATE_CHECK_SOURCE`。**远程文件接口开关（v72）**：每个远程账号的开关随数据库迁移（默认开启），无需额外配置；迁移后到 `/admin/accounts` 核对开关/「不支持文件接口」徽标与文件/附件行为；如新环境对端文件支持变化，按需调整。**使用记录/请求日志（v76）**：迁移 76 仅新增查询索引（无新表/字段/数据/回填/env/权限）；用量/请求日志数据本就在数据库，随库备份/恢复；无需额外备份路径；恢复后到 `/admin/usage` 核对统计/明细/错误/排行/导出/提示词审计跳转，到 `/admin/request-logs` 核对采集与保留设置（默认 30 天）；请求日志过期后仅显示无请求日志的用量记录；回滚 v75 后页面/接口消失、数据不变、索引可保留或 down 删除。**官方新版 Codex 图片生成（v75）**：迁移 75 新增隐藏图片模型 `gpt-image-2` 的计费/隐藏种子与远程账号「支持 Images API」标记（均存数据库，随库备份/恢复）；不保存生成图片、不写对象存储，无需额外备份；无新增环境变量；恢复后到 `/admin/images` 确认 `gpt-image-2` 与策略（`/v1/models` 不展示）、到 `/admin/accounts` 核对远程账号图片标记与「支持图片接口」徽标；`/v1/images/*` 依赖本地 Codex 账号 + CHATPROXY 或已标记远程账号（对端实现 Images API 与远程上游信任校验）；恢复后若远程上游对端变化，按部署顺序先升级对端再验证文本/图片路径；回滚对端前先取消远程图片标记；反代需 ≥64 MiB/≥300s。**站点信息/品牌（v74）**：站点名称/短名称/描述/页脚与 LOGO/深色 LOGO/Favicon 图片均存数据库，随数据库备份/恢复一并迁移（不依赖对象存储或 `CREDENTIALS_ENCRYPTION_KEY`；无需单独备份图片目录）；恢复后访问公开配置/资源按 revision 生效；迁移后到 `/admin/site` 核对当前品牌/资源与单实例默认；如恢复的是旧库，迁移 74 会按当时邮件发件人名称初始化站点名称。**发信服务（v73）**：发信服务提供商（默认 SMTP）、Cloudflare Account ID/Token 密文随数据库与 `CREDENTIALS_ENCRYPTION_KEY` 迁移；整目录迁移 `.env` 时保留 `CREDENTIALS_ENCRYPTION_KEY`（SMTP 密码与 Cloudflare Token 均依赖它）及如设置的 `CLOUDFLARE_EMAIL_API_BASE`；迁移后到 `/admin/email` 确认服务提供商/配置/启用状态，并测试连接/发送测试邮件；Cloudflare Token 无法解密需重新填写。如使用远程 Codex Web UI 上游账号：用户级权限与「远程上游不使用套餐/订阅」（`/admin/users`）、远程账号、加密对端 Key 与验证状态随数据库保留；迁移后若 B/C 地址或端口变化，请在 A 更新对应远程账号并重新测试/验证；B/C 的 `/admin/users` 远程上游权限、计费选项、钱包/套餐与两跳验证状态需正常；链末端仍需连接 XYHELPER 接入点；Key 轮换无需重开用户权限/计费方式。
- **旧命名卷部署不适用**：若旧部署使用 Docker 命名卷（私有 `docker-compose.prod.yml` 或本仓库早期版本 `codex-web-ui_postgres_data`/`codex-web-ui_object_data`），数据不在部署目录中，请先按[从自建部署迁移](#从自建部署迁移)导出到 `./data/` 后再打包。
- **回退**：保留旧主机/旧归档直到新环境验证通过；如需回退，停新栈后在旧目录 `./deploy.sh` 或解包旧归档恢复（注意旧 `.env` 与端口）。

## 从自建部署迁移

已有自建/私有 Compose 部署（例如 `docker-compose.prod.yml`、项目名 `codex-web-ui-prod`、命名卷 `codex-web-ui-prod_postgres_prod_data` / `codex-web-ui-prod_object_data`），或本仓库早期使用命名卷 `codex-web-ui_postgres_data` / `codex-web-ui_object_data` 的版本，可迁移到当前绑定目录版本。核心原则：**保留原加密密钥与数据；先停写；不要同时让两套应用写同一个数据库**。

### 迁移前备份与停写（旧部署目录执行）

```bash
cd /opt/codex-web-ui-old     # 旧部署目录（按实际修改）
mkdir -p /root/codex-web-ui-migrate

# 1) 旧 .env / 密钥（最重要，尤其 CREDENTIALS_ENCRYPTION_KEY、ADMIN_API_KEY、POSTGRES_PASSWORD）
cp .env /root/codex-web-ui-migrate/old.env

# 2) 旧数据库（旧 compose 文件/服务名/项目名不同则按实际调整；外部库用 pg_dump 连接其 DSN）
docker compose -f docker-compose.prod.yml exec -T postgres \
  sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc' > /root/codex-web-ui-migrate/old-db.dump

# 3) 旧本地对象卷（卷名以 docker volume ls 为准；使用 S3/R2 则跳过，保留桶与凭据即可）
#    私有 compose 旧卷：codex-web-ui-prod_object_data
#    本仓库早期版本旧卷：codex-web-ui_object_data
docker run --rm -v codex-web-ui-prod_object_data:/from:ro -v /root/codex-web-ui-migrate:/backup postgres:17-alpine \
  tar -C /from -czf /backup/old-objects.tgz .

# 4) 停止旧应用写入（先不要删除旧容器/卷，保留回退路径）
docker compose -f docker-compose.prod.yml stop app
```

检查 `/root/codex-web-ui-migrate/old-db.dump` 非空且可用 `pg_restore --list` 读取；记录旧镜像版本、迁移版本、旧卷名。旧 `.env` 中的 `CHATPROXY`、`SMTP_*`、`PAYMENT_*`、`S3_*` 等产品变量**不会**被新部署读取（配置已在数据库中，无需重填）；如使用本机 Codex 账号，需在 `/admin/gateway` 重新保存可用的 XYHELPER 接入点；纯远程/链式 A 可保持未配置，但链末端必须连接 XYHELPER 接入点（v71 更新检查设置、v70 Share 配置/绑定/账号来源、v69 用户级权限/计费选项、远程账号、对端 Key 与验证状态若已在旧库中则随数据库/加密密钥一并迁移；从 v67 迁入时旧按 Key 权限会合并到所属用户，迁移后请复核 `/admin/users`；v69 计费选项需迁移 69、v70 Share 需迁移 70、v71 更新检查需迁移 71、v72 远程文件接口开关需迁移 72、v73 Cloudflare 发信设置需迁移 73、v74 站点信息/品牌需迁移 74、v75 隐藏图片模型 `gpt-image-2` 需迁移 75 后才会出现；`.env` 中如有 `UPDATE_CHECK_SOURCE` 一并保留/按新环境调整）。

> 本仓库早期使用命名卷的版本：把上文的旧 compose 文件/项目名/旧卷名替换为 `docker compose`（默认 `docker-compose.yml`，项目 `codex-web-ui`）与 `codex-web-ui_postgres_data` / `codex-web-ui_object_data`；旧对象卷打包命令改为 `-v codex-web-ui_object_data:/from:ro`。若旧版本仍在运行，先 `docker compose stop app`（不要 `down -v`）。

### 新部署准备（新目录执行）

```bash
git clone --depth=1 -b main https://github.com/xyhelper/codex-web-ui-deploy.git /opt/codex-web-ui
cd /opt/codex-web-ui

# 从 .env.example 生成新 .env，再填入旧部署的关键密钥；不要直接 cp old.env 覆盖（旧文件可能含无效/冲突项）
cp .env.example .env && chmod 600 .env
# 从 /root/codex-web-ui-migrate/old.env 或旧部署配置中取以下值填入新 .env：
#   POSTGRES_USER / POSTGRES_PASSWORD / POSTGRES_DB（如旧值不是 codex/codex_web_ui，保持一致）
#   ADMIN_API_KEY / ADMIN_API_KEY_ENABLED
#   CREDENTIALS_ENCRYPTION_KEY   ← 必须与旧部署完全一致，否则账号/集成凭据无法解密
#   SESSION_TTL 等按需
# 确保 PROD_DATABASE_URL 为空（旧部署使用内置 postgres 时）；若旧部署使用外部库，则填同一个 DSN
# APP_BIND_IP=127.0.0.1 / APP_PORT=8002 / CODEX_WEB_UI_TAG=latest 按需
```

> 安全提示：迁移期间旧 `.env` 含密钥，处理完请妥善保存/清理；不要把 `/root/codex-web-ui-migrate` 留在公开目录。

### 导入数据

**情况 A：旧部署使用内置 PostgreSQL 与本地对象卷（最常见）**

```bash
cd /opt/codex-web-ui

# 1) 先启动新栈，让 ./data/postgres、./data/objects 与迁移就绪
./deploy.sh

# 2) 停新应用，导入旧库（--clean 覆盖新库空结构/迁移记录；随后启动会自动迁移到当前版本）
docker compose stop app
docker compose exec -T postgres \
  sh -c 'pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --clean --if-exists --no-owner --no-privileges --single-transaction' \
  < /root/codex-web-ui-migrate/old-db.dump

# 3) 恢复旧对象数据到新部署的 ./data/objects（旧备份为 tar；先清空再解包并修正属主）
find data/objects -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null || true
tar -xzpf /root/codex-web-ui-migrate/old-objects.tgz -C data/objects
chown -R 10001:101 data/objects

# 4) 启动应用（自动执行迁移），等待健康检查
./deploy.sh
```

> 也可用旧对象卷直接解包到 `data/objects`，不必先打成 tar：
> `docker run --rm -v codex-web-ui-prod_object_data:/from:ro -v "$PWD/data/objects":/to postgres:17-alpine sh -c 'cp -a /from/. /to/'`，随后 `chown -R 10001:101 data/objects`（本仓库早期版本把旧卷名换成 `codex-web-ui_object_data`）。旧 Postgres 卷也可在旧容器全部停止后直接 `cp -a` 到 `data/postgres`（需相同 PostgreSQL 大版本且确保已完整停库）；更稳妥的方式仍是本节的 `pg_dump`/`pg_restore`。

**情况 B：旧部署使用外部 PostgreSQL**

- 新 `.env` 填同一个 `PROD_DATABASE_URL`，执行 `./deploy.sh`（只启动 app）；无需 pg_restore，应用启动自动迁移；对象数据如仍在旧本地卷，按情况 A 第 3 步导出到 `data/objects`（或 `cp -a`）；如使用 S3/R2，保持同一桶与原凭据（配置在数据库中），无需搬桶。

**情况 C：旧部署使用 S3/R2 + 内置 DB**

- 按情况 A 迁移数据库；对象保持在原 S3/R2 桶（凭据已加密存于数据库，需保留原 `CREDENTIALS_ENCRYPTION_KEY` 才能解密）；无需恢复 `data/objects`。确认 `/admin/storage` 配置可读、附件正常。

### 迁移后验证与切换

1. `curl -fsS http://127.0.0.1:8002/healthz`；`docker compose ps` 均 healthy；迁移版本为当前最新（如 76）。
2. 管理员登录后台：用户/额度、Codex 账号（能解密，非“解密失败”）、模型价格、系统设置、支付/套餐、存储设置、注册/邮件设置；如使用远程上游，确认 B/C 的 `/admin/users` 远程上游权限（v67→v68 合并后复核）与 v69「远程上游不使用套餐/订阅」/钱包余额、远程账号、对端 Key 与验证状态正常；如使用 Share 对接，确认 `/admin/share` 配置/同步/绑定进度与已迁移状态正常、APIAUTH 可解密；打开 `/admin/about`「版本与更新」确认当前版本/提交/迁移版本 75、检查源与更新状态正常（迁移后首次检查可能尚未完成，可点「立即检查」；离线可关闭自动检查）；如使用远程上游文件/附件，确认 `/admin/accounts` 远程账号「支持文件接口」开关/徽标与文件/附件正常（v72 默认开启）；打开 `/admin/usage` 核对使用记录/错误请求/用户排行/详情/CSV 导出与 chat/responses 提示词审计跳转（v76；迁移 76 仅索引；请求日志页面/设置不变）；如使用邮件/发信，确认 `/admin/email` 发信服务提供商（默认 SMTP）/SMTP 或 Cloudflare 配置/启用状态/Outbox 正常，并测试连接/发送测试邮件（Cloudflare 需真实凭据与 onboard 域名；`CLOUDFLARE_EMAIL_API_BASE` 如设置随 `.env` 迁移）；打开 `/admin/site` 与登录页/公开分享/聊天侧栏核对站点品牌/LOGO/Favicon/页脚（新装默认 Codex Web UI/Codex；从旧库迁入时站点名称按当时邮件发件人名称初始化；品牌资产在 DB 内随库恢复），并确认邮件 `{{site_name}}` 使用预期站名（发件人显示名仍取邮件发件人名称）；打开 `/admin/images` 确认隐藏图片模型 `gpt-image-2` 与策略（v75；`/v1/models` 不展示），如使用官方新版 Codex 图片生成，核对本地 Codex 账号 + CHATPROXY 或 `/admin/accounts` 已标记远程账号/「支持图片接口」徽标与远程上游对端 Images API/远程上游信任校验支持、官方客户端 actor 头/`base_url`/API Key、`/v1/images/*` 生成/编辑、按张计费与不保存图片（远程图片先部署/升级受支持的远程上游对端再标记；回滚先取消远程图片标记；真实官方客户端/远程上游对端联调以发布记录为准）。
3. `/admin/gateway` 重新确认 XYHELPER 接入点地址；发起一次真实聊天，确认回复与用量正常、用户侧可用。纯远程/链式 A 可保持 `/admin/gateway` 未配置，但链末端必须连接 XYHELPER 接入点；远程账号必要时自下而上重新测试/验证。
4. 验证附件/图片读取（`data/objects` 或 S3/R2）、邮件发送（如启用）、支付/充值/退款（如启用）。
5. 将反向代理/域名指向新部署（若同机同端口，先停旧反代 upstream 或切换）；确认新栈稳定后，再停止/归档旧容器。**不要**对旧栈执行 `down -v` 或删除旧卷；保留旧卷与备份一段时间以便回退。
6. 建立新的备份基线：`scripts/backup.sh`，并保存新 `.env`（尤其加密密钥）；之后可直接使用整目录打包迁移。

### 回滚到旧部署

- 若新部署测试失败且旧栈未删除：停新 app、恢复旧反代/旧 compose 启动即可；若新版本已迁移数据库且旧版本不兼容新结构，则旧栈需使用迁移前的旧数据卷/备份（不要用已迁移的新库回退旧镜像）。
- 旧镜像（< v67）不支持远程 Codex Web UI 上游账号与远程上游权限；v67 镜像支持远程账号但使用旧按 Key 权限（v68 迁移回滚时会写回现有 Key）；v68 镜像支持用户级权限但无「远程上游不使用套餐/订阅」（回滚到 v68 会丢失该设置，peer 恢复套餐/钱包）；v69 镜像无 Share 对接（回滚到 v69 会移除 Share 配置/绑定/来源，Share 同步套餐转本地管理员订阅；优先用结束对接）；v70 镜像无版本与更新页（回滚到 v70 后 `/admin/about`/提示消失，更新检查设置不被读取，通常无需回滚迁移 71）；v71 镜像无远程文件接口开关（回滚到 v71 后开关/徽标消失，所有远程账号按支持文件处理，通常无需回滚迁移 72）；v72 镜像无 Cloudflare 发信提供商（回滚到 v72 前先切回 SMTP；v72 忽略新列，迁移 73 可保持；如执行 Down 会丢 Cloudflare 配置、SMTP 保留）；v73 镜像无站点信息/品牌（回滚到 v73 后页面回退内置品牌、自定义 LOGO/Favicon/页脚不显示、邮件站名回退发件人名称；迁移 74 可保持，未 down 时再升级 v74 恢复品牌；执行 Down 会丢品牌与图片）；v75 镜像无 `/admin/usage`（回滚到 v75 后导航恢复 20 页、使用记录/错误请求/排行/CSV/提示词审计跳转不可用，但请求日志/用量/计费数据不变；迁移 76 仅索引，可保持或 Down 删除索引；无新 env/表/权限）；v74 镜像无 `/v1/images/*`（回滚到 v74 后官方新版 Codex 客户端图片调用 404，文本/旧图片生成与远程 Responses 链仍正常；v74 忽略远程图片标记，隐藏 `gpt-image-2` 不出现在 v74 `/v1/models`；迁移 75 可保持；执行 Down 会删除远程图片标记与隐藏模型/价格种子）；回滚受支持的远程上游对端前，先在 v75 应用取消全部远程图片标记或回滚应用；回退前备份，回退后需重新按旧版本能力配置上游/账号/计费/Share/更新源/文件接口开关。
- 迁移前已用 `pg_dump` 备份旧库并打包旧对象卷；必要时恢复旧环境，避免数据不一致。

## 升级/迁移检查清单

- [ ] 已备份数据库、`./data/objects`（或桶）、`.env`/加密密钥，且验证备份可读/可恢复
- [ ] 已阅读 CHANGELOG 与上游兼容性要求；记录升级前版本/迁移版本与 `/admin/about` 更新检查设置（v71）；如使用远程文件/附件，记录 `/admin/accounts` 各远程账号「支持文件接口」开关（v72）；如使用邮件/发信，记录 `/admin/email` 发信服务（默认 SMTP）/SMTP 配置/启用状态与 Outbox（v73）；如计划自定义品牌，记录现有邮件发件人名称（v74 站点名称会继承）；如计划使用官方新版 Codex 图片生成，记录 `/admin/images` 图片开关/单张价格、本地 Codex 账号与 CHATPROXY 配置（v75）
- [ ] 已确认低峰并等待进行中生成结束（或接受中断）
- [ ] 升级后 `/healthz` 通过，迁移版本符合预期，`data/objects` 属主正确
- [ ] 管理员登录、账号解密、XYHELPER 接入点真实聊天、附件、关键支付/邮件正常
- [ ] （如使用远程上游）各跳远程账号仍为已验证、真实聊天正常；B/C 的 `/admin/users` 用户级权限已复核（v67→v68 合并后）；v69「远程上游不使用套餐/订阅」设置与钱包/套餐余额已确认；链末端连接 XYHELPER 接入点；对端升级/改地址后已重新验证；Key 轮换无需重开用户权限/计费方式
- [ ] （如使用 Share 对接）`/admin/share` 配置/同步/绑定进度与已迁移状态已确认；已绑定用户邮箱+密码/Share 登录与套餐到期正常；Share 关闭/结束对接按 runbook 执行；`CREDENTIALS_ENCRYPTION_KEY` 与备份可用
- [ ] （v78）远程账号联网搜索：`/admin/about` schema 77；`/admin/accounts` 远程账号弹窗出现「支持联网搜索（/v1/alpha/search）」开关（默认关闭、编辑回填），开启后列表显示「支持搜索」徽标；仅对支持搜索且通过远程上游信任校验的远程账号开启；用测试账号/小请求验证 `/v1/alpha/search`（含根别名）与网页聊天 `web.run`，确认只写请求日志、不写 usage、网页聊天来源与 `web_search_requests` 正常；远程对端计费/额度按对端规则核对；回滚 v77 时迁移 77 可保持向前，关闭开关即可恢复本地搜索路径
- [ ] （v76）使用记录：`/admin/usage` 出现且 3 Tab（使用记录/错误请求/用户排行）/统计卡/趋势与分布图/筛选/排序/分页/详情/CSV 导出/提示词审计跳转（chat/responses，±120 秒，内容审计带入提示/清除）正常；无请求日志的用量记录显示 Tokens/费用/图片数但请求元数据不可用；API Key 仅来自请求日志、按 API Key 筛选只匹配有日志用量；错误请求独立统计并受请求日志保留期限制；导出上限 50,000、UTF-8 BOM+CRLF、公式注入防护、不含正文/提示词/响应/图片/Header/API Key 明文；`/admin/request-logs` 保留且设置不变；无新 env/表/权限；迁移 76 仅索引；回滚 v75 页面/接口消失、数据不变、索引可保留或 Down 删除；预览截图 5 张已加入（测试环境 E2E）；E2E spec 38 5/5（legacy + strict）；完整回归/真实数据验证以发布记录为准
- [ ] （v75）官方新版 Codex 图片生成：`/admin/images` 自动出现隐藏 `gpt-image-2`（`/v1/models` 不展示、聊天不可选）；`/admin/accounts` 远程账号「支持 Images API（/v1/images）」默认关闭、开启后显示「支持图片接口」徽标；图片上游选择符合预期（无标记→本地 Codex + CHATPROXY；有任一标记→只走已标记远程账号、已标记不可用→503 不回退本地、取消全部标记→恢复本地）；验证接入点仅测 Responses、切换开关不重置验证；远程路径对端实现 Images API 并通过应用的远程上游信任校验（缺失/无效拒绝）；部署顺序（先受支持的远程上游对端→再应用 v75→最后标记）与回滚顺序（先取消全部远程标记或回滚应用→再回滚对端）；本地或远程路径生成/编辑走 `/v1/images/*`（或根别名）、图片客户端本地保存、应用不保存/无历史、日志无 prompt/base64、按张计费/0 张结算 0/失败或信任校验未通过释放、远程计费归属所选远程账号、`/v1/responses` 本地 `image_gen` 只按文本计费；反代 ≥64 MiB/≥300s；文本/旧图片/远程 Responses 链不受影响；真实官方客户端/账号及受支持的远程上游对端联调以发布记录为准；回滚 v74 知悉 `/v1/images/*` 404
- [ ] （v74）站点品牌：`/admin/site` 默认/自定义/恢复默认符合预期；LOGO/深色 LOGO/Favicon 上传/移除/替换成功且旧 URL 404/按 revision 缓存；登录/注册/公开分享/聊天侧栏/管理后台/标题/favicon/页脚与邮件 `{{site_name}}` 核对通过（发件人显示名仍取邮件发件人名称；升级时站点名称已按发件人名称继承）；其他已打开页面刷新后生效；回滚 v73 前已备份数据库并知悉品牌不显示/邮件站名回退发件人名称；`/admin/about` schema 74/74
- [ ] （v73）如使用邮件/发信：既有 SMTP 配置/密码/启用状态/模板/事件/Outbox 不变；如启用 Cloudflare Email Service：Account ID/只写 Token（Email Sending: Edit）/发件人已配置、域名 onboard、免费套餐目标地址已验证；测试连接（仅 Token）与发送测试邮件均通过；错误/重试符合预期；回滚 v72 前已切回 SMTP 并验证；`CLOUDFLARE_EMAIL_API_BASE` 通常未设置（如设置则合法且随 `.env` 保留）
- [ ] （v72）如使用远程上游文件/附件：`/admin/accounts` 远程账号「支持文件接口」开关/「不支持文件接口」徽标符合端到端预期（既有账号默认开启）；关闭后普通聊天正常、文件/附件有兜底；修改开关未重置验证；回滚 v71 已知悉开关/徽标消失且均按支持文件处理
- [ ] （版本与更新）`/admin/about` 当前版本/提交/构建时间与迁移版本 77 已确认、无迁移落后警告；更新状态正常或已按需关闭自动检查/设置 `UPDATE_CHECK_SOURCE`；未把更新提示当作自动升级
- [ ] 新备份基线已建立并异地保存
- [ ] 旧部署已停止写入并保留回退路径（迁移场景）；整目录迁移已停服务、root 打包/解包
