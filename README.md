# 像素家园 | PixelHome

《溪桥小镇》v0.5.0 从晴川里银杏路 7 号的红瓦小屋开始。布置 36 款家具与摆件，在四个楼层间穿行，沿街逛店或过桥去书屋。进度保存在本机，可完全离线游玩。

**[GitHub 已发布版本](https://github.com/Ztp43/PixelHome/releases/latest)** · [操作说明](使用说明.txt)

![溪桥镇晴川里，喷泉北侧的红瓦小楼是你的家](docs/screenshots/town.png)

![沿靠墙楼梯上楼](docs/screenshots/stairs.png)

![春日小屋](docs/screenshots/spring.png)

| 家园楼层 | 冬夜卧室 |
| --- | --- |
| ![楼层选择和微缩户型图](docs/screenshots/levels.png) | ![二楼窗外的雪景](docs/screenshots/winter.png) |

## 试玩

下载标有 Windows-x64 的发布包，完整解压后运行 PixelHome.exe，保留同目录下的 PixelHome.pck。详细操作见 [使用说明](使用说明.txt)。发行包不依赖 Godot 编辑器，源代码包不含游戏引擎。

按 **M** 或点击住址牌出门。点击建筑会自动沿街走到门口并进入，也可用 WASD 或鼠标点地面行走，到门口按 **E**。右键中止行走，按 **M** 或 **Esc** 返回原楼层。门牌固定，各楼层共用这个住址。未标记的民居只作街景。

| 溪桥镇 · 晴川里 | 地点 | 可以做什么 |
| --- | --- | --- |
| 银杏路 7 号 | 我的家 | 回到上次离开的房间 |
| 银杏路 3 号 | 家具商店 | 选购家具 |
| 钟楼街 1 号 | 钟楼广场 | 查看每日委托 |
| 风铃巷 5 号 | 手作工坊 | 用木材和布料制作家具 |
| 石桥湾 2 号 | 河畔书屋 | 翻看收藏图鉴 |

默认进入漫步模式。WASD 按屏幕方向行走，鼠标左键点击地面会自动绕路，按键可以接管。单击右键或 Esc 可停止。Tab 切换漫步与布置，选择仓库物件也会进入布置。原有装修存档兼容，角色位置只在本次游戏中保留。

在漫步模式下点家具或走近后按 E，可坐下、读书、午睡、看电视。按 J 看当天的五项委托。完成后自动结算，奖励可在家具商店和手作工坊中解锁六件新家具。图鉴支持查来源和直接摆放。

按 B 进入建造。扩建按新增格数收费，支持直线建墙、矩形框房和门窗、地板、墙纸、挂饰。按住 Shift 点击地板或墙纸可整间铺设。工坊内再次按 B 查看完整房屋。按 Enter 结算，Esc 取消。土地永久保留，付费建材可全额退还，建筑草稿独立撤销。

按 F 或点击楼梯选择楼层。二楼、阁楼、地下室各自从 5×5 格起步，首次开通每层 100 金币。阁楼需先开通二楼。小人会自动走到入口，沿十级石阶上下楼。走近楼梯时按 Esc 或 WASD 可中止，上楼期间按 Esc 可原路折返。上楼走到顶端时换层，下楼先换到目标楼层，再从梯顶走到入口。只在首次换到新楼层时结算。楼层之间共享金币、仓库及每日委托。通过仓库可以将家具搬到当前楼层，随桌摆件跟随承载家具移动。

新楼梯的顶端贴着房间最高的墙角，沿左上墙向左下方延伸。按 F 选「贴左上墙」可将已有楼梯移回这个位置。想选其他位置时，点击「移动本层楼梯」。梯身占沿墙连续三格，底部另留一格入口。选择显示绿色预览的入口，若有多个可用方向，按 R 切换，点击放置。外墙和室内隔墙都能安装扶手，不能占用门窗、家具、地毯或挂饰。扩建时整座楼梯会随完整外墙平移。

左上角天气按钮可以预览春日樱花、夏雨、秋林和冬雪。默认根据本机日期模拟四季与天气。预览不改变每日委托，关闭游戏后自动恢复跟随日历。

首次运行优先读取 home_v5.json。缺少新版进度时，依次查找旧版 home_v4.json、home_v3.json、home_v2.json、home.json。第一次有效保存生成独立的 home_v5.json，保留原存档。尚无楼梯的旧存档优先使用左上墙角。若初始龟背竹挡住台阶且旁边有空位，会将它移到梯旁。升级时若一楼楼梯仍与 v0.4.1 自动选定的前沿位置吻合，会尝试将它移回左上角。新版保存后，手动调整的位置和方向会保留。两个版本此后的改动各自保存。存档目录为 %APPDATA%\PixelHome\saves。

## 从源码运行

1. 使用 Godot 4.8 stable 标准版导入 project.godot，等待资源导入完成。
2. 按 F5 运行。兼容性渲染器使用 OpenGL，界面使用本机中文字体。
3. 需要 Windows 独立包时，在编辑器中安装对应版本的导出模板。使用 Windows 预设导出，并附上 LICENSE、licenses 和使用说明.txt。保留导出的 PCK 和引擎所需文件。

在仓库根目录的命令行也可以运行下面的步骤。若没有将 Godot 添加至 PATH，请换成自己的可执行文件路径。

```powershell
godot --headless --path . --import
godot --headless --path . --script res://tests/test.gd
godot --headless --path . --script res://tests/test_building.gd
godot --headless --path . --script res://tests/test_floors.gd
godot --headless --path . --script res://tests/test_stairs.gd
godot --headless --path . --script res://tests/test_town.gd
godot --path . --resolution 1440x900 -- --test-ui
New-Item -ItemType Directory -Force -Path ../release/PixelHome
godot --headless --path . --export-release Windows ../release/PixelHome/PixelHome.exe
```

逻辑测试使用隔离的测试存档，覆盖碰撞、层级、旋转、收纳、撤销、存档与恢复。窗口测试使用内存布局，模拟鼠标事件，检查所有卡片和页签，运行后自动退出。可选设置 PIXEL_TEST_DIR 到一个空的测试目录输出 PNG。

## 修改游戏

- ui/town.gd 沿用室内的寻路和角色动画。地图与道路均读取 art/town.json。修改街道或建筑后运行 `node tools/draw.cjs --town`，重新生成 art/town.png 四季图集。Windows 导出预设中包含地图数据。

- home.gd 管理家具目录、初始布局、摆放校验、遮挡顺序、历史记录和存档。保留 v1/v2 编号与归属，兼容 v3 的可变户型及墙段坐标。v4 保存每层独立的建筑、楼梯和家具布置，跨楼层检查重复物品。v5 增加楼梯朝向和支撑墙方位。
- building/floor_plan.gd 按格与格边保存建筑数据。格边起点为 (x,y)，轴 0 沿 x，轴 1 沿 y。墙段记录结构和正反两侧饰面。v3 的价格编号不可改价，未来新价应分配新编号，以保存旧建材的实际成本。
- building/build_session.gd 将每次拖动作为一条可撤销的草稿操作。最终按新增土地和材料净变化一次性结算。写入失败回退，确认后清空旧布局撤销记录。
- 每层地块上限 4096 格，外接矩形上限 65536 格，以限制双倍寻路网格的内存占用。通路检查先划分结构房间，再验证扣除家具后是否存在覆盖全部房间的可行路径。未购买内院不可通行。
- rendering/house_renderer.gd 动态绘制模块化房屋、门和昼夜光线。ui/build_panel.gd 负责建造工具交互。ui/floor_panel.gd 处理楼层地图和换层动作。rendering/stairs.gd 按相同的台阶尺寸绘制梯身、计算落脚位置和点击范围。rendering/seasons.gd 按本机日期和每六小时一个时段生成天气，景色预览不会写入存档。
- activities.gd 根据家具朝向和可达的空格选互动位置，抵达后才结算日常。collection.gd 处理委托、金币、材料、购买与制作。journal.gd 绘制家园手册并处理页面交互。
- game.gd 负责等距投影、图集裁剪、交互模式、角色动画、摆放预览和中文界面。
- resident.gd 负责连续移动、AStarGrid2D 寻路、拐角检测和手动接管。装修变化自动更新障碍，地毯不挡路。小人的脚底占地参与家具遮挡排序。
- tools/character.cjs 生成角色图集。每格 40×76，落脚点为 (20,70)，每行依次为三个站姿、八个步态、三个坐姿帧。八行按从朝下开始的顺时针方向排列。
- art 下的 PNG 已随源码提供。tools/draw.cjs 是原始像素绘制程序，使用 Node.js 22.15 以上运行 node tools/draw.cjs 可离线重新生成图像。正常游戏和导出都不需要 Node.js。
- 坐标单位为格，菱形宽 64 高 32。家具以矩形占地中心为基点。桌面摆件附着到承载物局部槽位，墙饰吸附在墙段和高度档位。
- tools/architecture.cjs 生成地面、墙体、门窗及灯光图集。家具图集采用两倍采样精度。每种家具当前仅有一件，壁饰每段限一件，撤销记录仅在本次运行中保留。日常按本机日期刷新，时间倒退不会重置奖励。没有网络功能。

## 授权

项目原创代码、绘图程序及其生成的房间、家具、图标按 [MIT](LICENSE) 授权。引擎与第三方组件仍遵循各自的许可，见 [Godot 许可](licenses/GODOT_LICENSE.txt) 及 [第三方声明](licenses/GODOT_COPYRIGHT.txt)。不附带系统字体、第三方游戏素材或外部家具包。
