<p align="center">
  <img src="Docs/dayflow.png" alt="日序 DayFlow 桌面月历，显示冬至、元旦假期和三条示例日程" width="100%">
</p>

<p align="center">
  <a href="https://github.com/kairenchen123/DayFlow-for-Mac/releases/latest/download/DayFlow.dmg"><img src="Docs/download.svg" alt="下载 DayFlow.dmg" width="244" height="48"></a>
</p>
<p align="center">
  <strong>macOS 14+</strong>　 ·　 Apple 芯片与 Intel 通用　 ·　 <a href="https://github.com/kairenchen123/DayFlow-for-Mac/releases/tag/v0.1.4">v0.1.4 · 更新说明</a>
</p>
<p align="center">
  <a href="https://kairenchen123.github.io/DayFlow-for-Mac/">访问官网 · 体验日历</a>　 /　 <a href="#快速开始">快速开始</a>　 /　 <a href="#日常操作">日常操作</a>　 /　 <a href="#数据与隐私">数据与隐私</a>　 /　 <a href="#开发指南">开发指南</a>
</p>

## 日序 DayFlow

写到一半，想看下周四有没有空？点一下菜单栏里的日期，选中周四，当天的安排就在月历下方。双击空闲的那天，顺手把新约定记下来。

回到桌面，同一份日程还在。月历可以放在壁纸留白处，也可以只留下菜单栏里的小日历。**日序不占用 Dock，无需注册，离线也能用。**

| 桌面上的一个月 | 菜单栏里的一天 | 日期里的中国节令 |
| --- | --- | --- |
| 拖到顺眼的位置，调节底色、透明度和毛玻璃强度。 | 不用切换窗口就能查看空档、添加日程、设置提醒。 | 在公历下方看农历、节气与休班标记。选中冬至，还能读到节令小注。 |

### v0.1.4 · 让月历留在你选的桌面

从全屏应用滑回桌面时，月历现在默认随所在桌面一起滑入，减少切换时的闪烁。想在每个桌面都看到它？右击菜单栏日期图标，选「在所有桌面显示」。两种模式下，菜单栏小日历都随时可用。

## 快速开始

