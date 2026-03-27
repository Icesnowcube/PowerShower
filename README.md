# PowerShower

在 macOS 状态栏显示当前电源功率（W）。

## 功能

- 状态栏实时显示当前功率（每 3 秒刷新一次）
- 点击状态栏图标可查看电压、电流、更新时间
- 无 Dock 图标（菜单栏常驻）

## 数据来源与说明

程序通过 `ioreg -r -c AppleSmartBattery -a` 读取：

- `InstantAmperage`（mA）
- `Voltage`（mV）
- `ExternalConnected`
- `AdapterDetails.Watts`（适配器协商上限）

功率计算公式：

`Power(W) = InstantAmperage(mA) * Voltage(mV) / 1_000_000`

说明：

- 这是电池侧的实时功率，通常能反映当前充/放电功率。
- 接电状态下它可用于观察输入趋势，但不一定等于墙插侧的精确功率。

## 构建与运行

```bash
chmod +x ./build.sh
./build.sh
open ./dist/PowerShower.app
```

## 开机自启（可选）

可手动将 `dist/PowerShower.app` 添加到：

- `系统设置 -> 通用 -> 登录项 -> 登录时打开`
