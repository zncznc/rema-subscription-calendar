# Rema 订阅日历 (Flutter)

跨平台订阅日历 App（Android + iOS），复刻 iOS 应用 Rema 的界面与动画（含 Rema 卷轴翻页 + 延迟逐位柔边滚轮 + 无缝外凹白环气泡卡片，以及可切换的 Material 3 原生动效模式）。

> 本仓库不包含任何个人订阅数据，首次安装仅加载通用示例订阅，可通过 JSON 文件或剪贴板一键导入/备份自己的数据。

## 功能
- 纯白底螺旋装订环月历，续费日品牌图标同日叠放，今天黑圆，已扣费绿点
- 顶部本月剩余待付大字、左上角人民币估算胶囊（多币种实时汇率换算与动效风格切换）、右上角买断软件入口
- 下方「即将续费」同日合并并支持展开，下方「全部订阅」
- 支持 JSON 一键导入 / 备份（文件选择或剪贴板粘贴/复制）与本地持久化

## iOS 自签安装（BariStore / AltSource 直连）
- **BariStore / AltSource 订阅源 URL**：
  `https://github.com/zncznc/rema-subscription-calendar/releases/latest/download/apps.json`
- **直链未签名 IPA 下载 URL**：
  `https://github.com/zncznc/rema-subscription-calendar/releases/latest/download/RemaCalendar-unsigned.ipa`

推送到 `main` 分支（或在 Actions 手动触发）后，GitHub Actions `macos-15` 会自动构建未签名 IPA、生成 `apps.json` 并发布最新 Release。

## JSON 一键导入格式
在 App 内点击「导入 / 备份」即可从 `.json` 文件或剪贴板导入以下格式（将替换当前列表）：

```json
{
  "rates": { "USD": 7.2, "HKD": 0.92, "EUR": 7.8, "GBP": 9.1, "JPY": 0.046 },
  "subscriptions": [
    {
      "name": "Example Cloud",
      "amount": 9.99,
      "currency": "USD",
      "cycleMonths": 1,
      "anchorDate": "2026-12-26",
      "startsOn": null,
      "color": "#0e7490",
      "letter": "E",
      "note": "示例备注"
    }
  ],
  "lifetime": []
}
```
- `anchorDate`：最近一次或下一次扣费日，按 `cycle`（`weekly`/`monthly`/`quarterly`/`yearly`）或 `cycleMonths`（`1`/`3`/`12`）推算后续日期。
- `startsOn`：可选生效起始日（此前不计入待付），`null` 表示已生效。

## Android 本地运行（Windows）
```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```
