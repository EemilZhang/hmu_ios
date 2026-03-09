import SwiftUI
import UIKit

final class TemporaryImageCache {
    static let shared = TemporaryImageCache()
    private let cache = NSCache<NSURL, UIImage>()

    private init() {
        cache.countLimit = 200
        cache.totalCostLimit = 50 * 1024 * 1024
    }

    func image(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func insert(_ image: UIImage, for url: URL) {
        let cost = image.pngData()?.count ?? 0
        cache.setObject(image, forKey: url as NSURL, cost: cost)
    }
}

final class ImageLoader: ObservableObject {
    @Published var image: UIImage?
    @Published var isLoading = false

    private var url: URL?
    private var task: URLSessionDataTask?

    func load(from url: URL) {
        // Return cached image immediately if present
        if let cached = TemporaryImageCache.shared.image(for: url) {
            self.image = cached
            return
        }

        isLoading = true
        self.url = url
        let request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 30)

        task = URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isLoading = false
                if let data = data, let img = UIImage(data: data) {
                    TemporaryImageCache.shared.insert(img, for: url)
                    if self.url == url { self.image = img }
                }
            }
        }
        task?.resume()
    }

    func cancel() { task?.cancel() }
}

struct CachedAsyncImage<Content: View, Placeholder: View>: View {
    let url: URL
    let content: (Image) -> Content
    let placeholder: () -> Placeholder

    @StateObject private var loader = ImageLoader()

    var body: some View {
        Group {
            if let uiImage = loader.image {
                content(Image(uiImage: uiImage))
            } else {
                placeholder()
            }
        }
        .onAppear { loader.load(from: url) }
        .onDisappear { loader.cancel() }
    }
}


