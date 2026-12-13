#if SCREEN_TRANSLATION_LIVE
import Flutter
import SwiftUI
import UIKit
import CoreText

/// Private Flutter transport. Credentials never enter URLs, logs or shared files.
enum ScreenTranslationLiveBridge {
  private static var channel: FlutterMethodChannel?
  private static var closeSession: (() -> Void)?
  private static var presentationID: UUID?

  static func install(messenger: FlutterBinaryMessenger) {
    let transport = FlutterMethodChannel(name: "com.twoalogistic.user/screen_translation", binaryMessenger: messenger)
    channel = transport
    transport.setMethodCallHandler { call, result in
      DispatchQueue.main.async {
        switch call.method {
        case "stop":
          closeSession?(); closeSession = nil; presentationID = nil; result(nil)
        case "present":
          guard #available(iOS 27.0, *) else {
            result(FlutterError(code: "UNSUPPORTED_IOS", message: "iOS 27 is required", details: nil)); return
          }
          guard closeSession == nil else {
            result(FlutterError(code: "SESSION_ACTIVE", message: "Screen translation is already open", details: nil)); return
          }
          guard let args = call.arguments as? [String: Any], Set(args.keys).isSubset(of: ["endpoint", "accessToken", "appearance"]),
                let endpointString = args["endpoint"] as? String, let endpoint = URL(string: endpointString),
                endpoint.scheme == "https", endpoint.host != nil, endpoint.user == nil, endpoint.password == nil,
                endpoint.query == nil, endpoint.fragment == nil, endpoint.path.hasSuffix("/screen-translate/v1"),
                let token = args["accessToken"] as? String, !token.isEmpty, token.count <= 16_384,
                let appearance = ScreenTranslationAppearance.parse(args["appearance"]) else {
            result(FlutterError(code: "INVALID_SESSION", message: "Invalid translation session", details: nil)); return
          }
          present(endpoint: endpoint, token: token, appearance: appearance, result: result)
        default: result(FlutterMethodNotImplemented)
        }
      }
    }
  }

  @available(iOS 27.0, *)
  private static func present(endpoint: URL, token: String, appearance: ScreenTranslationAppearance, result: @escaping FlutterResult) {
    guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
      .first(where: { $0.activationState == .foregroundActive }),
      let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
      result(FlutterError(code: "UI_UNAVAILABLE", message: "Application is not active", details: nil)); return
    }
    var presenter = root
    while let next = presenter.presentedViewController { presenter = next }
    guard !presenter.isBeingDismissed, !presenter.isBeingPresented else {
      result(FlutterError(code: "UI_UNAVAILABLE", message: "Application is transitioning", details: nil)); return
    }
    let currentPresentation = UUID()
    presentationID = currentPresentation
    let credentials = ScreenLiveCredentials(endpoint: endpoint, token: token)
    // Match the content geometry to half the current scene, rather than a
    // hard-coded landscape video. iOS still chooses the external PiP bounds.
    let screenSize = scene.coordinateSpace.bounds.size
    let safeArea = scene.windows.first(where: { $0.isKeyWindow })?.safeAreaInsets ?? .zero
    guard let layout = HalfScreenPiPLayout(screenWidth: Double(screenSize.width), screenHeight: Double(screenSize.height),
      safeAreaTop: Double(safeArea.top), safeAreaBottom: Double(safeArea.bottom)) else {
      presentationID = nil
      result(FlutterError(code: "UI_UNAVAILABLE", message: "Invalid screen geometry", details: nil)); return
    }
    let model = ProbeModel(halfScreenLayout: layout)
    model.pip.progressLabel = appearance.language == "zh" ? "翻译中…" : "Переводим…"
    model.pip.previousFailureLabel = appearance.language == "zh" ? "上一画面 · 翻译失败" : "Предыдущий снимок • ошибка"
    model.configureLive { credentials.makeClient() }
    model.onUnauthorized = { credentials.clear() }
    var host: UIHostingController<ScreenTranslationLiveView>?
    host = UIHostingController(rootView: ScreenTranslationLiveView(model: model, appearance: appearance) {
      model.stop(); credentials.clear()
      host?.dismiss(animated: true) {
        host = nil
        if presentationID == currentPresentation { closeSession = nil; presentationID = nil }
      }
    })
    guard let controller = host else { return }
    controller.modalPresentationStyle = .fullScreen
    controller.isModalInPresentation = true
    closeSession = { [weak model, weak controller] in
      presentationID = nil
      model?.stop(); credentials.clear()
      controller?.dismiss(animated: true)
      host = nil
    }
    presenter.present(controller, animated: true) {
      guard presentationID == currentPresentation else { return }
      model.beginLive()
    }
    result(nil)
  }
}

