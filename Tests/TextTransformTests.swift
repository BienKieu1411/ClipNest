import Foundation

func runTextTransformTests() {
    expect(TextTransform.trim.apply("  a b \n") == "a b", "trim")
    expect(TextTransform.uppercase.apply("abc") == "ABC", "uppercase")
    expect(TextTransform.lowercase.apply("AbC") == "abc", "lowercase")
    expect(TextTransform.titleCase.apply("hello wORLD") == "Hello World", "title case (got \(TextTransform.titleCase.apply("hello wORLD") ?? "nil"))")
    expect(TextTransform.removeLineBreaks.apply("a\nb\r\nc") == "a b c", "remove line breaks")
    expect(TextTransform.sortLines.apply("b\na\nc") == "a\nb\nc", "sort lines")
    expect(TextTransform.uniqueLines.apply("a\nb\na") == "a\nb", "unique lines keeps first")

    let pretty = TextTransform.jsonPretty.apply("{\"b\":1,\"a\":2}")
    expect(pretty == "{\n  \"a\" : 2,\n  \"b\" : 1\n}", "json pretty sorted (got \(pretty ?? "nil"))")
    expect(TextTransform.jsonPretty.apply("{") == nil, "invalid json is nil")
    expect(TextTransform.jsonMinify.apply("{ \"a\" : 1,\n \"b\": [1, 2] }") == "{\"a\":1,\"b\":[1,2]}", "json minify")

    expect(TextTransform.urlEncode.apply("a b&c") == "a%20b%26c", "url encode")
    expect(TextTransform.urlDecode.apply("a%20b%26c") == "a b&c", "url decode")
    expect(TextTransform.base64Encode.apply("hi") == "aGk=", "base64 encode")
    expect(TextTransform.base64Decode.apply("aGk=") == "hi", "base64 decode")
    expect(TextTransform.base64Decode.apply("not base64!") == nil, "bad base64 is nil")

    expect(TextTransform.stripTracking.apply("https://a.com/p?utm_source=x&id=7&fbclid=Z#h") == "https://a.com/p?id=7#h", "strip tracking keeps other params")
    expect(TextTransform.stripTracking.apply("https://a.com/p?utm_medium=x&gclid=1") == "https://a.com/p", "only tracking params drops the ?")
    expect(TextTransform.stripTracking.apply("hello") == nil, "non-URL not applicable")
    expect(TextTransform.stripTracking.apply("https://a.com/p?id=7") == nil, "nothing to strip is not applicable")
    expect(TextTransform.trim.apply("abc") == nil, "no-op transform is not applicable")
}