1. [下载 DayFlow.dmg](https://github.com/kairenchen123/DayFlow-for-Mac/releases/latest/download/DayFlow.dmg)，双击打开。
2. 把「日序」拖到 **Applications（应用程序）** 文件夹，完成后推出磁盘映像。
3. 从「应用程序」中打开「日序」。无需安装 Xcode 或其他依赖。

**从旧版升级**　先右击菜单栏日期图标，退出日序。把新版拖入「应用程序」并选择「替换」，再重新打开。系统可能再次请求日历权限。

**校验下载**　将 [DayFlow.dmg.sha256](https://github.com/kairenchen123/DayFlow-for-Mac/releases/latest/download/DayFlow.dmg.sha256) 与安装包放在同一目录，进入该目录运行 `shasum -a 256 -c DayFlow.dmg.sha256`。

> [!NOTE]
> 当前版本使用临时签名，未经 Apple 公证。若首次打开时提示无法验证开发者，请先核对[下载来源和校验文件](https://github.com/kairenchen123/DayFlow-for-Mac/releases/latest)。确认信任后，可按 [Apple 安全打开指南](https://support.apple.com/zh-cn/102445) 前往「系统设置 → 隐私与安全性」查看打开选项。

首次启动后，在屏幕顶部找到日期图标。想先试用，可以直接在本机添加日程，无需开放系统日历权限。

> [!TIP]
> 想先看看效果？退出日序后运行 `open "/Applications/日序.app" --args --demo`，就能看到封面里的三条示例日程。演示模式使用临时目录，不连接系统日历。退出后正常打开即可返回自己的月历。

## 日常操作

| 我想… | 可以这样做 |
| --- | --- |
| 查看或添加日程 | 单击日期查看，双击日期或点「＋」新建。单击已有日程可查看详情。 |
| 跨月查日期 | 点击顶部年月直接跳转，也可以点「今天」回到当天。 |
| 把月历拖到桌面另一边 | 按住年月右侧的六点手柄或星期栏拖动，松手即记住位置。如果手柄显示为锁，在「设置 → 外观」关闭「锁定组件位置」。 |
| 改变桌面显示范围 | 右击菜单栏日期图标，或进入「设置 → 外观 → 显示范围」。默认「仅在当前桌面显示」，月历跟着所在桌面滑动。选择「在所有桌面显示」可恢复跨桌面常驻，切换时可能短暂闪烁。 |
| 只用菜单栏 | 右击菜单栏日期图标，隐藏桌面组件。还可以在这里恢复位置、打开设置或退出。 |
| 让壁纸透出来 | 在「设置 → 外观」分别调整背景不透明度与毛玻璃强度。两者都设为零即可得到透明背景。 |
| 共享屏幕时隐藏标题 | 打开「隐藏日程标题」，月历中只显示「已安排」和时间。通知仍可能显示标题。 |

默认模式下，月历留在启动或恢复显示时所在的桌面，不记忆桌面编号。切换到其他桌面仍可使用菜单栏小日历。

桌面月历是随日序运行的原生窗口，直接在应用内显示或隐藏。无需从 macOS 小组件库添加。

## 数据与隐私

**默认保存在这台 Mac。** 本机日程以 JSON 存放在 `~/Library/Application Support/org.dayflow.calendar/events.json`。日序没有自建同步服务器。隐藏标题只改变界面显示，本机文件仍是明文。

**按需连接 Mac 日历。** 在「设置 → 日历同步」中选择「连接 Mac 日历」，授予完全访问权限后，可勾选要显示的日历并指定默认写入位置。之前的本机日程会保留在原处。

> [!IMPORTANT]
> 保存前看一眼「保存到」。选择系统日历后，新增、修改和删除都会通过 EventKit 写回对应账户。重复活动、邀请及复杂提醒请在 Mac「日历」中管理。

**提醒各有去处。** 本机日程使用 macOS 通知，全天提醒以当天 09:00 为基准。系统日历使用日历提醒，全天提醒以午夜为基准。需要持续响铃时，请另行在「时钟」中设置闹钟。

<details>
<summary><strong>农历、节气与放假安排覆盖哪些年份？</strong></summary>

2026 和 2027 年的农历月首、二十四节气取自香港天文台的[公历与农历对照表（2026）](https://www.hko.gov.hk/tc/gts/time/calendar/pdf/files/2026.pdf)和[2027 年对照表](https://www.hko.gov.hk/tc/gts/time/calendar/pdf/files/2027.pdf)。其他年份采用系统农历及节气近似算法，临近午夜的节气可能相差一天。

中国内地的「休」「班」标记目前覆盖 [2026 年](https://www.beijing.gov.cn/zhengce/zhengcefagui/202511/t20251104_4258873.html)和 [2027 年](https://chinajob.mohrss.gov.cn/h5/c/2026-11-09/635850.shtml)。未收录安排的年份不推算调休。

</details>

## 开发指南

准备一台运行 **macOS 14 或更高版本** 的 Mac，并安装带有 Swift 编译器的 Xcode 或 Command Line Tools。首次安装命令行工具可运行 `xcode-select --install`。

```sh
git clone https://github.com/kairenchen123/DayFlow-for-Mac.git
cd DayFlow-for-Mac
./build.sh
open "build/日序.app"
```

开发、测试和打包均在 `DayFlow-for-Mac/` 根目录进行。仅在 `site/` 维护官网源码，`build/` 用于存放本地构建产物。

运行 `./build.sh dmg` 可生成通用安装包 `build/DayFlow.dmg` 及其 SHA-256 校验文件。打包时始终使用临时签名，不读取本机的签名身份配置。

运行 `./build.sh test` 检查月历排布、节假日、跨日提醒、本机日程读写、桌面拖动边界和菜单栏弹窗定位。测试使用隔离的模拟数据。

运行 `./build.sh test-panel` 可在后台检查真实桌面窗口的层级、拖动区域、位置锁定与毛玻璃切换。测试不会切换桌面。检查过渡效果时，从全屏应用滑回桌面，观察月历与桌面图标是否一起出现。

| 目录 | 职责 |
| --- | --- |
| [Sources/App](Sources/App) | 应用生命周期、菜单栏、桌面窗口与多屏定位 |
| [Sources/Calendar](Sources/Calendar) | 公历、农历、节气和休班数据 |
| [Sources/Data](Sources/Data) | 日程模型、本机存储、EventKit 和通知 |
| [Sources/Views](Sources/Views) | 月历、日程编辑器和设置界面 |
| [Resources](Resources) · [Tools](Tools) | 应用配置和图标生成工具 |
| [Tests](Tests) | 可独立运行的回归测试 |
| [site](site) | 官网与交互预览，可直接打开 `index.html`，由 `gh-pages` 分支托管 |

<details>
<summary><strong>构建与本机签名</strong></summary>

不带参数的 `./build.sh` 按当前 Mac 的架构编译，生成的应用、图标和缓存都在 `build/` 中。默认使用临时签名，适合本机试用，未经公证。重新构建后，系统可能再次请求日历权限。

如果钥匙串中已有可用的代码签名身份，可以在本机设置环境变量 `DAYFLOW_SIGN_IDENTITY` 后运行 `./build.sh`，后续构建沿用同一身份。请将证书、私钥和本机配置保留在仓库之外。

</details>