@available(iOS 27.0, *)
private struct ScreenTranslationAppearance {
  let primary: Color
  let language: String
  let dark: Bool
  var palette: [String: Color] = [:]

  var background: Color { palette["background"] ?? Self.color(dark ? 0xFF1A1917 : 0xFFF1EFE9) }
  var surface: Color { palette["surface"] ?? Self.color(dark ? 0xFF262420 : 0xFFFFFDFA) }
  var inset: Color { palette["inset"] ?? Self.color(dark ? 0xFF2D2A25 : 0xFFF5F2EB) }
  var border: Color { palette["border"] ?? Self.color(dark ? 0xFF565146 : 0xFFCEC9BB) }
  var ink: Color { palette["ink"] ?? Self.color(dark ? 0xFFF7F3EC : 0xFF292822) }
  var muted: Color { palette["muted"] ?? Self.color(dark ? 0xFFCFC7BB : 0xFF555348) }
  var onPrimary: Color { palette["onPrimary"] ?? .white }
  var danger: Color { Self.color(dark ? 0xFFFFB2AC : 0xFFA03436) }

  static func parse(_ raw: Any?) -> Self? {
    guard let raw else {
      return Self(primary: color(0xFFFF6B35), language: Locale.current.language.languageCode?.identifier ?? "ru",
        dark: UITraitCollection.current.userInterfaceStyle == .dark)
    }
    let oldKeys: Set<String> = ["primary", "language", "dark"]
    guard let values = raw as? [String: Any],
          Set(values.keys) == oldKeys || Set(values.keys) == oldKeys.union(["palette"]),
          let primary = parseColor(values["primary"]),
          let dark = values["dark"] as? NSNumber, CFGetTypeID(dark) == CFBooleanGetTypeID(),
          let language = values["language"] as? String,
          language.range(of: "^[a-z]{2,3}$", options: .regularExpression) != nil else { return nil }
    var palette: [String: Color] = [:]
    if let rawPalette = values["palette"] {
      guard let colors = rawPalette as? [String: Any],
            Set(colors.keys) == ["background", "surface", "inset", "border", "ink", "muted", "onPrimary"]
      else { return nil }
      for (name, rawColor) in colors {
        guard let parsed = parseColor(rawColor) else { return nil }
        palette[name] = parsed
      }
    }
    return Self(primary: primary, language: language, dark: dark.boolValue, palette: palette)
  }

  private static func parseColor(_ raw: Any?) -> Color? {
    guard let value = raw as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID(),
          value.doubleValue >= 0, value.doubleValue <= Double(UInt32.max),
          value.doubleValue.rounded() == value.doubleValue else { return nil }
    return color(value.uint32Value)
  }

  static func color(_ argb: UInt32) -> Color {
    Color(.sRGB, red: Double((argb >> 16) & 255) / 255, green: Double((argb >> 8) & 255) / 255,
      blue: Double(argb & 255) / 255, opacity: Double((argb >> 24) & 255) / 255)
  }
}

