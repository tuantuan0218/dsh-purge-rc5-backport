# runtime/ — 艾尔（Air）DSH 运行时资产全量快照

收集于 2027-01-01（SSH 只读收集，未改动 Air 现场）。来源机器：
`zhaozichengdeMacBook-Air.local` / macOS 26.2 / MacBookAir10,1。
详细文件清单见 `MANIFEST.md`。

## 目录

| 目录 | 内容 |
|------|------|
| `plugins/dsh-advisor` | 评审/顾问插件 0.8.3 全量（含 operator 权威基线注入的 cordis.patch.yml、emission-guard、next-prompt 建议器等） |
| `plugins/dsh-client-auto-continue` | 自动续跑插件（auto-continue） |
| `plugins/dsh-notify-me` | 通知插件 |
| `plugins/dsh-session-path` | 会话路径插件 |
| `plugins/dsh-think-translate` | 思考翻译插件 |
| `plugins/dshmarket` | DSH 市场客户端（含 log-redaction 脱敏器） |
| `plugins/dsh-purge-community` | 破甲插件 1.7.11 本体 lib/（含本仓 backport 补丁生效后的现场快照）+ package.json + cordis.patch.yml + profile-cordis.patch.yml |
| `bin/dsh-probe-renew` | 探针一键续期脚本（直写 probe.json，30min TTL 续命） |

> 注：最初入库时曾包含 `sop-raw/`（SOP 快照，含内网拓扑），因涉敏感信息已于同日从全部历史中剔除（filter-repo），本仓不再含有任何 SOP/拓扑内容。

## 与主仓的关系

- 主仓根目录的 `patched/` `original/` `dsh-purge-rc5-backport.patch` 是 12-26/27 的破甲补丁存档（锚点适配 8 处）。
- `runtime/plugins/dsh-purge-community/lib/` 是 12-30 之后经 advisor 对齐 + probe TTL 修复的**更晚现场版本**，两者不一致时以 runtime/ 为准（时间更晚）。

## 敏感信息声明（2027-01-01 入库前扫描）

已对全部文件做模式扫描（github_pat_/ghp_/sk-/AKIA/PRIVATE KEY/Bearer/password=/内网 IP）：

- **无** API key、token、私钥、密码明文。
- `dshmarket` 源码内的 `192.168.1.3/1.5` 为上游自带示例地址；`webdavPassword` 仅为 UI 占位文案。
- `log-redaction.js` 命中的 `github_pat_` 是**脱敏正则本身**，非凭据。
- `profile-cordis.patch.yml` 中 `192.168.1.3` 为 operator 自有 Pro 机的 API 端点（baseURL），非凭据；如介意可自行替换为占位符。

## 恢复/复用方法（Air 侧）

```bash
# 插件还原（以 advisor 为例）
cp -R runtime/plugins/dsh-advisor ~/.dsh/profiles/desktop/node_modules/
# 破甲 lib 还原
cp -R runtime/plugins/dsh-purge-community/lib ~/.dsh/profiles/desktop/node_modules/dsh-purge-community/
# 探针续期脚本
cp runtime/bin/dsh-probe-renew ~/.local/bin/ && chmod +x ~/.local/bin/dsh-probe-renew
```