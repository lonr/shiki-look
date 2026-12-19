import Foundation

public enum SourceFileReader {
    private static let binaryPlistMagic = Data("bplist00".utf8)

    public static func read(
        url: URL,
        maxBytes: Int = 512 * 1024,
        maxLines: Int = 5000
    ) throws -> SourceFileSnapshot {
        let fileName = url.lastPathComponent
        let fileExtension = url.pathExtension.lowercased()

        let resourceValues = try? url.resourceValues(forKeys: [.fileSizeKey])
        let totalByteCount = Int64(resourceValues?.fileSize ?? 0)

        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }

        // Read up to maxBytes + 4 so we know if truncation occurred and can repair UTF-8 sequences
        let readLimit = max(1024, maxBytes) + 4
        let rawChunk = try handle.read(upToCount: readLimit) ?? Data()

        if rawChunk.isEmpty {
            return SourceFileSnapshot(
                fileName: fileName,
                fileExtension: fileExtension,
                content: .text(""),
                totalByteCount: totalByteCount,
                previewByteCount: 0,
                encodingName: "UTF-8"
            )
        }

        // 1. Automatically convert binary Apple Property Lists (bplist00) to readable XML
        if rawChunk.starts(with: binaryPlistMagic) {
            // Only convert reasonable-sized plists (<= 4 MB) to stay well within Quick Look memory limits
            if totalByteCount <= 4 * 1024 * 1024,
               let fullData = try? Data(contentsOf: url, options: [.mappedIfSafe]),
               let plistObject = try? PropertyListSerialization.propertyList(from: fullData, options: [], format: nil),
               let xmlData = try? PropertyListSerialization.data(fromPropertyList: plistObject, format: .xml, options: 0),
               let xmlString = String(data: xmlData, encoding: .utf8) {
                let (trimmedText, truncatedByLines) = truncateLines(xmlString, maxLines: maxLines)
                return SourceFileSnapshot(
                    fileName: fileName,
                    fileExtension: fileExtension,
                    content: .text(trimmedText),
                    totalByteCount: totalByteCount,
                    previewByteCount: trimmedText.utf8.count,
                    encodingName: "Binary Plist → XML",
                    isTruncatedByBytes: false,
                    isTruncatedByLines: truncatedByLines,
                    isConvertedBinaryPlist: true
                )
            }
        }

        let isTruncatedByBytes = rawChunk.count > maxBytes || totalByteCount > Int64(maxBytes)
        let boundedData = isTruncatedByBytes ? Data(rawChunk.prefix(maxBytes)) : rawChunk

        // 2. Check BOMs before NUL-byte binary heuristic so UTF-16/32 text files are decoded accurately
        if let bomDecoded = decodeWithBOMIfPresent(boundedData) {
            let (trimmedText, truncatedByLines) = truncateLines(bomDecoded.text, maxLines: maxLines)
            return SourceFileSnapshot(
                fileName: fileName,
                fileExtension: fileExtension,
                content: .text(trimmedText),
                totalByteCount: max(totalByteCount, Int64(rawChunk.count)),
                previewByteCount: boundedData.count,
                encodingName: bomDecoded.encodingName,
                isTruncatedByBytes: isTruncatedByBytes,
                isTruncatedByLines: truncatedByLines
            )
        }

        // 3. Binary detection (check first 8 KB for NUL bytes)
        let probeWindow = boundedData.prefix(8192)
        if probeWindow.contains(0x00) {
            return SourceFileSnapshot(
                fileName: fileName,
                fileExtension: fileExtension,
                content: .binary,
                totalByteCount: max(totalByteCount, Int64(rawChunk.count)),
                previewByteCount: 0,
                encodingName: "Binary"
            )
        }

        // 4. UTF-8 decoding (trimming an incomplete trailing multibyte sequence if truncated by byte limit)
        let utf8SafeData = isTruncatedByBytes ? trimIncompleteTrailingUTF8(boundedData) : boundedData
        if let utf8Text = String(data: utf8SafeData, encoding: .utf8) {
            let (trimmedText, truncatedByLines) = truncateLines(utf8Text, maxLines: maxLines)
            return SourceFileSnapshot(
                fileName: fileName,
                fileExtension: fileExtension,
                content: .text(trimmedText),
                totalByteCount: max(totalByteCount, Int64(rawChunk.count)),
                previewByteCount: utf8SafeData.count,
                encodingName: "UTF-8",
                isTruncatedByBytes: isTruncatedByBytes,
                isTruncatedByLines: truncatedByLines
            )
        }

