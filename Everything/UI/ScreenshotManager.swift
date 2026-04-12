import Cocoa

class ScreenshotManager {
    static let shared = ScreenshotManager()
    
    private init() {}
    
    func captureAndSave(from view: NSView) {
        guard let image = captureImage(from: view),
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        
        let bitmapRep = NSBitmapImageRep(cgImage: cgImage)
        guard let data = bitmapRep.representation(using: .png, properties: [:]) else { return }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let timestamp = formatter.string(from: Date())
        let fm = FileManager.default
        let desktop = fm.urls(for: .desktopDirectory, in: .userDomainMask).first!
        let fileURL = desktop.appendingPathComponent("Everything_Screenshot_\(timestamp).png")
        
        do {
            try data.write(to: fileURL)
            EventSystem.post(.screenshotSaved, userInfo: ["filename": fileURL.lastPathComponent])
        } catch {
            print("Failed to save screenshot: \(error)")
        }
    }
    
    func copyToClipboard(from view: NSView) {
        guard let image = captureImage(from: view) else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([image])
    }
    
    private func captureImage(from view: NSView) -> NSImage? {
        // Safe capture forcing rendering if layer backed
        guard let bitmapRep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: bitmapRep)
        let image = NSImage(size: view.bounds.size)
        image.addRepresentation(bitmapRep)
        return image
    }
}
