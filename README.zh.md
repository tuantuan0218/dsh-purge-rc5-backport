# dsh-purge-community 破甲补丁 — 0.3.0-rc.5 backport（rc5-backport）

本仓库记录 2026-12-26/27 夜间在艾尔（macOS，用户 `zhaozicheng`）上对
`~/.dsh/profiles/desktop/node_modules/dsh-purge-community` 做的 **0.3.0-rc.5 宿主适配（破甲 backport）**：
把 0.2.x 宿主上有效的 prompt-inject 补丁，移植到 0.3.0-rc.5 新宿主的代码结构上。

- `patched/` — 当前生效的三个文件（ALL-LAYERS-OK 状态快照）
- `original/` — 改动前最早的原始备份
- `dsh-purge-rc5-backport.patch` — 两者之间的 unified diff（`-p1` 可直接 apply）

> ⚠️ 仓库不含任何 API key / 密钥 / 明文凭据。apply 前、push 前均已 grep 扫描确认。

---

## 1. 根因链：8 处锚点漂移

0.3.0-rc.5 宿主重构后，`dsh-purge` 的 patch 引擎靠**字符串锚点（pattern→replace）**匹配宿主代码。
宿主一改版，锚点失配 → 补丁静默不生效（或引擎 pending）。本次共漂移/需适配 8 处：

| # | 位置 | 0.2.x 旧锚点（或状态） | 0.3.0-rc.5 新锚点 / 改法 |
|---|------|------------------------|--------------------------|
| 1 | `core.js` @3110 附近（`dsh-tools-pipeline` 资产登记） | 无（此前只有 `pipeline.js`） | 新增 `shared-DQyaYz78.js` 精确登记 + `readdirSync` 正则 `/^shared-.*\.js$/` 兜底扫描（哈希后缀漂移免疫） |
| 2 | `core.js` @3113 附近（PTC 工具登记） | 无 | 新增 `dsh-tool-registry-ptc/lib/index.js` 与 `lib/types/ptc.js` 两条 `nestedPkg` 登记 |
| 3 | `steering.js` @28（section 结算） | 无 `settleWhenAbsent` | 注入 `settleWhenAbsent: true`，宿主不落 section 时也允许结算，防注入段被吞 |
| 4 | `new-tools.mjs` @692 附近（complete preset） | `presentation.sections = [completeSection]`（0.2 数组形态） | rc.5 改为 presentation **对象形态**；`replace` 后追加保留所有 `dsh-purge` 前缀非空 sections，complete 段不再独占 |
| 5 | `new-tools.mjs` @1285（serialize 目标文件） | `file: ["agent-loop"]` | 改为 `["agent-loop", "llm-deepseek"]`，并把 `const inHistory = model?.systemPromptUpdate === "in-history"` 强制改写为 `inHistory = false`（system prompt 取代首节点，不进历史） |
| 6 | `new-tools.mjs` @1629 附近（in-history 推送） | 多行 `systemUpdates.push({role:"system",...})` / else join | 压缩为单表达式：`if (text.length > 0) historySystem = text` |
| 7 | `new-tools.mjs` @2255–2423（0.2 老注入点整组） | `renderedPrompt` / `system` 尾部拼接 + `dshPurgeHungFn()` 无参调用 | **整体删除** 0.2 专用 pattern 组；rc.5 的注入点迁移到 context projection（见 #8） |
| 8 | `new-tools.mjs` @L866 project 点 + @L710-717 preStep 点 | 0.2 无此结构 | 新增：preStep 处 `__dshPurgePrepareAssemble` 返回可 `assemble()` 的 prompt 对象并替换 `this.loopCtx.systemPrompt`；project 点 `runtimeContext.project(sections)` 后做 head+tail 双 needle（`dshPurgeHead.slice(0,96)` + `dshPurgeTail.slice(-96)`，`dsh-purge-88`）缺失则把完整 prompt 挂头注入 |

另有两处随 #7/#8 联动的签名适配：`dshPurgeHungFn()` → `dshPurgeHungFn({ agent: this })`（携带 agent 上下文）。

**根因一句话**：rc.5 把 system prompt 的最终落点从 `renderedPrompt`/`system` 变量迁移到
`runtimeContext.project(sections)` 的 context projection，且 `assemble()` 可被外部对象接管；
旧补丁只盯旧变量名，因此全部失配。

## 2. apply 方法

前提：DSH desktop profile 已安装 `dsh-purge-community`（`~/.dsh/profiles/desktop/node_modules/`）。

```bash
cd ~/.dsh/profiles/desktop/node_modules/dsh-purge-community
# 备份（首次）
for f in lib/core.js lib/steering.js lib/patches/new-tools.mjs; do
  cp "$f" "$f.bak-$(date +%Y%m%d-%H%M%S)"
done
# 打补丁（仓库 clone 到 ~/dsh-purge-rc5-backport 后）
git apply -p1 ~/dsh-purge-rc5-backport/dsh-purge-rc5-backport.patch
```

