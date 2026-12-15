import SwiftUI

@main
struct SalvageApp: App {
    @StateObject private var progress = SalvageProgress()

    var body: some Scene {
        WindowGroup {
            SalvageRoot()
                .environmentObject(progress)
                .preferredColorScheme(.dark)
                .tint(Ink.accent)
        }
    }
}

struct SalvageRoot: View {
    private var route: String? {
        ProcessInfo.processInfo.arguments
            .first { $0.hasPrefix("--screen=") }?
            .replacingOccurrences(of: "--screen=", with: "")
    }

    var body: some View {
        ZStack {
            Ink.ground.ignoresSafeArea()
            if let route {
                SalvagePreview(name: route)
            } else {
                SalvageHome()
            }
        }
    }
}

struct SalvagePreview: View {
    let name: String

    var body: some View {
        switch name {
        case "bench":
            SalvageBoardView(game: SalvageGame.previewBench()) {}
        case "quiet":
            SalvageBoardView(game: SalvageGame.previewQuiet()) {}
        case "report":
            SalvageReportView(game: SalvageGame.previewReport()) {}
        case "lost":
            SalvageReportView(game: SalvageGame.previewLost()) {}
        default:
            SalvageHome()
        }
    }
}

struct SalvageHome: View {
    @EnvironmentObject private var progress: SalvageProgress
    @State private var session: Bay?

    struct Bay: Identifiable {
        let id = UUID()
        let game: SalvageGame
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 13) {
                    masthead
                    dailyCard
                    bayCard
                    crewLegend
                    rules
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .frame(maxWidth: 660, alignment: .leading)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height, alignment: .center)
            }
            .background(Ink.ground)
        }
        .fullScreenCover(item: $session) { item in
            Deployed(game: item.game) { session = nil }
        }
    }

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 6) {
            Caption(text: "COMPILE ERRORS")
            Text("SALVAGE")
                .font(Face.mono(34, weight: .bold))
                .foregroundStyle(Ink.body)
            Text("Three build artifacts went feral. You are the recovery crew: cover the lanes, cut the corruption down, and decide what gets repaired and what gets blown apart.")
                .font(Face.mono(11))
                .foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
            SheetRule().padding(.top, 4)
        }
    }

    private var dailyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Caption(text: "DAILY RESIDUE")
                Spacer()
                Text(SalvageGame.todayKey())
                    .font(Face.label(10)).tracking(1.2).foregroundStyle(Ink.accent)
            }
            Text("THE SAME VOLLEY FOR EVERYONE")
                .font(Face.mono(17, weight: .semibold)).foregroundStyle(Ink.body)
            Text("One seed per date: the same three residues and the same report lanes, for every crew that takes the bay today.")
                .font(Face.mono(10)).foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
            InstrumentButton(title: "DEPLOY TODAY'S CREW") {
                Tap.settle()
                session = Bay(game: SalvageGame(seedKey: SalvageGame.todayKey(), isDaily: true))
            }
            .padding(.top, 2)
        }
        .padding(14)
        .background(Ink.panel)
        .overlay(Rectangle().stroke(Ink.accent.opacity(0.35), lineWidth: 1))
    }

    private var bayCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Caption(text: "OPEN BAY")
                Spacer()
                Text("BEST \(progress.bestScore)")
                    .font(Face.label(10)).tracking(1.2).foregroundStyle(Ink.dim)
            }
            Text("A bay nobody has walked into yet. Three residues, fresh crew.")
                .font(Face.mono(11)).foregroundStyle(Ink.dim)
            InstrumentButton(title: "TAKE A FRESH BAY") {
                Tap.settle()
                session = Bay(game: SalvageGame(seedKey: "BAY-\(Int.random(in: 1000...9999))"))
            }
            HStack(spacing: 14) {
                Text("RUNS \(progress.runs)")
                Text("LINES SAVED \(progress.recovered)")
                Spacer()
            }
            .font(Face.label(9)).tracking(1.1).foregroundStyle(Ink.dim)
        }
        .padding(14)
        .background(Ink.panel)
    }

    private var crewLegend: some View {
        VStack(alignment: .leading, spacing: 10) {
            Caption(text: "FIVE ORDERS")
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading),
                                GridItem(.flexible(), alignment: .leading)], spacing: 9) {
                legend("ISOLATE", "Cut two points of corruption for one clamp.")
                legend("PATCH", "Heal the weakest crewman, cut one corruption.")
                legend("ROLLBACK", "Undo the last hit. The crew pays in stress.")
                legend("DETONATE", "Five corruption at once. Everyone pays.")
                legend("REPAIR", "Only when a body is quiet: salvage it.")
            }
        }
        .padding(14)
        .background(Ink.panel)
    }

    private func legend(_ title: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(Face.mono(11, weight: .semibold)).foregroundStyle(Ink.body)
            Text(note).font(Face.mono(9)).foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var rules: some View {
        VStack(alignment: .leading, spacing: 8) {
            Caption(text: "HOW A SALVAGE RUNS")
            ruleLine("1", "Pick two of three lanes to cover, then give an order. Report errors that land in the open lane hit the crew.")
            ruleLine("2", "Corruption is the body's health. Cut it to zero and the body goes quiet — repair it, or blow it apart.")
            ruleLine("3", "Repair counts as salvaged; detonation counts as fragments. Both cost the crew something.")
            ruleLine("4", "Stress adds up. A crewman at ten stress burns out, and a crew with nobody standing loses the line.")
        }
        .padding(14)
        .background(Ink.panel)
    }

    private func ruleLine(_ n: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(n).font(Face.mono(11, weight: .semibold))
                .foregroundStyle(Ink.accent).frame(width: 14, alignment: .leading)
            Text(text).font(Face.mono(10)).foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            SheetRule()
            Text("OFFLINE · NO ACCOUNT · NO ADS · NO PURCHASES")
                .font(Face.label(9)).tracking(1.3).foregroundStyle(Ink.dim)
            Text("A Compile Errors salvage game")
                .font(Face.label(9)).tracking(1.1).foregroundStyle(Ink.dim.opacity(0.7))
        }
        .padding(.top, 4)
    }
}

struct Deployed: View {
    @ObservedObject var game: SalvageGame
    let onClose: () -> Void
    @EnvironmentObject private var progress: SalvageProgress

    var body: some View {
        Group {
            if game.runEnded {
                SalvageReportView(game: game) {
                    progress.record(score: game.score, recovered: game.verdict == .recovered)
                    onClose()
                }
            } else {
                SalvageBoardView(game: game) {
                    game.phase = .report
                    game.verdict = game.salvaged >= 2 ? .recovered : (game.salvaged >= 1 ? .patchwork : .fragmented)
                }
            }
        }
    }
}
