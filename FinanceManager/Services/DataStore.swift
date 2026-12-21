import Foundation
import SwiftData

/// Создание хранилища SwiftData.
/// Файл базы явно получает класс защиты NSFileProtectionComplete (НФТ-06):
/// по умолчанию у сторонних приложений класс C, при котором файл доступен после первой разблокировки.
enum DataStore {

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(AppSchema.models)
        if inMemory {
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            return try ModelContainer(for: schema, configurations: config)
        }
        let directory = try storeDirectory()
        let url = directory.appending(path: "Finance.store")
        let config = ModelConfiguration(schema: schema, url: url)
        let container = try ModelContainer(for: schema, configurations: config)
        try protect(directory: directory)
        return container
    }

    private static func storeDirectory() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        let dir = base.appending(path: "Store", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Ставит класс защиты на папку и все файлы базы (основной файл, -wal, -shm).
    private static func protect(directory: URL) throws {
        let fm = FileManager.default
        let attrs: [FileAttributeKey: Any] = [.protectionKey: FileProtectionType.complete]
        try fm.setAttributes(attrs, ofItemAtPath: directory.path(percentEncoded: false))
        for file in try fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
            try fm.setAttributes(attrs, ofItemAtPath: file.path(percentEncoded: false))
        }
    }
}
