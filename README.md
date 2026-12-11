# NeoGboard (iOS 自簽專版 · 免 App Groups)

專為 **免費 Apple ID 自簽（iLoader / SideStore）** 與 **無 Mac（Ubuntu + GitHub Actions）** 環境打造的 Android Gboard 風格 iOS 系統鍵盤。

## 核心特色
- **100% 免 App Groups**：零受限 Entitlements，設定、剪貼簿歷史、自訂詞庫與滿版背景圖片全部儲存在鍵盤本體沙盒內，免費帳號自簽零報錯。
- **繁體中文注音輸入法（Android Gboard 41 鍵大千佈局 + 詞庫連打）**：
  - 內建台灣 1,412 組注音音節 / 19,215 個繁體字 + 25,000 筆高頻台灣詞彙（詞庫資料萃取自 `libchewing` LGPL-2.1-or-later）
  - **多字連打 Viterbi 動態規劃自動選字**（如 `ㄨㄛˇ ㄒㄧㄤˇ ㄧㄠˋ ㄏㄜ ㄓㄣ ㄓㄨ ㄋㄞˇ ㄔㄚˊ` → `我想要喝珍珠奶茶`）
  - **免聲調快打 & 聲母簡拼**（`ㄋㄧㄏㄠ` / `ㄋㄏ` → `你好`、`ㄊㄨ` → `台灣`、`ㄅㄎㄑ` → `不客氣`、`ㄗㄇㄌ` → `怎麼了`）
  - **可展開全版候選字抽屜 (`⌄`)** + 台灣用語聯想詞預測 + 個人詞頻與常用詞組學習
  - 底部獨立 **`En / 注`** 一鍵中英切換
- **Android 風格英文自動選字與修正引擎**：
  - QWERTY 空間鄰近鍵容錯校正（Weighted Damerau-Levenshtein，如 `teh` → `the`、`helo` → `hello`、`gppd` → `good`）
  - 常見縮寫與錯字自動補全（`im` → `I'm`、`dont` → `don't`、`cant` → `can't`、`thansk` → `thanks`）
  - Android 經典三欄候選列：`["原字" | 粗體自動修正詞 | 備選詞]`，按空白鍵或標點自動替換
  - **退格鍵一鍵還原自動修正**（剛自動修正完立刻按 Backspace 會還原成原本輸入的字）
  - **Bigram 下一詞預測**（內建常用搭配 + 動態學習你的輸入習慣）
  - 雙擊空白鍵插入 `. `、標點智慧收回自動空白、句首自動大寫
- **滿版鍵盤 & 自訂主題系統**：
  - **按鍵邊框開關**：關閉即為 Android 滿版無框鍵盤
  - **Edge-to-Edge 滿版零邊距** + **4 段高度調整**（矮 / 標準 / 高 / 超高）
  - **10 種主題**：自動深淺、淺色、深色、純黑 AMOLED、海洋藍、日落橘、森林綠、櫻花粉、賽博紫、**自訂照片底圖**
  - **免 App Groups 傳底圖**：在主 App（或相簿）複製照片 → 進鍵盤點頂部 `⚙` → 點「從剪貼簿套用底圖」，並可調底圖暗化與按鍵不透明度
  - **7 種強調色**（Enter 鍵 & 滑行軌跡顏色）
- **Gboard 招牌操作**：
  - **Glide Typing 英文滑行輸入**（附漸層發光軌跡 + 退格一鍵撤銷整字）
  - **空白鍵左右滑動游標**
  - **退格鍵左滑整字刪除**
  - **內建剪貼簿歷史**（自動記錄、釘選、刪除、頂部快捷貼上膠囊）
  - **單手模式**（左 / 右手縮排 + 側邊展開/換邊欄）
  - **頂部獨立數字列 (1-0)**、長按字母輸入符號/重音、Emoji & 顏文字面板
  - **設定 JSON 匯出／匯入**（重簽或換機前可備份到剪貼簿）

---

## Ubuntu 免 Mac 編譯與安裝步驟

### 1. 推送到 GitHub 自動編譯 `.ipa`
```bash
cd /home/cc_630/下載/NeoGboard
git init
git add .
git commit -m "Initial NeoGboard iOS keyboard"
git branch -M main
git remote add origin https://github.com/<你的帳號>/NeoGboard.git
git push -u origin main
```
推上去後，打開 GitHub Repo → **Actions** → 點進 **Build Unsigned IPA** → 等待約 2–3 分鐘完成後，下載底部的 **`NeoGboard-unsigned-ipa`** 並解壓取出 `NeoGboard-unsigned.ipa`。

### 2. 用 iLoader / SideStore 自簽安裝到 iPhone
- **注意**：系統鍵盤不能塞進 LiveContainer，必須獨立安裝（佔 1 個 App 名額 + 2 個 App ID）。
- 用 **iLoader** 直接安裝 `NeoGboard-unsigned.ipa`；或透過 **SideStore** 匯入安裝，並務必勾選 **Keep App Extensions（保留擴充功能）**。

### 3. 在 iPhone 啟用鍵盤
1. 前往 **設定 > 一般 > 鍵盤 > 鍵盤 > 新增鍵盤** → 加入 **NeoGboard**。
2. 點進 **NeoGboard** → 開啟 **允許完整取用**（剪貼簿、震動回饋與自訂底圖匯入需要此權限）。
3. 打開主 App **NeoGboard** 即可在測試區試打、或從相簿挑一張照片複製給鍵盤當滿版背景！
