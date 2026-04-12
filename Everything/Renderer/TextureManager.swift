import MetalKit

class TextureManager {
    var textureCache: [String: MTLTexture] = [:]
    var device: MTLDevice
    var textureLoader: MTKTextureLoader

    init(device: MTLDevice) {
        self.device = device
        self.textureLoader = MTKTextureLoader(device: device)
    }

    func loadTexture(named name: String, from url: URL, device: MTLDevice) -> MTLTexture? {
        if let cached = textureCache[name] {
            return cached
        }

        do {
            let texture = try textureLoader.newTexture(URL: url, options: [
                .textureUsage: NSNumber(value: MTLTextureUsage.shaderRead.rawValue),
                .textureStorageMode: NSNumber(value: MTLStorageMode.private.rawValue)
            ])
            textureCache[name] = texture
            return texture
        } catch {
            print("Failed to load texture '\(name)' from \(url): \(error)")
            return nil
        }
    }

    func loadTexture(from data: Data, device: MTLDevice) -> MTLTexture? {
        do {
            let texture = try textureLoader.newTexture(data: data, options: [
                .textureUsage: NSNumber(value: MTLTextureUsage.shaderRead.rawValue),
                .textureStorageMode: NSNumber(value: MTLStorageMode.private.rawValue)
            ])
            return texture
        } catch {
            print("Failed to load texture from data: \(error)")
            return nil
        }
    }

    func getTexture(named name: String) -> MTLTexture? {
        return textureCache[name]
    }
}