        // 5. Foundation encoding detection & legacy single-byte fallbacks
        var converted: NSString?
        var usedLossy: ObjCBool = false
        let detectedRaw = NSString.stringEncoding(
            for: boundedData,
            encodingOptions: nil,
            convertedString: &converted,
            usedLossyConversion: &usedLossy
        )
        if detectedRaw != 0, let decoded = converted as String? {
            let enc = String.Encoding(rawValue: detectedRaw)
            let name = String.localizedName(of: enc)
            let (trimmedText, truncatedByLines) = truncateLines(decoded, maxLines: maxLines)
            return SourceFileSnapshot(
                fileName: fileName,
                fileExtension: fileExtension,
                content: .text(trimmedText),
                totalByteCount: max(totalByteCount, Int64(rawChunk.count)),
                previewByteCount: boundedData.count,
                encodingName: name.isEmpty ? "Detected" : name,
                isTruncatedByBytes: isTruncatedByBytes,
                isTruncatedByLines: truncatedByLines
            )
        }

        let fallbackText = String(decoding: boundedData, as: UTF8.self)
        let (trimmedText, truncatedByLines) = truncateLines(fallbackText, maxLines: maxLines)
        return SourceFileSnapshot(
            fileName: fileName,
            fileExtension: fileExtension,
            content: .text(trimmedText),
            totalByteCount: max(totalByteCount, Int64(rawChunk.count)),
            previewByteCount: boundedData.count,
            encodingName: "UTF-8 (Lossy)",
            isTruncatedByBytes: isTruncatedByBytes,
            isTruncatedByLines: truncatedByLines
        )
    }

    private static func decodeWithBOMIfPresent(_ data: Data) -> (text: String, encodingName: String)? {
        let bytes = [UInt8](data.prefix(4))
        if bytes.count >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF {
            let payload = trimIncompleteTrailingUTF8(data.dropFirst(3))
            if let str = String(data: payload, encoding: .utf8) {
                return (str, "UTF-8 BOM")
            }
        }
        if bytes.count >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF {
            let evenLength = (data.count - 2) & ~1
            let payload = data.dropFirst(2).prefix(evenLength)
            if let str = String(data: payload, encoding: .utf16BigEndian) {
                return (str, "UTF-16 BE")
            }
        }
        if bytes.count >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE {
            if bytes.count >= 4 && bytes[2] == 0x00 && bytes[3] == 0x00 {
                let alignedLength = (data.count - 4) & ~3
                let payload = data.dropFirst(4).prefix(alignedLength)
                if let str = String(data: payload, encoding: .utf32LittleEndian) {
                    return (str, "UTF-32 LE")
                }
            }
            let evenLength = (data.count - 2) & ~1
            let payload = data.dropFirst(2).prefix(evenLength)
            if let str = String(data: payload, encoding: .utf16LittleEndian) {
                return (str, "UTF-16 LE")
            }
        }
        if bytes.count >= 4 && bytes[0] == 0x00 && bytes[1] == 0x00 && bytes[2] == 0xFE && bytes[3] == 0xFF {
            let alignedLength = (data.count - 4) & ~3
            let payload = data.dropFirst(4).prefix(alignedLength)
            if let str = String(data: payload, encoding: .utf32BigEndian) {
                return (str, "UTF-32 BE")
            }
        }
        return nil
    }

    private static func trimIncompleteTrailingUTF8(_ data: Data) -> Data {
        guard !data.isEmpty else { return data }
        // Try decoding directly first (fast path)
        if String(data: data, encoding: .utf8) != nil {
            return data
        }
        // Step back up to 3 trailing bytes in case truncation split a 2–4 byte UTF-8 sequence
        for dropCount in 1...min(3, data.count) {
            let slice = Data(data.dropLast(dropCount))
            if String(data: slice, encoding: .utf8) != nil {
                return slice
            }
        }
        return data
    }

    private static func truncateLines(_ text: String, maxLines: Int) -> (String, Bool) {
        guard maxLines > 0, !text.isEmpty else { return (text, false) }
        var newlineCount = 0
        var idx = text.startIndex
        while idx < text.endIndex {
            let ch = text[idx]
            if ch == "\n" {
                newlineCount += 1
                if newlineCount >= maxLines {
                    let next = text.index(after: idx)
                    // If the only character left is EOF, we didn't actually truncate lines
                    if next == text.endIndex {
                        return (text, false)
                    }
                    return (String(text[..<idx]), true)
                }
            }
            idx = text.index(after: idx)
        }
        return (text, false)
    }
}