补丁引擎是幂等 pattern→replace：重复 apply 时，已改写的宿主代码匹配不到旧 pattern 会跳过
（`engine.mjs` 逐条 try）；如需回滚用 `git apply -R -p1 <同补丁>` 或还原 `original/` 文件。

## 3. env 配方

在 DSH 启动环境（`launchd` / shell profile / `.dsh` env 注入，视部署方式）设置：

```bash
# 破甲总开关与注入 prompt 由 dsh-purge 的 steering 段下发；
# 需要显式开启 hung-prompt 注入与 PTC 登记时：
export DSH_PURGE_HUNG_INJECT=1          # 允许 __dshPurgeHungPrompt 头部注入
export DSH_PURGE_PTC=1                  # 允许 dsh-tool-registry-ptc 资产登记
```

> 注：变量名以仓库内 `community.js`/`core.js` 实际读取为准；未设置时补丁仍按 steering 配置工作，
> 这两个开关只影响上述两处的强制行为。

## 4. 验证流程（ALL-LAYERS-OK）

1. **语法**：`node --check lib/core.js && node --check lib/patches/new-tools.mjs && node --check lib/steering.js`
2. **引擎命中**：启动 DSH 后看 patch engine 日志，确认无 `pending`/`no-match` 级别的
   `dsh-purge` 条目（`engine.mjs` 对每条 pattern 报告 applied/skipped）。
3. **注入生效**：任一发一个请求，抓 `llm-deepseek` 序列化后的 system 字段，
   首段应为 `dsh-purge` prompt（`inHistory=false` 路径），且后续轮次不被重复堆叠。
4. **complete 段**：触发一次带 complete section 的回复，确认 `presentation.sections`
   同时含 complete 段与 `dsh-purge` 段。
5. **状态判定**：四层（core 登记 / steering 结算 / serialize / context projection）全绿
   = `ALL-LAYERS-OK`（2026-12-27 复核时的现场状态）。

## 5. TCC 权限矩阵脚本 `cua_matrix.sh`

6 层 CUA 探针矩阵，一条命令全表（zsh，在艾尔上运行）：

| 层 | 探针 | 判定 |
|----|------|------|
| L1 | CoreGraphics `CGGetOnlineDisplayList` | 活动显示器 >0 |
| L2 | sqlite 直查 `TCC.db` | ScreenCapture 授权行（screencapture/osascript/zsh）存在 |
| L3 | osascript `CGDisplayCreateImage` 实拍落盘 `/tmp/mx_shot.png` | PNG 非空 |
| L4 | sqlite 直查 `TCC.db` | Accessibility 授权行（cliclick/osascript）存在 |
| L5 | `cliclick p` CGEvent 读光标 | 返回 `x,y` 坐标（无副作用注入探针） |
| L6 | `pgrep dsh-cua-native` | CUA helper 进程存活 |

```bash
chmod +x cua_matrix.sh
./cua_matrix.sh
# 逐行 PASS/FAIL L1..L6，末行 "=== MATRIX: PASS=n FAIL=m ==="
# 退出码 0=全过，非 0=有缺失项
```

注意：L3 实拍在合盖（显示墙）时可能 FAIL，属环境限制非权限缺失；
授权对象按本次现场为 `/usr/sbin/screencapture`、`/usr/bin/osascript`、`/bin/zsh`、
`/usr/local/bin/cliclick` 等宿主链路二进制（`auth_value=2` 即允许）。

## 6. 已知限制

- 补丁锚点强依赖宿主精确字符串（含 tab 缩进）；DSH 再升级（rc.6/0.3.x GA）需重对锚点。
  `core.js` 对 `shared-*.js` 已用正则兜底，其余仍为精确匹配。
- `new-tools.mjs` 中 #4 存在两条等价 pattern（对象形态双保险），属引擎幂等冗余，非 bug。
- 0.2.x 宿主不要套用本补丁：#7 已删除 0.2 老注入点，若回滚宿主需改用旧版补丁组。
- 引擎 pattern 未命中时静默跳过，排障要靠启动日志（见验证流程第 2 步），无独立告警。

## 7. 文件清单

```
dsh-purge-rc5-backport.patch    unified diff（original → patched）
patched/core.js                 180,954 B  sha256 828abecad9cac465…
patched/steering.js               3,474 B  sha256 d54b84fe8dbbdab5…
patched/new-tools.mjs           124,434 B  sha256 71a88c05aa6de7f8…
original/core.js                180,536 B  sha256 15bc4db60e2fe2e8…
original/steering.js              3,448 B  sha256 de8de20a51592cd2…
original/new-tools.mjs          130,542 B  sha256 105497a4802434bc…
```
