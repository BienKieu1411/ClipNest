import Foundation

func runJoinTests() {
    let parts = ["a", "b", "c"]
    expect(JoinSeparator.newline.join(parts) == "a\nb\nc", "newline")
    expect(JoinSeparator.space.join(parts) == "a b c", "space")
    expect(JoinSeparator.comma.join(parts) == "a, b, c", "comma")
    expect(JoinSeparator.none.join(parts) == "abc", "none")
    expect(JoinSeparator.newline.join([]) == "", "empty")

    var s = PasteStack(ids: [])
    expect(s.isFinished && s.next() == nil && s.remaining == 0, "empty stack")
    let ids = [UUID(), UUID(), UUID()]
    s = PasteStack(ids: ids)
    expect(s.remaining == 3 && !s.isFinished, "fresh stack")
    expect(s.next() == ids[0] && s.next() == ids[1] && s.remaining == 1, "yields in order")
    expect(s.next() == ids[2] && s.isFinished && s.next() == nil, "ends with nil")
    s = PasteStack(ids: [ids[0]])
    expect(s.next() == ids[0] && s.isFinished, "single item stack")
}
