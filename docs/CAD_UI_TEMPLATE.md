# XH-CAD Godot UI 模板

这套 UI 将设施拓扑图的舱室、连线、编号与图例语法，与早期航电显示器的高密度分栏、荧光状态色和刻度感组合起来。所有视觉均由 Godot `Control` 节点与 `_draw()` 矢量绘制完成：无渐变、无烘焙背景图，缩放时保持锐利。

## 入口与组件

- 运行主战斗场景后按 `U`，或点击顶部 `UI [U]`，可直接打开/关闭完整 CAD 模板。
- 按 `M` 或点击 `ENEMY CFG [M]` 打开敌方编成终端。
- 按 `E` 打开舰队装配，在舰船详情中切换巡洋舰/战列舰。
- `scenes/ui/cad_ui_template.tscn`：完整参考界面，可直接实例化或临时设为主场景预览。
- `scenes/ui/enemy_config_panel.tscn`：敌方编成界面的独立预览场景。
- `cad_ui_theme.gd`：TACTICAL CRT 纯色语义色板、字体、按钮、进度条与基础 StyleBox。
- `cad_panel.gd`：可嵌套面板；支持 `GRID`、`DIAGONAL`、`DOTS`、`CROSS` Hatch、角标和索引编号。
- `cad_icon_slot.gd`：武器、NPC、舰船、技能的矢量占位槽。
- `cad_alert_label.gd`：仅用于故障/危险状态的低频闪烁告警；普通信息保持静态。
- `cad_ui_factory.gd`：生成统一标题、分区和图标槽，避免页面各自复制样式。
- `cad_schematic.gd`：正交连线、节点房间、网格与准星构成的战术拓扑示例。

## 推荐父子结构

```text
Control (screen)
└─ MarginContainer (safe area)
   └─ VBoxContainer
      ├─ CADPanel (system header)
      ├─ HBoxContainer (work area)
      │  ├─ CADPanel (asset tree)
      │  ├─ CADPanel (primary play/data surface, expand fill)
      │  └─ CADPanel (object inspector)
      └─ CADPanel (quick slots)
```

把重要战场/地图放在中间的 `expand fill` 区域。左右栏用于选择与检查，底栏只保留高频槽位；技能说明、剧情和长文本继续放进按键打开的覆盖层。

## 颜色语义

| 颜色 | 用途 |
|---|---|
| #39FF14 / #00FF66 | 磷光在线、RTS 目标、就绪 |
| #00FFFF / #0099FF | 系统、导航、友军 |
| #FF3333 / #FF0000 | 告警、敌舰、敌对状态 |
| #FF00FF / #FFFF00 | 技能、模块、选中与注意 |
| #FFFFFF / #AAAAAA | 数据正文、栅格与次级信息 |

全部显示严格取自用户提供的 TACTICAL CRT 不透明纯色。没有透明叠色、颜色插值或渐变；背景固定为 `#050A0A`。层级依靠 1–2 px 线宽、纯色背景、Hatch 密度、缩进与编号建立。

故障闪烁只用于需要立即处理的红色告警。模板默认 0.55 秒明暗切换，避免让导航、读数或装饰线持续闪动。

## 舰型规则

- 巡洋舰：原始舰船数值、2 个武器槽。
- 战列舰：生命 ×1.8、速度 ×0.62、能量 ×2、能量回复 ×1.5、4 个武器槽。
- 同一武器可以在多个槽位重复安装；每个槽位有独立冷却计时。
- 默认敌我编成均为 2 艘巡洋舰 + 1 艘战列舰。

## RTS 独立目标

左键选中一艘舰船，或框选多艘舰船；在战场空白处右键即可为当前选择设置目标点。每艘舰船都保存独立目标：例如先给 A 下达目标 A，再选中 B 下达目标 B，两者会同时前往不同位置。抵达约 42 世界单位内后，该舰船自动返回自主编队行动。

## 替换图标占位

`CADIconSlot` 本身可继续保留作边框与 Hatch。将 `TextureRect` 作为它的子节点并设置全矩形锚点、`expand_mode = IGNORE_SIZE`、`stretch_mode = KEEP_ASPECT_CENTERED`，即可放入以后制作的贴图或舰船轮廓；建议四周留 8 px，不遮挡底部类别/编号文字。设置 `empty = false` 可去掉占位斜线。
