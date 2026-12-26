import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, UIDocumentPickerDelegate {
  private var archiveResult: FlutterResult?
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(name: "pulse/archives", binaryMessenger: controller.binaryMessenger)
      channel.setMethodCallHandler { [weak self, weak controller] call, result in
        guard let self = self, let controller = controller, self.archiveResult == nil,
              call.method == "export", let path = call.arguments as? String else {
          return result(FlutterMethodNotImplemented)
        }
        let url = URL(fileURLWithPath: path)
        let picker: UIDocumentPickerViewController
        if #available(iOS 14.0, *) {
          picker = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
        } else {
          picker = UIDocumentPickerViewController(url: url, in: .exportToService)
        }
        self.archiveResult = result
        picker.delegate = self
        controller.present(picker, animated: true)
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    archiveResult?(!urls.isEmpty)
    archiveResult = nil
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    archiveResult?(false)
    archiveResult = nil
  }
}
