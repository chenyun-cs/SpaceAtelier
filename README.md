# 空间造物局 SpaceAtelier

> 主题二 · 交互式空间布置与方案编辑 App
> HarmonyOS 5.0.5 (API 17) · ArkTS · ArkUI · Canvas 2D · Preferences · Hypium

一块画布、十种家具、三种房间底图。轻点添加、拖动摆放、拖角缩放、拖手柄旋转，画布实时告诉你「碰到墙了」还是「和别的家具撞了」；一键自动避让、五十步撤销重做、多份命名方案、杀进程重启后原样恢复。

---

## 1. 功能一览

| 能力 | 说明 |
| --- | --- |
| 🗺️ 空间底图（3 种） | **四人间宿舍** 4.8×3.6m（南墙开门、北墙开窗）、**社团展位** 4.0×2.6m（三面围合、正面开放）、**小型活动室** 6.0×4.2m（双窗采光）。底图含 20cm 网格、墙体、门扇与开启弧线、窗、功能分区虚线提示 |
| 🪑 物件库（10 种） | 单人床、书桌、椅子、衣柜、置物架、沙发、绿植、展桌、展架、音箱；每种有独立配色、图标字、默认尺寸与分类 |
| ➕ 添加 / 选中 | 轻点物件即自动放到「离房间中心最近且不重叠」的空位；点击画布物件选中（橙色描边 + 四角缩放手柄 + 顶部旋转手柄），点空白取消 |
| ✋ 拖动移动 | 单指拖动；开启吸附时按 **5cm** 网格取整；实时约束在房间内（按旋转后的包围盒计算）；碰到边界 Toast 提示「已到达边界，物件不能超出房间」 |
| 🔍 缩放 | 拖四角圆点手柄（对角固定，新中心随旋转坐标换算），尺寸限制 **[20cm, 房间尺寸]**；也可用底部「缩小 / 放大」按钮（×0.9 / ×1.1） |
| 🔄 旋转 | 拖顶部 **↻** 手柄绕中心旋转，开启吸附时按 **15°** 吸附；也可用「↺15° / ↻15°」按钮；角度归一化到 [0°, 360°) |
| 🗑️ 删除 | 选中后「删除」，可撤销恢复 |
| ↩️ 撤销 / 重做 | 50 步快照栈：添加、删除、旋转、缩放、手势移动/缩放/旋转、自动避让、清空全部可撤销重做；手势开始记录前快照、结束才入栈，无实际变化不入栈 |
| ⚠️ 冲突检测 | SAT（分离轴定理）精确检测两个**可旋转矩形**是否重叠，仅边缘接触或 1cm 间隙不算；冲突物件红色虚线描边 + 红色「!」角标；顶部「冲突 N」呼吸徽标 + 红色横幅；「检查冲突」按钮主动检查 |
| 🧹 自动避让 | 一键将冲突对中后一件物件移动到最近的合法空位，直到无冲突；作为一次可撤销修改 |
| 📁 方案管理 | 命名新建（1–20 字，空名/超长被拒并提示）、缩略图卡片列表（最近编辑优先）、顶部「继续编辑」大卡片、打开、重命名、删除（二次确认）；最多 20 份，**至少可保存 3 份** |
| 💾 自动保存与恢复 | 每次有效修改立即写入 Preferences 并 flush；杀进程重启后方案列表、名称、底图、全部物件的坐标 / 尺寸 / 角度精确恢复，可继续编辑 |
| 🛡️ 存档容错 | JSON 损坏、结构非法时安全降级并提示「已恢复可用方案」；局部脏数据（未知底图、空 id、零/负尺寸、非数字坐标）只过滤不整体丢弃 |
| 🎬 动效 | 新建/重命名弹层淡入、停靠面板切换位移淡入（`TransitionEffect` + `animateTo`）、冲突圆点呼吸闪烁（`.animation`）、保存时间实时刷新 |

> 完整需求、数据模型、接口定义见 **[docs/软件需求说明书.md](docs/软件需求说明书.md)**；测试证据见 **[docs/测试报告.md](docs/测试报告.md)**。

---

## 2. 开发环境

