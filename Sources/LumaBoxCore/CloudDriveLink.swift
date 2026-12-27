import Foundation

enum CloudDriveLink {
    static func total(_ range: String?) -> Int? {
        (range?.split(separator: "/").last).flatMap { Int($0) }
    }

    static func resolve(_ url: URL, headers: [String: String], session: URLSession, hops: Int = 0) async throws -> (URL, Int) {
        var request = URLRequest(url: url, timeoutInterval: 20)
        for (field, value) in headers { request.setValue(value, forHTTPHeaderField: field) }
        request.setValue("bytes=0-0", forHTTPHeaderField: "Range")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw TVError.invalidURL }
        if (http.value(forHTTPHeaderField: "Content-Type") ?? "").contains("json"), hops < 2,
           let answer = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
           let next = ((answer["data"] as? [String: Any])?["redirect_url"] as? String).flatMap(URL.init(string:)) {
            return try await resolve(next, headers: headers, session: session, hops: hops + 1)
        }
        guard (200..<300).contains(http.statusCode) else { throw TVError.http(http.statusCode) }
        let final = http.url ?? url
        if let range = http.value(forHTTPHeaderField: "Content-Range"), let total = range.split(separator: "/").last.flatMap({ Int($0) }) {
            return (final, total)
        }
        let length = Int(http.expectedContentLength)
        guard length > 1 else { throw TVError.unsupported(L10n.text("%@ didn't return a link for this file. Try again.", final.host ?? "")) }
        return (final, length)
    }
}
