import SwiftUI
import UIKit

struct ContentView: View {
    @State private var playgroundText: String = ""
    @State private var keyboardInstalled: Bool = false
    @State private var showPhotoPicker: Bool = false
    @State private var pickedImage: UIImage?
    @State private var photoCopiedNotice: String?

    var body: some View {
        NavigationView {
            List {
                Section {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Color(red: 0.26, green: 0.52, blue: 0.96), Color(red: 0.10, green: 0.45, blue: 0.91)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 56, height: 56)
                            Image(systemName: "keyboard.fill")
                                .font(.system(size: 26, weight: .semibold))
                                .foregroundColor(.white)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("NeoGboard")
                                .font(.title3.bold())
                            Text("注音連打 + Android 自動選字 + 滿版自訂主題")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 6)

                    HStack {
                        Image(systemName: keyboardInstalled ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundColor(keyboardInstalled ? .green : .orange)
                        Text(keyboardInstalled ? "已在系統啟用 NeoGboard" : "尚未在系統鍵盤中啟用 NeoGboard")
                            .font(.subheadline)
                        Spacer()
                        Button("重新檢查") {
                            refreshKeyboardStatus()
                        }
                        .font(.caption.bold())
                    }
                }

                Section(header: Text("快速測試區（點擊下方輸入框呼叫鍵盤）")) {
                    TextEditor(text: $playgroundText)
                        .frame(minHeight: 115)
                        .font(.body)
                        .overlay(alignment: .topLeading) {
                            if playgroundText.isEmpty {
                                Text("試試注音連打（支援免聲調與聲母簡拼如 ㄋㄏ→你好、ㄊㄨ→台灣），點底部 En 切換英文自動修正，或點 ⚙ 切換滿版無框主題與自訂照片背景…")
                                    .foregroundColor(Color(UIColor.placeholderText))
                                    .padding(.top, 8)
                                    .padding(.leading, 5)
                                    .allowsHitTesting(false)
                            }
                        }

                    HStack {
                        Button("清除內容") {
                            playgroundText = ""
                        }
                        .foregroundColor(.red)

                        Spacer()

                        Button("複製測試文字") {
                            UIPasteboard.general.string = playgroundText.isEmpty
                                ? "Hello NeoGboard! 自簽滿版鍵盤測試成功 🎉"
                                : playgroundText
                        }
                    }
                }

                Section(header: Text("自訂滿版背景圖片（免 App Groups 傳圖）")) {
                    Button {
                        showPhotoPicker = true
                    } label: {
                        HStack {
                            Image(systemName: "photo.on.rectangle.angled")
                                .foregroundColor(.accentColor)
                            Text("從相簿選取背景圖 → 複製給鍵盤")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    if let preview = pickedImage {
                        Image(uiImage: preview)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 110)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    if let notice = photoCopiedNotice {
                        Text(notice)
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                }

                Section(header: Text("啟用步驟（iLoader / SideStore 自簽）")) {
                    StepRow(number: "1", title: "開啟 iOS 設定", detail: "前往 設定 > 一般 > 鍵盤 > 鍵盤 > 新增鍵盤")
                    StepRow(number: "2", title: "勾選 NeoGboard", detail: "在第三方鍵盤列表中加入 NeoGboard")
                    StepRow(number: "3", title: "允許完整取用（建議）", detail: "開啟「允許完整取用」，即可使用剪貼簿歷史、自訂底圖匯入與觸覺震動")
                    StepRow(number: "4", title: "點鍵盤頂部 ⚙ 自訂一切", detail: "切換 10 種主題/底圖、關閉按鍵邊框（滿版無框）、調整鍵盤高度與自動選字開關")
                }

                Section {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        HStack {
                            Image(systemName: "gearshape.fill")
                            Text("前往系統設定")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Section(header: Text("Android Gboard 核心功能清單")) {
                    FeatureRow(icon: "character.book.closed", title: "繁體中文注音 41 鍵 + 詞庫連打", subtitle: "內建 25,000 台灣詞彙 + 19,215 繁體字，支援 Viterbi 連打自動選字、免聲調快打、聲母簡拼與聯想詞")
                    FeatureRow(icon: "textformat.abc.dottedunderline", title: "Android 風格英文自動選字與修正", subtitle: "鄰近鍵盤容錯校正、縮寫自動補全、空白鍵自動替換、退格一鍵還原、Bigram 下一詞預測")
                    FeatureRow(icon: "rectangle.inset.filled", title: "滿版無框鍵盤 & 4 段高度", subtitle: "支援 Edge-to-Edge 零邊距滿版、關閉按鍵邊框、調整不透明度與背景暗化")
                    FeatureRow(icon: "paintbrush", title: "10 種主題 + 自訂照片底圖", subtitle: "自動深淺、純黑 AMOLED、海洋/日落/森林/櫻花/賽博漸層、相簿底圖與 7 種強調色")
                    FeatureRow(icon: "scribble.variable", title: "滑行輸入 & 空白鍵游標滑軌", subtitle: "Glide Typing 滑行軌跡、空白鍵左右滑移游標、退格左滑整字刪除")
                }
            }
            .navigationTitle("NeoGboard")
            .onAppear {
                refreshKeyboardStatus()
            }
            .sheet(isPresented: $showPhotoPicker) {
                PhotoLibraryPicker { img in
                    let resized = resizeForClipboard(img, maxWidth: 820)
                    pickedImage = resized
                    if let jpeg = resized.jpegData(compressionQuality: 0.76) {
                        let b64 = "NEOGBOARD_BG:" + jpeg.base64EncodedString()
                        // Put BOTH compact JPEG + base64 string on clipboard so Keyboard Extension never OOMs!
                        UIPasteboard.general.setItems([[
                            "public.jpeg": jpeg,
                            "public.utf8-plain-text": b64
                        ]])
                    } else {
                        UIPasteboard.general.image = resized
                    }
                    photoCopiedNotice = "已將壓縮後的滿版背景圖複製到剪貼簿！點擊上方測試區呼叫 NeoGboard → 點 ⚙ → 點「從剪貼簿套用底圖」即可立刻生效。"
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    private func resizeForClipboard(_ image: UIImage, maxWidth: CGFloat) -> UIImage {
        let scale = min(1.0, maxWidth / max(image.size.width, 1))
        let targetSize = CGSize(width: max(1, image.size.width * scale), height: max(1, image.size.height * scale))
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }

    private func refreshKeyboardStatus() {
        let modes = UITextInputMode.activeInputModes
        let bundlePrefix = Bundle.main.bundleIdentifier ?? "com.neogboard.app"
        keyboardInstalled = modes.contains { mode in
            if let identifier = mode.value(forKey: "identifier") as? String {
                return identifier.contains(bundlePrefix) || identifier.localizedCaseInsensitiveContains("neogboard")
            }
            return false
        }
    }
}

private struct PhotoLibraryPicker: UIViewControllerRepresentable {
    let onPick: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: PhotoLibraryPicker
        init(_ parent: PhotoLibraryPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage {
                parent.onPick(img)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

private struct StepRow: View {
    let number: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.caption.bold())
                .foregroundColor(.white)
                .frame(width: 22, height: 22)
                .background(Color.accentColor)
                .clipShape(Circle())
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

private struct FeatureRow: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.body)
                .foregroundColor(.accentColor)
                .frame(width: 24)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