| 项 | 版本 / 说明 |
| --- | --- |
| 操作系统 | Windows 11（x64） |
| IDE | DevEco Studio 5.0.5 |
| HarmonyOS SDK | HarmonyOS 5.0.5 Release（API 17，`sdk/default`） |
| 开发语言 | ArkTS（Stage 模型，`targetSdkVersion` / `compatibleSdkVersion` = `5.0.5(17)`） |
| UI 框架 | ArkUI 声明式开发（@Entry / @Component / @State / @Prop / @Link / @Builder / Canvas / TransitionEffect / animateTo） |
| 持久化 | `@kit.ArkData` Preferences（`getPreferencesSync` / `putSync` / `flush`） |
| 测试框架 | `@ohos/hypium` 1.0.21（devDependencies，随模板自带）；本地单元测试运行在主机侧 Previewer 运行时 |
| 构建工具 | hvigor（DevEco 内置 `tools/hvigor/bin/hvigorw.bat`） |
| 第三方依赖 | 无（`oh-package.json5` 仅有模板自带的 hypium / hamock） |

设备类型声明：`phone`、`tablet`、`2in1`。

---

## 3. 快速运行

### 3.1 DevEco Studio 中运行（推荐）

1. 打开 DevEco Studio → **File → Open**，选择本目录 `SpaceAtelier`。
2. 等待右下角 hvigor Sync 完成（首次会使用本机 ohpm 缓存安装 `@ohos/hypium`、`@ohos/hamock`）。
3. 配置签名：**File → Project Structure → Signing Configs**，勾选 **Automatically generate signature**（需登录华为开发者账号）。
4. 启动设备：**Tools → Device Manager** 下载并启动一个 Phone 模拟器（或连接开启了 USB 调试的 HarmonyOS 真机）。
5. 点击工具栏 **Run 'entry'**（▶）。应用安装后桌面图标名为「**空间造物局**」。

> 💡 也可以只做界面预览：打开 `entry/src/main/ets/pages/Index.ets`，点击右侧 **Previewer** 标签。注意：预览器不支持 Preferences 时应用会自动降级为内存存储并 Toast 提示，**完整的杀进程恢复演示请在模拟器 / 真机上进行**。

### 3.2 命令行构建与测试（无需打开 IDE 界面）

```powershell
cd SpaceAtelier

$env:DEVECO_SDK_HOME = "C:\Program Files\Huawei\DevEco Studio\sdk"
$env:JAVA_HOME       = "C:\Program Files\Huawei\DevEco Studio\jbr"
$env:Path = "C:\Program Files\Huawei\DevEco Studio\jbr\bin;C:\Program Files\Huawei\DevEco Studio\tools\node;C:\Program Files\Huawei\DevEco Studio\tools\ohpm\bin;$env:Path"

# 1) 安装 ohpm 依赖（首次）
& "C:\Program Files\Huawei\DevEco Studio\tools\ohpm\bin\ohpm.bat" install --all

# 2) 运行全部本地单元测试（29 条）
& "C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat" `
  --mode module -p module=entry@default -p product=default -p isLocalTest=true test --no-daemon

# 3) 构建 HAP
& "C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat" `
  --mode module -p product=default -p module=entry@default assembleHap --no-daemon
```

- 测试结果：查看 `.test` 目录下的报告，或在命令行输出中搜索 `Tests run:`（直接从 `entry/.test/default/intermediates/test/coverage_data/coverage.log` 亦可看到每条 `[Hypium][pass]` 与 `total cases:29;failure 0,error 0,pass 29`）。
- 构建产物：`entry/build/default/outputs/default/entry-default-unsigned.hap`（未配置签名时为 unsigned，属正常提示）。

---

## 4. 怎么玩（完整体验路径）

1. **新建空间**：列表页点「＋ 新建」→ 输入方案名（如「宿舍·开学版」）→ 从 3 张底图卡片中点选「四人间宿舍」→「开始布置」。
2. **选择物件**：底部「物件库」左右滑动，轻点「单人床」「书桌」「椅子」…… 物件会自动出现在画布上的空位并进入选中态。
3. **调整布局**：
   - 拖动物件移动（吸附开启时按 5cm 对齐网格）；
   - 拖四角白色圆点缩放（对角固定）；拖顶部橙色 ↻ 圆点旋转（吸附 15°）；
   - 也可用底部面板「－ 缩小 / ＋ 放大 / ↺ 15° / ↻ 15° / 删除」。
4. **检查冲突**：把书桌拖到床上 → 两件物件立刻出现红色虚线与「!」角标，顶部显示「冲突 1」与红色横幅 → 可拖动修正，或点「自动避让」让系统移到最近空位 → 不满意点「撤销」还原。
5. **保存方案**：每次操作即自动保存（右上角「已自动保存 HH:mm」）；点左上角 ‹ 返回列表，卡片显示真实缩略图。
6. **退出重启**：在系统多任务中把 App 上滑杀掉 → 重新打开 → 3 份方案仍在，点开继续编辑，物件位置、尺寸、角度与退出前一致。
7. **再建两份**：重复第 1 步选择「社团展位」「小型活动室」，体验重命名与删除（二次确认）。

