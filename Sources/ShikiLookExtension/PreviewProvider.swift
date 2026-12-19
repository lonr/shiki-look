import Foundation
import QuickLookUI
import UniformTypeIdentifiers
import ShikiLookCore

@objc(ShikiLookPreviewProvider)
public final class PreviewProvider: QLPreviewProvider, QLPreviewingController {
    private static let defaultPreviewSize = CGSize(width: 920, height: 680)

    public func providePreview(
        for request: QLFilePreviewRequest,
        completionHandler handler: @escaping (QLPreviewReply?, Error?) -> Void
    ) {
        let fileURL = request.fileURL
        let reply = QLPreviewReply(
            dataOfContentType: .html,
            contentSize: Self.defaultPreviewSize
        ) { reply in
            reply.stringEncoding = .utf8

            let didAccess = fileURL.startAccessingSecurityScopedResource()
            defer {
                if didAccess {
                    fileURL.stopAccessingSecurityScopedResource()
                }
            }

            let settings = ShikiSettingsStore.load()
            let contentType = try? fileURL.resourceValues(forKeys: [.contentTypeKey]).contentType
            let html = try ShikiHighlighter.shared.highlightFile(
                at: fileURL,
                contentType: contentType,
                settings: settings
            )
            return Data(html.utf8)
        }

        handler(reply, nil)
    }
}