/// Reuses the font assets already shipped by Flutter; no duplicate font files.
private enum TranslationFont {
  private static let names: [String: String] = {
    var result: [String: String] = [:]
    for weight in ["SemiBold", "ExtraBold"] {
      let path = "Frameworks/App.framework/flutter_assets/assets/fonts/gilroy/Gilroy-\(weight).ttf"
      let url = Bundle.main.bundleURL.appendingPathComponent(path)
      guard FileManager.default.fileExists(atPath: url.path) else { continue }
      CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
      if let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
         let first = descriptors.first,
         let name = CTFontDescriptorCopyAttribute(first, kCTFontNameAttribute) as? String {
        result[weight] = name
      }
    }
    return result
  }()
  static func font(_ size: CGFloat, _ weight: String) -> Font {
    guard let name = names[weight] else {
      return .system(size: size, weight: weight == "ExtraBold" ? .heavy : .semibold)
    }
    return .custom(name, size: size, relativeTo: .body)
  }

  static func lineSpacing(_ size: CGFloat, _ height: CGFloat, _ weight: String) -> CGFloat {
    let uiFont = names[weight].flatMap { UIFont(name: $0, size: size) }
      ?? UIFont.systemFont(ofSize: size, weight: weight == "ExtraBold" ? .heavy : .semibold)
    return max(0, height - uiFont.lineHeight)
  }
}

@available(iOS 27.0, *)
private final class ScreenLiveCredentials {
  private let endpoint: URL
  private var token: String
  init(endpoint: URL, token: String) { self.endpoint = endpoint; self.token = token }
  func makeClient() -> ScreenTranslationClient? {
    guard !token.isEmpty else { return nil }
    return ScreenTranslationClient(endpoint: endpoint, bearerToken: token)
  }
  func clear() { token = "" }
  deinit { clear() }
}

@available(iOS 27.0, *)
private struct ScreenTranslationLiveView: View {
  @StateObject private var model: ProbeModel
  let close: () -> Void
  private let appearance: ScreenTranslationAppearance

  init(model: ProbeModel, appearance: ScreenTranslationAppearance, close: @escaping () -> Void) {
    _model = StateObject(wrappedValue: model); self.appearance = appearance; self.close = close
  }
  private func text(_ ru: String, _ zh: String) -> String { appearance.language == "zh" ? zh : ru }

  private var status: String {
    if ["unauthorized", "auth_required"].contains(model.state) { return text("Войдите в аккаунт заново", "请重新登录账户") }
    if !model.running {
      switch model.state {
      case "session_expired": return text("Сессия завершена. Запустите переводчик снова.", "会话已结束，请重新启动翻译器。")
      case "access_expired": return text("Пробный доступ закончился. Для продолжения нужно поступление на наш склад за последние 30 дней.", "试用已结束，继续使用需在最近30天内有货物入库。")
      case "off": return text("Подготавливаем переводчик…", "正在准备翻译器…")
      case "session_stopped", "capture_stopped": return text("Переводчик остановлен", "翻译器已停止")
      case "capture_cancelled": return text("Запуск отменён", "已取消启动")
      case "pip_automatic_start_unavailable": return text("Окно не открылось. Проверьте автозапуск PiP в настройках iOS и повторите.", "窗口未打开。请检查iOS画中画自动启动设置，然后重试。")
      default: return text("Не удалось запустить переводчик. Повторите запуск.", "无法启动翻译器，请重试。")
      }
    }
    if model.state == "checking_access" { return text("Проверяем доступ…", "正在检查使用权限…") }
    if model.state == "permission_required" { return text("Разрешите трансляцию в системном окне", "请在系统窗口中允许屏幕共享") }
    if !model.automaticPiPArmed { return text("Подготавливаем окно перевода…", "正在准备翻译窗口…") }
    switch model.ocrState {
    case "translation_failed", "translation_timeout": return text("Не удалось перевести экран", "画面翻译失败")
    case "layout_partial": return text("Отдельные подписи не поместились. Можно повторить перевод.", "部分文字无法完整显示，可重试翻译。")
    case "layout_failed": return text("Не удалось отобразить снимок. Повторите перевод.", "无法显示画面，请重试翻译。")
    case "no_network": return text("Нет соединения с интернетом", "无法连接互联网")
    case "rate_limited": return text("Повторите перевод немного позже", "请稍后重试翻译")
    case "translated_partial": return text("Часть текста требует повторного перевода", "部分文字需要重新翻译")
    default: return text("Готово. Откройте нужное приложение", "已准备好，请打开需要翻译的应用")
    }
  }