界面线框示意：

```
列表页                               编辑页
┌───────────────────────────┐   ┌───────────────────────────┐
│ 空间造物局 STUDIO    [＋新建]│   │ ‹  宿舍·开学版      [撤销][重做]│
│ 把房间，摆成你想要的样子      │   │    四人间宿舍·480×360cm      │
│ ┌───────────────────────┐ │   │ 物件4  ●冲突1      已自动保存 │
│ │ 继续编辑        更新于… │ │   │ ┌───────────────────────┐ │
│ │ [缩略图]  宿舍·开学版   │ │   │ │ 墙  窗══════  墙        │ │
│ │           继续编辑 →   │ │   │ │  ┌──┐床      ┌──┐   │ │
│ └───────────────────────┘ │   │ │  │! │红虚线  │桌│   │ │
│ 我的方案·3                │   │ │  └──┘  冲突    └──┘   │ │
│ ┌───────────────────────┐ │   │ │  门⌒                    │ │
│ │[缩略图] 社团招新展位 [编辑]│ │   │ └───────────────────────┘ │
│ │         重命名 删除     │ │   │ [吸附·开][检查冲突][自动避让][清空]│
│ └───────────────────────┘ │   │ ┌───────────────────────┐ │
└───────────────────────────┘   │ │▣书桌 120×60cm·15° [完成]│ │
                                │ │[－缩小][＋放大][↺15°][↻15°][删除]│
                                │ └───────────────────────┘ │
                                └───────────────────────────┘
```

---

## 5. 截图与录屏

> **目录约定**：运行截图保存到 `docs/screenshots/`，录屏保存到 `docs/recording/`（或上传网盘/哔哩哔哩后在下方给出链接）。

**当前状态说明**：工程编译、29 条单元测试全部通过，并已在 **HarmonyOS 本地模拟器（手机镜像 API 17，`127.0.0.1:5555`，`emulator 5.0.1.121`）** 上通过 `hdc install` 安装 `entry-default-unsigned.hap` 实际运行：用 `hdc shell uitest` 注入真实点击/滑动/文本输入驱动完整流程，用 `snapshot_display` 截取设备原生屏幕（1260×2720），截图与录屏均为真实运行画面，未用示意图替代。

| 文件 | 画面 | 实测内容 |
| --- | --- | --- |
| `docs/screenshots/01_list_empty.jpg` | 首次启动空状态 | 「空间造物局 STUDIO」+ 虚线占位 +「＋ 新建第一份方案」 |
| `docs/screenshots/02_create_sheet.jpg` | 新建方案弹层 | 输入名称「宿舍·开学版」，三张底图卡片可选 |
| `docs/screenshots/03_editor_clean.jpg` | 编辑页无冲突 | 添加单人床/书桌/椅子/衣柜/置物架后「物件 5 · 无冲突」 |
| `docs/screenshots/04_conflict.jpg` | 冲突状态 | 书桌拖到床上：红色虚线 +「!」角标 +「● 冲突 1」+ 横幅 |
| `docs/screenshots/05_selected_rotate.jpg` | 选中 + 手柄 + 旋转 | 沙发选中态，四角白色缩放手柄、顶部 ↻ 手柄，连点两次 ↻15° 到 30° |
| `docs/screenshots/06_auto_resolved.jpg` | 自动避让后无冲突 | 书桌移到北墙、沙发移到左下，「无冲突」 |
| `docs/screenshots/07_list_three.jpg` | 列表 3 份方案 | 宿舍·开学版（6 件）、社团招新展位（2 件）、沙龙围坐（2 件）+「继续编辑」卡片 + 真实缩略图 |
| `docs/screenshots/08_restart_restore.jpg` | 杀进程重启恢复 | `aa force-stop` 后重新打开，3 份方案仍在 |
| `docs/screenshots/09_continue_edit.jpg` | 重启后继续编辑 | 打开「宿舍·开学版」，拖动书桌后「已自动保存 23:43」且无冲突 |
| `docs/recording/demo.mp4` | **真实录屏（1 分 03 秒，1260×2720，15fps，H.264）** | 空列表 → 新建并输入名称 → 添加 5 件物件 → 拖书桌到床上产生冲突 → 自动避让 → 撤销（冲突恢复）→ 重做（无冲突）→ 返回列表 → 杀进程回桌面 → 重启恢复 → 继续编辑拖动书桌 |

