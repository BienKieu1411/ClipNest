import Foundation

func runSnippetTests() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)   // 2027-01-15 08:00:00 UTC
    let utc = TimeZone(identifier: "UTC")!
    let u = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
    func expand(_ body: String, clip: String? = nil) -> String {
        Snippet(title: "t", body: body).expanded(now: now, clipboard: clip, uuid: u, timeZone: utc)
    }

    expect(expand("{date}") == "2027-01-15", "date (got \(expand("{date}")))")
    expect(expand("{time}") == "08:00", "time (got \(expand("{time}")))")
    expect(expand("{datetime}") == "2027-01-15 08:00", "datetime")
    expect(expand("a {clipboard} b", clip: "X") == "a X b", "clipboard")
    expect(expand("a {clipboard} b", clip: nil) == "a  b", "missing clipboard is empty")
    expect(expand("{uuid}") == "11111111-2222-3333-4444-555555555555", "uuid")
    expect(expand("Hi {foo} {date}") == "Hi {foo} 2027-01-15", "unknown placeholder untouched, known replaced")
    expect(expand("{clipboard}", clip: "{date}") == "{date}", "clipboard content is not expanded again")

    let dir = makeTempDir()
    let a = SnippetStore(directory: dir)
    let s1 = a.add(title: "Email", body: "me@x.com")
    var s2 = a.add(title: "Sig", body: "Best")
    s2.body = "Regards"
    a.update(s2)
    a.flush()
    let b = SnippetStore(directory: dir)
    expect(b.snippets.map(\.title) == ["Email", "Sig"], "persisted in order (got \(b.snippets.map(\.title)))")
    expect(b.snippets[1].body == "Regards", "update persisted")
    b.delete(s1.id)
    b.flush()
    expect(SnippetStore(directory: dir).snippets.map(\.title) == ["Sig"], "delete persisted")

    // corrupt file: start empty, keep a .bad copy
    let bad = makeTempDir()
    try? Data("not json".utf8).write(to: bad.appendingPathComponent("snippets.json"))
    let c = SnippetStore(directory: bad)
    expect(c.snippets.isEmpty, "corrupt file starts empty")
    expect(FileManager.default.fileExists(atPath: bad.appendingPathComponent("snippets.json.bad").path), "corrupt file kept as .bad")
}
