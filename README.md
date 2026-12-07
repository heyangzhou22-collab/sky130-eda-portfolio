# Sky130 RTL → GDS：四个设计的完整开源后端流程

用开源工具链（OpenLane 1.1.1 + SkyWater sky130A）从 Verilog 一路做到可看版图的 GDS，包含时序收敛实验与门级仿真验证。全部在一台 Windows 笔记本上通过 WSL2 + Docker 完成。

## 设计清单

| 设计 | RTL 规模 | 综合单元 | Die 面积 | 关键路径 | 约束 | WNS |
|---|---|---|---|---|---|---|
| `counter` 8 位计数器 | 8 DFF | 28 | 2231 µm² | 0.92 ns | 10 ns | 0 |
| `gcd` 8 位 GCD 状态机 | 16 DFF | 175 | 7692 µm² | 0.65 ns | 10 ns | 0 |
| `counter_uart` 计数器 + UART TX（115200 8N1） | 20 DFF | 181 | 8240 µm² | 0.93 ns | 10 ns | 0 |
| `counter_uart` @2 ns 压力测试 | 同上 | 181 | 8533 µm² | 5.42 ns（慢角） | 2 ns | **−3.42** |
| `counter_uart_tick` v3 @3.6 ns 收敛 | 同上 | 181 | 8434 µm² | 3.60 ns | 3.6 ns | **−0.07（收敛）** |

四个 100 MHz 设计均为 `flow completed`，DRC 0、LVS clean、天线 0。

## 时序收敛：从 −3.42 ns 到收敛

瓶颈是 `clk_cnt == 868−1` 的 16 位相等比较直接驱动 UART 状态机，压到 2 ns 后这条链在慢角要 5.42 ns。

| 版本 | 改动 | 2 ns 下 WNS | 慢角关键路径 | 建议周期 |
|---|---|---|---|---|
| v1 | 16 位比较直驱状态机 | −3.42 ns | 5.42 ns | 5.42 ns / 184 MHz |
| v2 | 高字节比较打拍 + 低字节比较 | −2.86 ns | 5.12 ns | 4.86 ns / 206 MHz |
| v3 | `tick_r <= tick`，状态机只吃寄存器 | −1.60 ns | 3.60 ns | 3.60 ns / **278 MHz** |
| v3 | 约束改成 3.6 ns | **−0.07 ns** | 3.60 ns | 收敛 |

**结论**：500 MHz 在 sky130 慢角物理上不可达——时钟树 0.67 ns + CLK→Q 0.85 ns 已吃掉 1.5 ns，单个 `or4_4` 在 slew 退化下就要 1.1 ns。这个设计的可达频率约 278 MHz，是实测出来的，不是估的。

## 门级仿真

用 iVerilog 12 + sky130 功能模型，同一激励分别跑 RTL 与综合后网表，逐拍比较 `tx`：

- 70,219 个时钟采样点（702 µs，8 帧 UART）
- `diff` 零差异，解码出的字节序列完全一致

脚本见 `sim/`。带 SDF 反标的时序门级仿真 iVerilog 跑不了（power-pin UDP 模型不支持），需 VCS/Questa。

## 目录

```
rtl/       四个设计的 Verilog
configs/   每个设计的 OpenLane config.tcl（CLOCK_PERIOD 等）
sim/       门级仿真 tb.v 与运行脚本
docs/      完整流程记录（含 STA 逐级延时分析）
images/    版图截图（全貌 / 局部 / 单元特写）
runs/      每个设计的 metrics.csv 与最终 GDS
```

`runs/` 里入库了两样可核对的东西：`reports/metrics.csv`（每个约 2 KB，上面所有表格数字的来源）和 `results/final/gds/*.gds`（KLayout 直接打开就能复现版图）。网表、SPEF、完整签核报告体积大，留在本地 `D:\芯片EDA\runs\`。

完整流程记录（含 STA 逐级延时分析、环境重装要点）见 [docs/流程说明.md](docs/流程说明.md)。

## 复现

```bash
docker run --rm \
  -v /path/to/pdk:/pdk \
  -v /path/to/designs:/openlane1/designs \
  -e PDK_ROOT=/pdk -e PDK=sky130A \
  -w /openlane1 efabless/openlane:latest \
  bash -lc "flow.tcl -design counter -overwrite"
```

设计目录里放 `config.tcl`（顶层名、时钟端口、时钟周期）和 `src/*.v` 即可。产物在 `runs/RUN_*/`：`results/final/gds/*.gds` 是版图，`reports/metrics.csv` 是全部量化指标。

## 环境

WSL2（Ubuntu 24.04）+ Docker 29.10.1 + OpenLane 1.1.1（Yosys 0.38 / OpenROAD / Magic / Netgen / KLayout）+ sky130A PDK（commit `bdc9412b…`，与 OpenLane 版本匹配）。PDK 版本与镜像不匹配时流程会直接退出，这是最容易踩的坑。

## 版图

三块设计各一张全貌（met5 电源干线 + met4 电源条 + met2 信号布线，青色是 IO pin）：

**counter** — 2231 µm²，134 个单元

![counter full](images/counter_full.png)

**gcd** — 7692 µm²，684 个单元

![gcd full](images/gcd_full.png)

**counter_uart** — 8240 µm²，689 个单元，右下能看到 UART 状态机多出来的布线密集区

![counter_uart full](images/counter_uart_full.png)

局部与单元特写（单个反相器/触发器的物理形状：绿色 diff、蓝色 nwell、红色 poly 栅）：

| counter | gcd | counter_uart |
|---|---|---|
| ![zoom](images/counter_zoom.png) | ![zoom](images/gcd_zoom.png) | ![zoom](images/counter_uart_zoom.png) |
| ![cell](images/counter_cell.png) | ![cell](images/gcd_cell.png) | ![cell](images/counter_uart_cell.png) |

## 许可

Apache License 2.0，见 `LICENSE` 与 `NOTICE`。之所以选 Apache-2.0 而不是 MIT：sky130 PDK、OpenLane、OpenROAD 全套工具链都是 Apache-2.0，许可证保持一致最省事；另外它带显式专利授权条款，硬件/EDA 场景比 MIT 更稳妥。

> 注意：仓库里的 RTL、配置、脚本、截图版权归作者；用到的 sky130 标准单元库和工具链版权归各自项目（同为 Apache-2.0）。如果以后要把这套东西写进论文或专利，许可证不影响署名权，但发表前建议和导师确认是否需要换更严格的条款。

## 相关仓库

- [stm32-imu-attitude](https://github.com/heyangzhou22-collab/stm32-imu-attitude) — STM32F103 + MPU6050 六轴采集与姿态解算，裸机 C，含硬件实拍与毫秒级时间同步