录屏录制方式：在模拟器上按上述顺序真实操作，同时以约 1.55 帧/秒连续抓取设备屏幕（`snapshot_display`），事后按真实时间轴用 ffmpeg 以 15fps 编码为 mp4（无配音，纯屏幕录制）。

- 录屏文件：`docs/recording/demo.mp4`
- 截图目录：`docs/screenshots/`（01 ~ 09 共 9 张）
- 手工验收 12 项实测结果见 [docs/测试报告.md](docs/测试报告.md) 第 6 节（M-06 边界拖动与重命名/删除等个别子项由单元测试覆盖，其余均在模拟器实测）。

---

## 6. 自动化测试

- 共 **29 条**本地单元测试，全部通过（0 失败 / 0 错误），覆盖 **正常 8 / 边界 14 / 异常 7**，远高于「至少 6 条」的要求且覆盖正常、边界、异常三类。
- 运行方式：见 3.2 第 2 步；或在 DevEco Studio 中右键 `entry/src/test` → Run。
- 测试文件：

| 文件 | 说明 | 数量 |
| --- | --- | --- |
| `entry/src/test/LayoutEngine.test.ets` | 几何（SAT、旋转、边界、缩放、角度、吸附） | 10 |
| `entry/src/test/WorkspaceService.test.ets` | 方案与编辑业务、撤销重做事务、异常路径 | 12 |
| `entry/src/test/Persistence.test.ets` | 保存 / 重启恢复 / 损坏与脏数据容错 | 7 |
| `entry/src/test/List.test.ets` | 套件入口 | — |

- 本次运行结果：`Tests run: 29, Failure: 0, Error: 0, Pass: 29, Ignore: 0`
- 证据文件：`docs/test-evidence/unit-test-result.txt`、`docs/test-evidence/coverage.log`
- 用例明细与需求追踪矩阵：见 [docs/测试报告.md](docs/测试报告.md)

**测试可运行的关键设计**：`WorkspaceService` 依赖抽象接口 `KVStore` 而不是 Preferences，单测用 `MemoryKVStore` 注入内存存储并可 `corrupt()` 模拟磁盘损坏；几何/布局/历史全部为无 UI 依赖的纯函数或纯类，因此 29 条测试全部可在主机侧秒级执行。

---

## 7. 项目结构

```
SpaceAtelier/
├── AppScope/
│   ├── app.json5                         # bundleName: com.example.spaceatelier / 应用名：空间造物局
│   └── resources/base/element/string.json
├── entry/
│   ├── build-profile.json5               # 模块构建配置（含 ohosTest target）
│   ├── oh-package.json5
│   └── src/
│       ├── main/
│       │   ├── module.json5              # entry 模块、EntryAbility、deviceTypes
│       │   ├── ets/
│       │   │   ├── entryability/EntryAbility.ets
│       │   │   ├── pages/Index.ets               # 入口：存储初始化、页面切换、返回键
│       │   │   ├── common/Theme.ets              # 主题色、ViewTransform、命中/留白常量
│       │   │   ├── model/Models.ets              # 领域模型与 DTO
│       │   │   ├── data/Catalog.ets              # 3 底图 + 10 物件配置
│       │   │   ├── engine/Geometry.ets           # 坐标/碰撞/边界/缩放/旋转/吸附
│       │   │   ├── engine/LayoutEngine.ets       # 冲突扫描、空位搜索、网格吸附
│       │   │   ├── engine/HistoryManager.ets     # 撤销/重做栈
│       │   │   ├── storage/KVStore.ets           # KV 接口 + 内存实现
│       │   │   ├── storage/PreferencesKVStore.ets# Preferences 适配
│       │   │   ├── storage/SchemeRepository.ets  # JSON 序列化、校验、容错
│       │   │   ├── service/WorkspaceService.ets  # 统一业务入口
│       │   │   └── view/
│       │   │       ├── CanvasPainter.ets         # 画布绘制（底图/物件/手柄/冲突/缩略图共用）
│       │   │       ├── SchemeThumb.ets           # 缩略预览组件
│       │   │       ├── SchemeListPage.ets        # 列表页 + 新建/重命名弹层
│       │   │       └── EditorPage.ets            # 编辑页 + 手势 + 工具栏 + 停靠面板
│       │   └── resources/                        # 字符串、颜色、图标、页面路由
│       ├── test/                                 # 本地单元测试（29 条）
│       └── ohosTest/                             # 设备侧测试模板（未使用）
├── docs/
│   ├── 软件需求说明书.md
│   ├── 测试报告.md
│   ├── test-evidence/
│   │   ├── unit-test-result.txt                  # 29 条 pass 日志摘录
│   │   └── coverage.log                          # 原始运行日志
│   ├── screenshots/                              # 9 张真实模拟器截图（01_list_empty.jpg ~ 09_continue_edit.jpg）
│   └── recording/demo.mp4                        # 真实操作录屏（1 分 03 秒，1260×2720）
├── hvigor/hvigor-config.json5
├── build-profile.json5
├── oh-package.json5
└── README.md
```

