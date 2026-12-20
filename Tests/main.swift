import AppKit

let board = NSPasteboard.withUniqueName()
defer { board.releaseGlobally() }
let client = Clipboard(board)
var passed = 0
func check(_ result: Bool, _ message: String) {
    if !result { fatalError(message) }
    passed += 1
}
func copy(_ text: String, rich: Bool = true) {
    let item = NSPasteboardItem()
    item.setString(text, forType: .string)
    if rich {
        item.setString("<i>Example</i>", forType: .html)
        item.setData(Data([0, 42, 9]), forType: .init("dev.plain.test"))
    }
    board.clearContents()
    check(board.writeObjects([item]), "write")
}
let text = "\t  👋🏽 café\n  let a = 1  \r\n"
copy(text)
try client.paste(ifCurrent: { true }) {
    check(board.string(forType: .string) == text, "exact code and Unicode")
    check(board.data(forType: .html) == nil, "no formatting")
    let view = NSTextView(frame: .zero)
    check(view.readSelection(from: board, type: .string), "AppKit paste")
    check(view.string == text, "received text")
    return true
}
try client.paste(ifCurrent: { true }) { true }
RunLoop.current.run(until: Date().addingTimeInterval(0.58))
check(board.string(forType: .html) == "<i>Example</i>", "restore after repeat")
check(board.data(forType: .init("dev.plain.test")) == Data([0,42,9]), "restore custom bytes")
copy(text)
try client.paste(ifCurrent: { true }) { true }
copy("newer", rich: false)
client.restore()
check(board.string(forType: .string) == "newer", "new copy wins")
let count = board.changeCount
try client.paste(ifCurrent: { true }) { true }
check(board.changeCount == count, "plain text untouched")
copy(text)
do { try client.paste(ifCurrent: { false }) { fatalError("focus lost") }; fatalError("expected error") }
catch Clipboard.Failure.changed {}
check(board.data(forType: .html) != nil, "no write on focus loss")
do { try client.paste(ifCurrent: { true }) { false }; fatalError("expected error") }
catch Clipboard.Failure.changed {}
check(board.data(forType: .html) != nil, "rollback")
for type in ["public.file-url", "org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "public.png"] {
    let item = NSPasteboardItem()
    item.setData(Data([1]), forType: .init(type))
    if type != "public.png" { item.setString("skip", forType:.string) }
    board.clearContents()
    board.writeObjects([item])
    let version = board.changeCount
    do { try client.paste(ifCurrent: { true }) { fatalError("should not send") }; fatalError("expected refusal") }
    catch Clipboard.Failure.missingText {}
    check(board.changeCount == version, type)
}
let url = "https://example.org/a%2Fb?x=one+two&utm_source=news&x=2%20x&fbclid=1#frag"
let cleaned = "https://example.org/a%2Fb?x=one+two&x=2%20x#frag"
check(Links.cleaned(url) == cleaned, "preserve exact query")
check(Links.cleaned("https://a.com/?UTM_SOURCE=x#top") == "https://a.com/#top", "only tracker")
for s in ["let x = " + url, url + "\n", "https://a.com/#?gclid=1", "https://a.com/?code=x&gclid=1",
          "https://a.com/?utm_source=x&X-Amz-Signature=y", "https://a.com/?sig=a&utm_medium=b",
          "https://a.com/?ref=1&id=2", "mailto:me@example.com?gclid=1", "https://a.com/?redirect=https%3A%2F%2Fy"] {
    check(Links.cleaned(s) == nil, "leave alone: " + s)
}
check(Links.cleaned("https://youtu.be/test?si=abcdef&t=42") == "https://youtu.be/test?t=42", "YouTube timestamp")
check(Links.cleaned("https://x.com/a/status/432?s=20&t=xyz") == "https://x.com/a/status/432", "X status")
check(Links.cleaned("https://www.instagram.com/p/abc/?igsh=key") == "https://www.instagram.com/p/abc/", "Instagram")
check(Links.cleaned("https://open.spotify.com/track/id?si=abcd") == "https://open.spotify.com/track/id", "Spotify")
check(Links.cleaned("https://notyoutube.com/watch?si=ok&t=1") == nil, "unrelated domain")
check(Links.cleaned("https://x.com/search?s=test&t=a") == nil, "unrelated path")
copy(url, rich: false)
try client.paste(cleanLinks: true, ifCurrent: { true }) {
    check(board.string(forType: .string) == cleaned, "clean URL")
    return true
}
client.restore()
check(board.string(forType: .string) == url, "restore unedited URL")
verifyLinks(check)
print("Passed \(passed) checks using a private pasteboard.")
