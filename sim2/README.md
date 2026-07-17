# sim2 — 数据驱动的镜面运动仿真

纯 Python 复刻的镜面运动闭环仿真。控制系统逐位移植自固件
`zu5ev_spad/vitis/real-time/src/motion_compute/`（loop.c、motion_compute.c、
plan.c 的编译期数学），物理模型移植自 `sim/test_motion_compute.cpp` 的
plant 模型。与 `sim/` 里链接真实 C 固件的参考仿真不同，这里的 **plan 和物理
参数全部来自用户提供的 YAML 文件**，改任何参数都不需要编译器。

## 保真度

`validate.py` 会构建并运行 `../sim` 的 C++ 参考仿真（链接真实固件源码），
对全部 6 个固件 profile 各跑 4 秒，并要求两边的轨迹日志在打印精度
（每行每列 %.9g）下 **逐位一致**。做到这一点靠的是：

- 固件里的 float 运算在这里全部用 numpy float32 逐个操作复刻
  （PD 反馈、biquad 输出滤波器、速度缩放）；
- double 运算保持与 C 相同的表达式结合顺序（plan 插值、plant 积分、
  plan.c 的编译期常量推导）；
- 2⁻³² s 定点时间、`cycle_scale` 的 uint64 回绕运算、各处整数截断
  按 C 语义逐条移植。

```
$ python3 validate.py
profile 1 (100deg_20fps                ): OK, 200000 rows bit-identical
...（6 个 profile 全部一致）
PASS: the Python port reproduces the firmware bit for bit
```

## 用法

依赖：Python 3.10+、numpy、pyyaml；出图需要 matplotlib。全部是 Ubuntu
常见自带包，无需 scipy。

```bash
# 跑一个仿真：plan + 物理参数 → 统计 + 轨迹 TSV（格式与 C 版完全相同）
python3 run_sim.py --plan configs/plan_100deg_20fps.yaml \
    --physical configs/physical_100deg.yaml

# 常用选项
#   --duration 8      仿真时长（0.5..30 s，默认 4；统计只覆盖后半段）
#   --out DIR         输出目录（默认 ./out）
#   --log PATH        指定 TSV 路径
#   --json            统计以 JSON 输出（便于脚本/网页调用）
#   --plot            另存整程概览 + 稳态放大两张 PNG

# 与 C 固件参考做位级对照（需要能编译 ../sim，即 gcc/g++）
python3 validate.py
```

一次 4 秒仿真约 2 秒跑完。轨迹 TSV 与 `sim/` 的格式一致，`sim/plot_motion.py`
等既有工具可以直接复用。

## 网页 UI（本地交互）

```bash
python3 server.py              # 启动并自动打开 http://127.0.0.1:8000/
python3 server.py --port 9000 --no-open
```

- 左侧选择示例、上传自己的 plan / physical YAML，或直接在文本框里编辑；
  右侧输出统计表和交互图表（整程位置包络、稳态位置/速度/电压，鼠标悬浮
  显示逐点数值），并提供轨迹 TSV 下载。
- **检查 plan**：只构建轨迹表（端点、总时长、隐含帧率、起始位置），
  不运行仿真，用来快速核对 plan 参数。
- **运行仿真**：完整闭环仿真，输入会存入浏览器 localStorage，刷新不丢。
- 页面右上角的「参数与公式」（`/docs`）是一个独立文档页：plan / physical
  YAML 全部可调参数、plant 物理公式和控制器公式，中/日/英三语切换。
- 纯标准库实现，仅监听 127.0.0.1，数据不出本机；亮/暗主题跟随系统；
  URL 加 `?autorun` 可在打开页面后自动运行一次当前配置。

## 单独拿走用

sim2 是自包含的：把整个文件夹拷到任何地方，CLI 和网页 UI 都能直接跑
（configs/、web/ 都在文件夹里，代码只用相对自身的路径，运行期不读仓库
其他文件）。`out/`、`build/`、`__pycache__/` 是运行产物，不必拷贝。

唯一的例外是 `validate.py`：位级对照需要编译运行 `../sim` 的 C++ 参考，
进而需要 `zu5ev_spad/` 固件源码和 gcc。在仓库外运行它会打印提示并退出；
需要时用 `--sim-dir` 指向一个完整 checkout 的 sim/ 目录。

位级一致性是在 Python 3.10 + numpy 2.2.6 上验证的（float32 复刻依赖
numpy 的标量提升规则）；升级 numpy 大版本后想确认仍然位级一致，回仓库
跑一次 `validate.py` 即可。

## 输入文件格式

### plan YAML（轨迹计划）

对应 plan.c 里的编译期参数。`type: constant`（两端 bounce + 恒速段，
对应 DEFINE_PLAN_CONSTANT）：