### 核心业务规则速查

| 规则 | 值 / 行为 |
| --- | --- |
| 坐标单位 | 厘米（cm）；原点为房间左上角；物件存中心点 |
| 物件最小尺寸 | 20 cm（缩放按钮与角点拖拽均受限） |
| 房间最大约束 | 旋转后的 AABB 必须完全位于 `[0,width]×[0,height]`；越界即钳制并 `clamped=true` |
| 网格吸附 | 移动 5cm；旋转 15°；可在工具栏「吸附」开关切换 |
| 冲突判定 | SAT，4 条分离轴，穿透深度 > 0.05cm 才算重叠；贴边/留间隙不算 |
| 空位搜索 | 10cm 步进枚举候选点，按到偏好点（默认房间中心 / 物件原位置）距离升序取首个不重叠点 |
| 撤销栈 | 快照式，上限 50；手势事务期间禁止撤销/重做；无变化不入栈 |
| 方案上限 | 20 份；名称 1–20 字；按 `updatedAt` 倒序 |
| 冲突时的自动避让 | 依次取冲突对中的 `bId` 移向最近空位，最多 60 轮；一次可撤销修改 |
| 持久化键 | Preferences 实例 `space_atelier_prefs`，键 `space_atelier_store_v1`，值 JSON（version=1） |
| 存档容错 | 损坏 → 空数据 + `wasRecovered=true` + Toast；局部脏数据 → 过滤后保留合法部分 |

---

## 8. GitHub 协作与提交

- 仓库结构为「每组一个仓库」，本工程根目录即仓库根目录（README、docs、entry 同级）。
- 独立学生模式：所有提交使用本人 GitHub 账号（`git config user.name / user.email` 需设置为本人信息）。
- 本地已完成 `git init` 与提交；推送到 GitHub：

```bash
# 在 SpaceAtelier 目录下（Git Bash / PowerShell 均可）
git remote add origin https://github.com/<你的用户名>/<仓库名>.git
git branch -M main
git push -u origin main
```

- 建议提交记录（如尚未推送可直接沿用）：
  1. `docs: 需求说明书与项目初始化`
  2. `feat(model,data): 领域模型、底图库与物件库`
  3. `feat(engine): 几何碰撞、边界约束、布局搜索与历史栈`
  4. `feat(storage,service): Preferences 仓储、容错恢复与工作区服务`
  5. `feat(view): Canvas 画布渲染、手势编辑页与方案列表页`
  6. `test: 29 条本地单元测试（正常/边界/异常）`
  7. `docs: README、测试报告与测试证据`

> 若 `.git` 尚未生成（本机无 git 环境时）：安装 Git 后在 `SpaceAtelier` 目录执行 `git init && git add -A && git commit -m "feat: 空间造物局完整实现"` 即可。

---

## 9. 常见问题

| 问题 | 解决 |
| --- | --- |
| 构建时报 `spawn java ENOENT` | `JAVA_HOME` 指向 `DevEco Studio\jbr`，并把 `jbr\bin` 加入 `PATH`（见 3.2） |
| 单测报 `@ohos/hypium` 无法解析 | 先在工程根目录执行 `ohpm install --all` |
| DevEco 打开后预览器提示存储失败 | 预览器不支持 Preferences 时已自动降级内存存储，属预期；请在模拟器/真机验证持久化 |
| Android/HarmonyOS 手机安装失败 | 需在 DevEco 中配置自动签名，且设备系统为 HarmonyOS 5.0.5 及以上 |
| 如何确认杀进程恢复 | 编辑后返回列表（已自动保存）→ 多任务上滑杀掉 → 重新打开 → 打开方案核对物件数量与位置 |
| 如何跳过签名只看界面 | 打开 `pages/Index.ets` 点击右侧 Previewer 预览（无法演示真实持久化与杀进程恢复） |