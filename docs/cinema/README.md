# Cinema 赛段实机预览

[四条赛段改造前后对照](before-after.jpg) · [八台车近景](fleet.jpg) · [雾杉高地制动实拍](braking.jpg)

![四条赛段的跟车视角与仪表主题](stages.jpg)

| 赛段 | 仪表色 | 路景 |
| --- | --- | --- |
| 夕照松岭 | 暖金 | 低角度夕照、林地、木屋和碎石路 |
| 晴岬海岸 | 海绿 | 海面反光、灯塔、沥青和护栏 |
| 雾杉高地 | 冰蓝 | 山谷雾层、潮湿车辙、崖壁碎石和观景台 |
| 赤岩峡谷 | 珊瑚橙 | 风化砂岩、砾石和沙地 |

跟车仪表和座舱联动换色。进度、计时和检查点底板向画面中央淡出，小地图保留路线描边。停车按键、分段成绩和待命的驾驶辅助提示使用半透明底色。辅助系统介入时恢复实色高亮。

八台车保留原有 GLB 车身和物理参数，增加轮圈、轮拱、灯组、玻璃、清漆和座舱细节。天空和路面素材见[素材来源](../ASSET_CREDITS.md)。对照图左列来自 `9a8425f`，右列来自相同赛段位置的新版跟车视角。

## 光效设置

Forward+ 默认开启局部体积雾、Bloom 和屏幕空间环境光遮蔽。海岸和高地还有屏幕空间反射。在画面设置中启用「简化画质」可关闭这些效果、刹车灯光斑和路面溢光，保留制动时亮起的灯组。其他渲染器也采用简化光照。

单独关闭「镜头光斑」仍会保留路面的红色溢光。赛后即时回放从内存读取制动输入，个人幽灵存档仍使用原有的 v1 帧格式，不保存制动数据。

## 复现实拍

使用 Godot 4.7.2，在仓库根目录运行。脚本为每个进程使用独立测试档案，截图写入 `logs/cinema/`。静态截图固定显示 118 km/h、4 挡和右弯路书，以便比较不同光线下的可读性。加上 `--fleet` 拍摄另外四台车，或用 `--single misty_highlands` 指定赛段。

```sh
godot --path . --audio-driver Dummy --fixed-fps 20 --script res://scripts/dev/cinema_capture.gd -- --test-defaults --braking --cockpit --stopped --1080
```

行驶模式用虚拟手柄自动驾驶，每个赛段拍摄 4 秒，途中施加一次制动。HUD 读取实际车辆数据，脚本另存制动时的赛后回放截图。以下命令生成 16 秒无声视频。

```sh
godot --path . --audio-driver Dummy --fixed-fps 30 --script res://scripts/dev/cinema_capture.gd -- --test-defaults --drive
ffmpeg -framerate 30 -i 'logs/cinema/drive/%04d.jpg' -frames:v 480 -c:v libx264 -preset fast -crf 18 -pix_fmt yuv420p -movflags +faststart logs/cinema/cinema-drive.mp4
```