  private var statusStyle: (icon: String, background: Color, ink: Color) {
    let color = ScreenTranslationAppearance.color
    if model.state == "permission_required" && model.running {
      return ("Info", color(appearance.dark ? 0xFF43321C : 0xFFFFF0D1),
        color(appearance.dark ? 0xFFF9C881 : 0xFF815000))
    }
    if model.state == "capture_cancelled" || model.state == "off" ||
        (model.running && !model.automaticPiPArmed) {
      return (model.state == "capture_cancelled" ? "Close" : "Info", appearance.inset, appearance.ink)
    }
    if !model.running || model.ocrState == "no_network" ||
        ["translation_failed", "translation_timeout", "layout_failed", "layout_partial",
          "rate_limited", "translated_partial"].contains(model.ocrState) {
      return ("Warn", color(appearance.dark ? 0xFF432827 : 0xFFFBE6E3), appearance.danger)
    }
    return ("Check", color(appearance.dark ? 0xFF1A382B : 0xFFDEF1E5),
      color(appearance.dark ? 0xFFA4E5BB : 0xFF206148))
  }

  private func type(_ title: String, _ size: CGFloat, _ lineHeight: CGFloat,
                    strong: Bool = false, color: Color? = nil) -> some View {
    let weight = strong ? "ExtraBold" : "SemiBold"
    return Text(title).font(TranslationFont.font(size, weight))
      .foregroundStyle(color ?? appearance.ink)
      .lineSpacing(TranslationFont.lineSpacing(size, lineHeight, weight))
      .fixedSize(horizontal: false, vertical: true)
  }

