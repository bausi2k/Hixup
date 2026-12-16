import Testing
@testable import HixupCore

@Suite struct WatchedProcessListTests {
    @Test func addingTrimsAndSkipsDuplicatesAndBlanks() {
        var list = WatchedProcessList(names: ["Citrix Viewer"])
        let added = list.add("  Teams  ")
        let duplicate = list.add("Citrix Viewer")
        let blank = list.add("   ")
        #expect(added)
        #expect(!duplicate)
        #expect(!blank)
        #expect(list.names == ["Citrix Viewer", "Teams"])
    }

    @Test func removingDropsOnlyTheSelectedNames() {
        var list = WatchedProcessList(names: ["a", "b", "c"])
        list.remove(["b", "x"])
        #expect(list.names == ["a", "c"])
    }

    @Test func candidatesAreUniqueSortedNotYetWatchedAndFiltered() {
        let list = WatchedProcessList(names: ["Citrix Viewer"])
        let running = ["Safari", "Citrix Viewer", "zsh", "Safari", "Google Chrome Helper (GPU)", "Google Chrome"]
        #expect(list.candidates(running: running) == ["Google Chrome", "Google Chrome Helper (GPU)", "Safari", "zsh"])
        #expect(list.candidates(running: running, query: "chrome") == ["Google Chrome", "Google Chrome Helper (GPU)"])
    }
}
