import Testing
@testable import stowbarctl

struct CLIOutputTests {
    @Test
    func terminalCodesAreShownNotRun() {
        #expect(CLIOutput.showingHiddenCharacters(in: "a\u{1B}[2Jb\u{9B}c\u{7}\r") == "a\\u{1b}[2Jb\\u{9b}c\\u{7}\\u{d}")
        #expect(CLIOutput.showingHiddenCharacters(in: "Line one\n\tLine two é 👩‍👩‍👧") == "Line one\n\tLine two é 👩‍👩‍👧")
        #expect(CLIOutput.showingHiddenCharacters(in: "one\r\ntwo \u{202E}cba") == "one\ntwo \\u{202e}cba")
        #expect(CLIOutput.showingHiddenCharacters(in: "{\"text\" : \"a\u{9B}b\"}", asJSON: true) == "{\"text\" : \"a\\u009bb\"}")
    }
}
