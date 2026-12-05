import SwiftUI
import Foundation
import UIKit
import CryptoKit
import UniformTypeIdentifiers
import ImageIO

@main
struct PrivacyCleanerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

struct ContentView: View {
    @State private var uuid = UUID().uuidString
    @State private var result = "等待操作"
    @State private var importing = false
    @State private var mode = "scan"
    @State private var confirmClean = false
    @State private var sharing = false
    @State private var outputURL: URL?

    let accent = Color(
        red: 0.25,
        green: 0.87,
        blue: 0.69
    )

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Image(systemName: "shield.checkered")
                        .font(.system(size: 65))
                        .foregroundStyle(accent)

                    Text("隐私净化助手")
                        .font(.largeTitle.bold())

                    Text("PRIVACY CLEANER V1.0")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("系统版本")
                            .foregroundStyle(.secondary)

                        Text("iOS " + UIDevice.current.systemVersion)
                            .font(.title2.bold())
                            .foregroundStyle(accent)

                        Text("本地处理 · 无数据上传")
                            .font(.caption)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(Color.white.opacity(0.07))
                    .cornerRadius(18)

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible()),
                            GridItem(.flexible())
                        ],
                        spacing: 12
                    ) {
                        tile("随机标识", "fingerprint") {
                            uuid = UUID().uuidString
                            result = "随机 UUID：\n" + uuid
                        }

                        tile("文件检测", "doc.text.magnifyingglass") {
                            mode = "scan"
                            importing = true
                        }

                        tile("照片净化", "photo") {
                            mode = "photo"
                            importing = true
                        }

                        tile("存储检测", "internaldrive") {
                            checkStorage()
                        }

                        tile("文件备份", "externaldrive") {
                            mode = "backup"
                            importing = true
                        }

                        tile("缓存清理", "trash") {
                            confirmClean = true
                        }

                        tile("隐私设置", "lock.shield") {
                            result = """
                            建议检查：
                            1. 关闭 App 跟踪权限
                            2. 限制定位权限
                            3. 检查照片访问权限
                            4. 检查 VPN 与描述文件
                            5. 开启 App 隐私报告
                            """
                        }

                        tile("游戏清理", "gamecontroller") {
                            result = """
                            设置 → 通用 → iPhone 储存空间

                            选择游戏并删除 App。
                            请先确认账号及重要数据已备份。

                            本工具无法访问其他 App 的私有数据。
                            """
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("操作结果")
                            .font(.headline)
                            .foregroundStyle(accent)

                        Text(result)
                            .font(.system(size: 14))
                            .textSelection(.enabled)
                            .frame(
                                maxWidth: .infinity,
                                alignment: .leading
                            )

                        Button("复制结果") {
                            UIPasteboard.general.string = result
                        }
                        .foregroundStyle(accent)

                        if let url = outputURL {
                            ShareLink(item: url) {
                                Label(
                                    "导出处理后的文件",
                                    systemImage: "square.and.arrow.up"
                                )
                            }
                            .foregroundStyle(accent)
                        }
                    }
                    .padding()
                    .background(Color.white.opacity(0.07))
                    .cornerRadius(18)

                    Text("仅处理系统授权的数据")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .background(
                Color(
                    red: 0.035,
                    green: 0.067,
                    blue: 0.118
                )
            )
            .navigationBarTitleDisplayMode(.inline)
        }
        .fileImporter(
            isPresented: $importing,
            allowedContentTypes: mode == "photo"
                ? [.image] : [.data]
        ) { selection in
            switch selection {
            case .success(let url):
                processFile(url)
            case .failure(let error):
                result = error.localizedDescription
            }
        }
        .alert(
            "清理本应用缓存？",
            isPresented: $confirmClean
        ) {
            Button("取消", role: .cancel) {}
            Button("确认清理", role: .destructive) {
                cleanCache()
            }
        } message: {
            Text("仅删除本应用缓存，不影响其他应用。")
        }
    }

    func tile(
        _ name: String,
        _ icon: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 27))
                    .foregroundStyle(accent)

                Text(name)
                    .font(.headline)
                    .foregroundStyle(.white)
            }
            .frame(
                maxWidth: .infinity,
                minHeight: 85,
                alignment: .leading
            )
            .padding()
            .background(Color.white.opacity(0.07))
            .cornerRadius(16)
        }
        .buttonStyle(.plain)
    }

    func processFile(_ url: URL) {
        outputURL = nil
        let accessed = url.startAccessingSecurityScopedResource()

        defer {
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let values = try url.resourceValues(
                forKeys: [.fileSizeKey, .isRegularFileKey]
            )

            guard values.isRegularFile == true,
                  let size = values.fileSize,
                  size <= 50 * 1024 * 1024 else {
                result = "仅支持 50 MB 以内的普通文件。"
                return
            }

            let data = try Data(contentsOf: url)

            guard data.count <= 50 * 1024 * 1024 else {
                result = "文件超过大小限制。"
                return
            }

            if mode == "scan" {
                let hash = SHA256.hash(data: data)
                    .map { String(format: "%02x", $0) }
                    .joined()

                let elf = data.starts(
                    with: [0x7F, 0x45, 0x4C, 0x46]
                )

                result = """
                文件：\(url.lastPathComponent)
                大小：\(data.count) 字节
                ELF 程序：\(elf ? "是" : "未发现")
                SHA-256：
                \(hash)

                注意：此检测不等于病毒扫描。
                """
            } else if mode == "backup" {
                let folder = FileManager.default
                    .temporaryDirectory
                    .appendingPathComponent(UUID().uuidString)

                try FileManager.default.createDirectory(
                    at: folder,
                    withIntermediateDirectories: true
                )

                let destination = folder
                    .appendingPathComponent(url.lastPathComponent)

                try data.write(
                    to: destination,
                    options: [.atomic, .completeFileProtection]
                )

                outputURL = destination
                result = "备份副本已生成，请导出至安全位置。此副本未进行独立密码加密。"
            } else if mode == "photo" {
                guard let source = CGImageSourceCreateWithData(
                    data as CFData, nil
                ) else {
                    result = "无法读取图片。"
                    return
                }

                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 4096
                ]

                guard let image = CGImageSourceCreateThumbnailAtIndex(
                    source, 0, options as CFDictionary
                ),
                let clean = UIImage(cgImage: image)
                    .jpegData(compressionQuality: 0.95) else {
                    result = "图片处理失败。"
                    return
                }

                let destination = FileManager.default
                    .temporaryDirectory
                    .appendingPathComponent(
                        UUID().uuidString + ".jpg"
                    )

                try clean.write(
                    to: destination,
                    options: [.atomic, .completeFileProtection]
                )

                outputURL = destination
                result = "已重新编码照片，移除原始 EXIF 和 GPS 元数据。原照片保持不变，请导出新照片。"
            }
        } catch {
            result = "操作失败：" + error.localizedDescription
        }
    }

    func checkStorage() {
        do {
            let attributes = try FileManager.default
                .attributesOfFileSystem(
                    forPath: NSHomeDirectory()
                )

            let total = (attributes[.systemSize] as? NSNumber)?
                .doubleValue ?? 0

            let free = (attributes[.systemFreeSize] as? NSNumber)?
                .doubleValue ?? 0

            result = String(
                format: "文件系统容量：%.2f GB\n可用空间：%.2f GB",
                total / 1_000_000_000,
                free / 1_000_000_000
            )
        } catch {
            result = error.localizedDescription
        }
    }

    func cleanCache() {
        let manager = FileManager.default

        guard let folder = manager.urls(
            for: .cachesDirectory,
            in: .userDomainMask
        ).first else {
            result = "无法获取缓存目录。"
            return
        }

        do {
            let files = try manager.contentsOfDirectory(
                at: folder,
                includingPropertiesForKeys: nil
            )

            var count = 0
            var failed = 0

            for file in files {
                do {
                    try manager.removeItem(at: file)
                    count += 1
                } catch {
                    failed += 1
                }
            }

            result = """
            本应用缓存清理完成。
            成功：\(count) 项
            失败：\(failed) 项
            未操作其他应用数据。
            """
        } catch {
            result = error.localizedDescription
        }
    }
}