  private func tile(_ color: Color, radius: CGFloat) -> some View {
    RoundedRectangle(cornerRadius: radius).fill(color)
      .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(appearance.border))
  }

  private func image(_ name: String, width: CGFloat, height: CGFloat, tint: Color? = nil) -> some View {
    Group {
      if let asset = ScreenTranslationArt.images[name] {
        Image(uiImage: asset).renderingMode(tint == nil ? .original : .template)
          .resizable().foregroundStyle(tint ?? .primary)
      }
    }.frame(width: width, height: height).accessibilityHidden(true)
  }

  private func iconBox(_ icon: String, size: CGFloat, tint: Color) -> some View {
    image(icon, width: 20, height: 20, tint: tint)
      .frame(width: size, height: size)
      .background(appearance.inset, in: RoundedRectangle(cornerRadius: 11))
  }

  private var header: some View {
    HStack(spacing: 12) {
      Button(action: close) {
        image("Back", width: 20, height: 20, tint: appearance.ink)
          .frame(width: 44, height: 44).background(tile(appearance.surface, radius: 12))
      }.buttonStyle(.plain).accessibilityLabel(text("Назад и остановить переводчик", "返回并停止翻译器"))
      type(text("Переводчик", "翻译器"), 25, 30, strong: true)
        .accessibilityAddTraits(.isHeader)
      Spacer(minLength: 0)
    }.frame(minHeight: 46)
  }

  private var perforation: some View {
    GeometryReader { bounds in
      Path { path in
        let center = bounds.size.height / 2
        path.move(to: CGPoint(x: 16, y: center))
        path.addLine(to: CGPoint(x: bounds.size.width - 16, y: center))
      }.stroke(appearance.border, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
    }.frame(height: 12)
      .overlay(alignment: .leading) {
        Circle().fill(appearance.surface).frame(width: 10, height: 10).offset(x: -5)
      }.overlay(alignment: .trailing) {
        Circle().fill(appearance.surface).frame(width: 10, height: 10).offset(x: 5)
      }.accessibilityHidden(true)
  }

  private var preview: some View {
    let name = switch statusStyle.icon {
    case "Check": "PreviewReady"
    case "Info": "PreviewPermission"
    default: "PreviewInactive"
    }
    let art = name + (appearance.dark ? "Dark" : "")
    return ZStack {
      // Keep the real PiP source attached to the visible screen for iOS auto-start.
      ScreenTranslationLayerPreview(layer: model.pip.layer)
        .aspectRatio(model.pip.previewAspectRatio, contentMode: .fit)
        .frame(maxHeight: 176).id(ObjectIdentifier(model.pip))
        .accessibilityHidden(true)
      tile(appearance.inset, radius: 12)
      image(art, width: 148, height: 110).offset(y: -4)
    }.frame(height: 176)
  }

  private var controls: some View {
    let style = statusStyle
    return VStack(spacing: 0) {
      HStack(spacing: 12) {
        iconBox("Translate", size: 42, tint: appearance.primary)
        VStack(alignment: .leading, spacing: 2) {
          type(text("Китайский → Русский", "中文 → 俄文"), 20, 24, strong: true)
            .frame(minHeight: 24, alignment: .topLeading)
          type(text("Перевод поверх других приложений", "在其他应用上方显示翻译"),
            13, 18, color: appearance.muted).frame(minHeight: 18, alignment: .topLeading)
        }.frame(maxWidth: .infinity, alignment: .leading)
      }.padding(.horizontal, 14).padding(.vertical, 10).frame(minHeight: 75)
      perforation
      VStack(spacing: 10) {
        HStack(spacing: 9) {
          image(style.icon, width: 17, height: 17, tint: style.icon == "Close" ? appearance.muted : style.ink)
          type(status, 14, 19, strong: true, color: style.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("screenTranslationStatus")
        }.padding(.horizontal, 12).padding(.vertical, 8).frame(minHeight: 44)
          .background(style.background, in: RoundedRectangle(cornerRadius: 10))
        preview
      }.padding(.horizontal, 14).padding(.top, 7).padding(.bottom, 14)
    }.background(tile(appearance.surface, radius: 17))

  }

  private func instruction(_ icon: String, _ title: String, _ detail: String) -> some View {
    HStack(alignment: .top, spacing: 11) {
      iconBox(icon, size: 38, tint: appearance.ink)
      VStack(alignment: .leading, spacing: 3) {
        type(title, 15, 20, strong: true).frame(minHeight: 20, alignment: .topLeading)
        type(detail, 13, 18, color: appearance.muted).frame(minHeight: 36, alignment: .topLeading)
      }.frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private var instructions: some View {
    VStack(alignment: .leading, spacing: 14) {
      type(text("Как пользоваться", "使用方法"), 17, 22, strong: true)
        .frame(minHeight: 22, alignment: .topLeading).accessibilityAddTraits(.isHeader)
      instruction("Launch", text("Откройте нужное приложение", "打开需要翻译的应用"),
        text("После разрешения захвата окно перевода появится при выходе из 2A.", "允许屏幕捕获后，离开 2A 时会显示翻译窗口。"))
      instruction("PiP", text("Управляйте переводом в окне", "在窗口中控制翻译"),
        text("Переместите окно, чтобы перевести другую половину экрана. Пауза фиксирует перевод.", "移动窗口即可翻译屏幕的另一半。暂停可固定译文。"))
    }.padding(.horizontal, 14).padding(.top, 14).padding(.bottom, 15)
      .background(tile(appearance.surface, radius: 15))
  }

  private func button(_ icon: String, _ title: String, stop: Bool = false, action: @escaping () -> Void) -> some View {
    let ink = stop ? appearance.danger : appearance.onPrimary
    return Button(action: action) {
      HStack(spacing: 8) {
        image(icon, width: 18, height: 18, tint: ink)
        type(title, 15, 20, strong: true, color: ink)
      }.padding(.horizontal, 14).padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 52)
        .background {
          if stop { tile(appearance.surface, radius: 12) }
          else { RoundedRectangle(cornerRadius: 12).fill(appearance.primary) }
        }
    }.buttonStyle(.plain)
  }

  var body: some View {
    GeometryReader { viewport in
      VStack(spacing: 12) {
        header.padding(.horizontal, 16)
        ScrollView {
          VStack(alignment: .leading, spacing: 14) {
            controls
            instructions
            type(text("Первые 30 дней с первого запуска действует пробный доступ. Затем нужен хотя бы один приход на склад за последние 30 дней.",
              "首次启动后可试用 30 天。之后，最近 30 天内需至少有一批货物入库。"), 13, 18, color: appearance.muted)
              .frame(minHeight: 54, alignment: .topLeading)
            if model.canRetryTranslation {
              button("Retry", text("Повторить перевод", "重试翻译")) { model.retryTranslation() }
            }
            if model.running {
              button("Stop", text("Остановить переводчик", "停止翻译器"), stop: true) { model.stop() }
            } else {
              button("Play", text("Запустить переводчик", "启动翻译器")) { model.beginLive() }
            }
            type(text("Текст распознаётся на iPhone и передаётся в 2A и Яндекс для перевода. Закрытие окна останавливает переводчик.",
              "文字在 iPhone 上识别，再发送到 2A 和 Yandex 翻译。关闭窗口会停止翻译器。"), 12, 17, color: appearance.muted)
              .frame(minHeight: 34, alignment: .topLeading)
          }.padding(.horizontal, 16).padding(.bottom, 28)
        }.scrollIndicators(.hidden)
      }.frame(maxWidth: 560).frame(maxWidth: .infinity)
        .padding(.top, max(0, 32 - viewport.safeAreaInsets.top))
    }.background(appearance.background.ignoresSafeArea())
      .preferredColorScheme(appearance.dark ? .dark : .light)
      .environment(\.locale, Locale(identifier: appearance.language))
  }
}

private enum ScreenTranslationArt {
  static let images: [String: UIImage] = {
    let directory = Bundle.main.bundleURL
      .appendingPathComponent("Frameworks/App.framework/flutter_assets/assets/images/screen_translation")
    let names = ["Back", "Translate", "Launch", "PiP", "Check", "Info", "Close", "Warn", "Stop", "Play", "Retry",
      "PreviewReady", "PreviewReadyDark", "PreviewPermission", "PreviewPermissionDark", "PreviewInactive", "PreviewInactiveDark"]
    return Dictionary(uniqueKeysWithValues: names.compactMap { name in
      UIImage(contentsOfFile: directory.appendingPathComponent(name + ".png").path).map { (name, $0) }
    })
  }()
}

@available(iOS 27.0, *)
private struct ScreenTranslationLayerPreview: UIViewRepresentable {
  let layer: CALayer
  func makeUIView(context: Context) -> ScreenTranslationLayerView { ScreenTranslationLayerView(display: layer) }
  func updateUIView(_ view: ScreenTranslationLayerView, context: Context) {}
}
@available(iOS 27.0, *)
private final class ScreenTranslationLayerView: UIView {
  let display: CALayer
  init(display: CALayer) { self.display = display; super.init(frame: .zero); layer.addSublayer(display) }
  required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }
  override func layoutSubviews() { super.layoutSubviews(); display.frame = bounds }
}
#endif
