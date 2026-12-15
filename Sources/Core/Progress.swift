import Foundation

@MainActor
final class SalvageProgress: ObservableObject {
    @Published var bestScore: Int {
        didSet { defaults.set(bestScore, forKey: Keys.best) }
    }
    @Published var runs: Int {
        didSet { defaults.set(runs, forKey: Keys.runs) }
    }
    @Published var recovered: Int {
        didSet { defaults.set(recovered, forKey: Keys.recovered) }
    }

    private let defaults: UserDefaults

    private enum Keys {
        static let best = "sg.best"
        static let runs = "sg.runs"
        static let recovered = "sg.recovered"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.bestScore = defaults.integer(forKey: Keys.best)
        self.runs = defaults.integer(forKey: Keys.runs)
        self.recovered = defaults.integer(forKey: Keys.recovered)
    }

    func record(score: Int, recovered done: Bool) {
        runs += 1
        if score > bestScore { bestScore = score }
        if done { recovered += 1 }
    }
}
