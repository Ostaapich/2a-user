import CoreMotion
import Flutter
import UIKit

/// Relative screen tilt for the home window, independent of the warehouse WebView.
final class KorobyshTilt: NSObject, FlutterStreamHandler {
  private var sink: FlutterEventSink?
  private var manager: CMMotionManager?
  private var normal: SIMD3<Double>?
  private var orientation: UIInterfaceOrientation = .unknown
  private var lastX = 0.0
  private var lastY = 0.0
  private let fullTilt = sin(Double.pi / 10) // 18 degrees

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    let center = NotificationCenter.default
    center.addObserver(self, selector: #selector(start), name: UIApplication.didBecomeActiveNotification, object: nil)
    center.addObserver(self, selector: #selector(stop), name: UIApplication.willResignActiveNotification, object: nil)
    start()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    NotificationCenter.default.removeObserver(self)
    sink = nil
    stop()
    return nil
  }

  @objc private func start() {
    guard manager == nil, sink != nil, UIApplication.shared.applicationState == .active else { return }
    let motion = CMMotionManager()
    guard motion.isDeviceMotionAvailable else {
      finish()
      return
    }
    manager = motion
    motion.deviceMotionUpdateInterval = 1.0 / 30
    motion.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) { [weak self, weak motion] sample, error in
      guard let self, let motion, self.manager === motion else { return }
      guard let sample, error == nil else {
        self.finish()
        return
      }
      self.emit(sample.attitude.rotationMatrix)
    }
  }

  private func finish() {
    let events = sink
    _ = onCancel(withArguments: nil)
    events?(FlutterEndOfEventStream)
  }

  @objc private func stop() {
    manager?.stopDeviceMotionUpdates()
    manager = nil
    normal = nil
  }

  deinit {
    manager?.stopDeviceMotionUpdates()
  }

  private func emit(_ m: CMRotationMatrix) {
    guard let scene = UIApplication.shared.connectedScenes.first(where: {
      $0.activationState == .foregroundActive
    }) as? UIWindowScene else { return }
    let current: UIInterfaceOrientation
    if #available(iOS 16, *) {
      current = scene.effectiveGeometry.interfaceOrientation
    } else {
      current = scene.interfaceOrientation
    }
    guard let normal, current == orientation else {
      // Core Motion maps world to device. Its third row is the screen normal in world space.
      self.normal = SIMD3(m.m31, m.m32, m.m33)
      orientation = current
      lastX = 0
      lastY = 0
      sink?([lastX, lastY])
      return
    }
    // Project the original normal onto the current screen axes, even when held upright.
    let u = (normal.x * m.m11 + normal.y * m.m12 + normal.z * m.m13) / fullTilt
    let v = (normal.x * m.m21 + normal.y * m.m22 + normal.z * m.m23) / fullTilt
    guard u.isFinite, v.isFinite else { return }
    let axes: (Double, Double)
    switch current {
    case .landscapeRight: axes = (v, u)
    case .landscapeLeft: axes = (-v, -u)
    case .portraitUpsideDown: axes = (u, -v)
    default: axes = (-u, v)
    }
    let x = min(1, max(-1, axes.0))
    let y = min(1, max(-1, axes.1))
    guard abs(x - lastX) >= 0.005 || abs(y - lastY) >= 0.005 else { return }
    lastX = x
    lastY = y
    sink?([x, y])
  }
}
