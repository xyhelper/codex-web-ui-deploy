# 界面预览

截图来自**全新公开部署 smoke 测试环境**（本仓库 Compose + GHCR 镜像，仅测试管理员与最小数据；无真实账号、令牌或生产数据），以及应用测试环境的对话截图；实际界面以当前版本为准。

## 登录

登录页支持密码登录与邮箱验证码登录（验证码登录默认关闭，需管理员开启）；注册入口与忘记密码按管理端配置显示。

![登录](../images/login.png)

## 注册

自助注册默认关闭；开启后支持邮箱验证、管理员审核、域名白名单、条款/隐私链接（按管理端配置）。

![注册](../images/register.png)

## 对话

![对话空状态](../images/chat-home.png)

![对话与计费](../images/chat-conversation.png)

> 对话与用量/计费截图来自应用测试环境；公开部署首次启动不会自带任何对话或账号。

## 管理后台

### 用户管理

支持创建用户、角色、状态、邮箱验证/注册状态徽标、并发、可用模型、USD 额度与流水、审批/重发验证/发送重置等操作。下图为全新安装初始状态（尚未导入 Codex 账号，顶部会提示账号池为空）。

![用户管理](../images/admin-users.png)

### Codex 账号

批量导入 `auth.json`/accessToken/`xyhelpertoken`、OAuth 授权链接、用量/重置卡、健康与重新授权。

![Codex 账号](../images/admin-accounts.png)

### 上游网关

配置 **XYHELPER 接入点**地址（保存即生效）；本部署仅支持 XYHELPER 接入点。下图为保存接入点地址后的管理页面。

![上游网关](../images/admin-gateway.png)

### 模型与价格

新库内置 12 条模型价格，可编辑/新增/隐藏；按用户限制可用模型。

![模型与价格](../images/admin-models.png)

### 系统设置

集中管理图片生成价格/开关、联网搜索、上下文压缩、功能开关、Codex OAuth 端点，以及维护/调度/自动续费（保存后重启生效）。

![系统设置](../images/admin-settings.png)

### 注册与认证

配置自助注册、邮箱验证、管理员审核、域名白名单、验证码登录、条款/隐私链接、限流与事件审计；默认关闭，启用前需先配置邮件。

![注册与认证](../images/admin-registration.png)

### 邮件与通知

配置 SMTP、发件人、Public Base URL、管理员收件人、事件开关；管理双语模板、发送队列与重试/取消。

![邮件与通知](../images/admin-email.png)

## 其他页面

- 套餐与订单 `/admin/plans`、支付设置 `/admin/payments`、充值卡 `/admin/cards`
- 图片生成 `/admin/images`、内容审计 `/admin/content-audit`、告警中心 `/admin/alerts`、请求日志 `/admin/request-logs`
- 对象存储 `/admin/storage`、工具与技能 `/admin/tools`、API Key `/admin/api-keys`

页面功能与默认值见 [管理后台配置指南](../config/admin.md)；首次配置顺序见 [README](../../README.md#首次配置管理后台)。