| 键 | 含义 |
|---|---|
| `type` | `constant` 或 `slow_center` |
| `half_bounce_duration_s` | 单个恒 jerk 反转段时长（s） |
| `entire_duration_s` | 单程总时长（s），一去一回是它的 2 倍 |
| `bounce_start_deg` | bounce 起点角（°），直线段从 −该角到 +该角 |
| `gain_position_v_deg` | 位置环增益 Kp（V/°） |
| `gain_speed_v_s_deg` | 速度误差增益（V·s/°） |
| `center_speed_rad_s` | *仅统计用*：中心 ±7.5° 线性度的参考速度 |
| `frame_duration_ms` | *仅统计用*：目标帧时长 |

`type: slow_center`（中心慢速段 + jerk/加速度/jerk 过渡，对应
PLAN_10_FPS_SLOW_CENTER）在上表基础上增加：

| 键 | 含义 |
|---|---|
| `transition_jerk_duration_s` | 过渡里恒 jerk 段时长（s） |
| `transition_acceleration_duration_s` | 过渡里恒加速度段时长（s） |
| `const_slow_half_duration_s` | 中心慢速段的一半时长（s） |
| `slow_top_deg` | 慢速段从中心到端点的角度（°） |

注意 YAML 科学计数请写成带小数点的形式（`6.3e-3`、`100.0e-3`），
不带小数点的 `1e-3` 会被 YAML 1.1 当成字符串。

固件 6 个 profile 的对应配置都在 `configs/` 里，可当模板复制修改。
增益上，恒速 profile 用松跟随（2.5 V/°，19.845e-3 V·s/°，对应固件的
0.1× 和 0.315×），slow_center 用全增益（25.0 / 63.0e-3）。

### physical YAML（物理参数）

plant 模型，对应 `sim/test_motion_compute.cpp` 的 `plant_t`：

| 键 | 含义 | 100° 默认 | 120° 默认 |
|---|---|---|---|
| `bumper_asymptote_deg` | 磁性缓冲器位置（°） | 32.0 | 37.0 |
| `moment_of_inertia_kg_m2` | 转动惯量（kg·m²） | 3.15e-5 | 5.0e-5 |
| `bumper_torque_factor_nm_rad3` | 缓冲器力矩系数（N·m·rad³，∝1/角³） | 2.0e-4 | 同 |
| `resistance_ohm` | 线圈电阻（Ω，含开关与走线） | 6.3 | 同 |
| `inductance_h` | 线圈电感（H） | 3.15e-3 | 同 |
| `kv_rad_s_v` | 电机速度常数（rad/(s·V)） | 31.5 | 同 |
| `initial_position_rad` | 初始角（rad，偏离中心以免瞬间找到 Z） | 0.16 | 同 |

`bumper_asymptote_deg` 和 `moment_of_inertia_kg_m2` 必填，其余键可省略
（取上表默认值）。两个文件里出现未知键都会直接报错（防拼写错误）。

## 代码结构

```
sim2/
├── run_sim.py            CLI 入口
├── server.py             本地网页 UI 服务（标准库 HTTP + JSON API）
├── web/index.html        单文件前端（无外部依赖，canvas 交互图表）
├── validate.py           与 C 固件参考的位级对照
├── configs/              6 个固件 profile + 2 套硬件的示例 YAML
└── mirror_sim/
    ├── firmware.py       固件常量 + LOOP_CONFIG（motion_compute_internal.h）
    ├── plan.py           plan 构建器：高层参数 → endpoints 表（plan.c）
    ├── controller.py     状态机 + plan 插值 + PD/biquad 环（motion_compute.c, loop.c）
    ├── plant.py          物理模型：RL 线圈、惯量、磁缓冲（test_motion_compute.cpp）
    ├── simulate.py       闭环运行器 + TSV 读写
    ├── stats.py          帧率/幅度/线性度/功率等统计（compute_stats 移植）
    ├── plotting.py       概览与稳态放大 PNG
    └── config.py         YAML 加载与校验
```

## 移植时的关键坑（改固件时同步这里）

- 控制输出有**一拍延迟**：本拍测量算出的电压下一拍才生效
  （simulate.py 的循环顺序不能动）。
- `cycle_scale` 用 `wall_clock_ns_start` 把半周期锁相到墙钟整分数，
  DOWN_RAMP 相位加 2⁶³；extra 钳位在 ±0x10000000。
- before-Z 只有整个开环周期结束且 z_found 才进入闭环，起始斜坡只开
  速度环（位置增益 0）。
- 编码器 2048 counts/°，DAC 一个 count = 2.5·2⁻¹⁶·20 V，输出钳位
  ±13107 counts（±10 V）。
