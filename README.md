# 貝貝豹 Windows 互動桌寵 | Baobao Desktop Pet

A lightweight Windows desktop companion built with PowerShell, WPF/XAML and C# interop. 即時互動桌寵：陪打字、眼神跟隨、小遊戲與煉金實驗。

![Baobao](baobao.jpg)

## Features

- 懸浮於 Windows 桌面、可拖曳、系統匣控制。
- 鍵盤動作同步、眼神跟隨、摸頭及閒置睡覺。
- 餵食蛋糕、材料合成、失敗動畫、果醬擦拭、星星布丁分裂、瓶裝陽華沿螢幕邊緣追光。
- 可選本機語音；預設不附官方音檔。

## Run

Windows 10/11，Windows PowerShell 5.1（STA / WPF）。下載並解壓縮整個儲存庫後，雙擊 `Start-Baobao-Silent.vbs` 或 `Start-Baobao.bat`。右鍵桌寵／系統匣四芒星選單可操作和退出。若舊版仍運行，先退出舊版。詳細玩法見 [README.txt](README.txt)。

## Architecture

- `Baobao.ps1`: main WPF window, C# Raw Input interop, animation state machine, idle detection and tray menu.
- `BaobaoAlchemy.ps1`, `BaobaoExperiment.ps1`: 互動煉金與實驗流程。
- `BaobaoEdge.ps1`, `BaobaoJam.ps1`, `BaobaoSplit.ps1`, `BaobaoPetting.ps1`: 追光、果醬、分裂、摸頭等擴充互動。
- `experiment/`: 原版道具素材。

## Privacy

桌寵以 Windows Raw Input 接收按鍵動作，只檢查按下／釋放旗標以觸發敲鍵盤動畫，不讀取按鍵識別碼或輸入文字，也不儲存或上傳鍵盤活動。滑鼠位置和閒置時間用於本機動畫。此版不需要任何 API 金鑰或網路服務。

## Verification & Assets

主程式包含 `-SelfTest` 檢查輸入事件過濾、動畫去抖動、閒置門檻與圖片載入。此 Linux 環境不能執行 Windows WPF，尚未重新執行 Windows 實機測試。

官方語音不隨 repository 分發。若有合法使用的語音，可自行放入 `voice/` 目錄（參考 [voice/README.md](voice/README.md)）。桌寵沒有語音也能運作。貝貝豹及道具素材沿用作者提供版本；公開再利用授權仍需確認。

Related project: [Baobao Alchemy Lab](https://github.com/steffi1020/baobao-alchemy-lab).
