import SwiftUI

struct SalvageBoardView: View {
    @ObservedObject var game: SalvageGame
    let onDone: () -> Void

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                header
                Spacer(minLength: 10)
                crewRow
                Spacer(minLength: 12)
                lanes
                Spacer(minLength: 12)
                orders
                logLine
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Ink.ground)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Caption(text: "RESIDUE \(game.bodyIndex + 1) / \(SalvageRules.bodies)")
                Spacer()
                Text("TURN \(game.turn)")
                    .font(Face.label(10)).tracking(1.2).foregroundStyle(Ink.dim)
            }
            Text(game.body.name)
                .font(Face.mono(24, weight: .bold))
                .foregroundStyle(Ink.body)
            Text(game.body.note)
                .font(Face.mono(10))
                .foregroundStyle(Ink.dim)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Text("CORRUPTION \(game.body.corruption)")
                    .font(Face.label(10)).tracking(1.1)
                    .foregroundStyle(game.body.corruption == 0 ? Ink.latent : Ink.alarm)
                Spacer()
                Text("CLAMPS \(game.clamps) · KITS \(game.kits)")
                    .font(Face.label(9)).tracking(1.1).foregroundStyle(Ink.dim)
            }
            Meter(value: max(0, game.body.corruption),
                  total: SalvageRules.corruptionByBody[min(game.bodyIndex, SalvageRules.bodies - 1)],
                  tint: Ink.alarm, height: 3)
        }
    }

    private var crewRow: some View {
        HStack(spacing: 8) {
            ForEach(game.crew) { man in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(man.name).font(Face.mono(13, weight: .semibold))
                            .foregroundStyle(man.standing ? Ink.body : Ink.dim)
                        Spacer()
                        Text(man.face).font(Face.mono(14, weight: .bold))
                            .foregroundStyle(man.standing ? Ink.latent : Ink.alarm)
                    }
                    Text(man.role.uppercased())
                        .font(Face.label(8)).tracking(1.0).foregroundStyle(Ink.dim)
                    HStack(spacing: 3) {
                        ForEach(0..<SalvageRules.crewHP, id: \.self) { i in
                            Rectangle()
                                .fill(i < man.hp ? Ink.ok : Ink.rule)
                                .frame(height: 3)
                        }
                    }
                    Text("STRESS \(man.stress)")
                        .font(Face.label(8)).tracking(1.0)
                        .foregroundStyle(man.stress >= 8 ? Ink.alarm : Ink.dim)
                }
                .padding(9)
                .background(Ink.panel)
                .overlay(Rectangle().stroke(Ink.rule, lineWidth: 1))
            }
        }
    }

    private var lanes: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Caption(text: "COVER TWO LANES")
                Spacer()
                Text("COVER \(game.covered.map(String.init).joined(separator: "/"))")
                    .font(Face.label(9)).tracking(1.1).foregroundStyle(Ink.accent)
            }
            HStack(spacing: 8) {
                ForEach(0..<SalvageRules.lanes, id: \.self) { lane in
                    let shards = incoming(lane)
                    Button {
                        game.toggleGuard(lane)
                    } label: {
                        VStack(spacing: 6) {
                            Text("LANE \(lane + 1)")
                                .font(Face.label(9)).tracking(1.1)
                                .foregroundStyle(game.isGuarded(lane) ? Ink.accent : Ink.dim)
                            HStack(spacing: 4) {
                                ForEach(0..<max(1, shards), id: \.self) { _ in
                                    Rectangle()
                                        .fill(shards > 0 ? Ink.alarm.opacity(0.85) : Ink.rule)
                                        .frame(height: 10)
                                }
                            }
                            Text(shards > 0 ? "\(shards) IN" : "CLEAR")
                                .font(Face.label(9)).tracking(1.0)
                                .foregroundStyle(shards > 0 ? Ink.alarm : Ink.dim)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(game.isGuarded(lane) ? Ink.shield.opacity(0.14) : Ink.panel)
                        .overlay(Rectangle().stroke(game.isGuarded(lane) ? Ink.shield.opacity(0.6) : Ink.rule, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func incoming(_ lane: Int) -> Int {
        game.volleyTelegraph.reduce(0) { $0 + ($1.lanes.contains(lane) ? 1 : 0) }
    }

    private var orders: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                orderButton(.isolate, tint: Ink.accent)
                orderButton(.patch, tint: Ink.ok)
                orderButton(.rollback, tint: Ink.latent)
            }
            HStack(spacing: 8) {
                orderButton(.detonate, tint: Ink.alarm)
                orderButton(.repair, tint: Ink.latent)
            }
            Button {
                onDone()
            } label: {
                Text("END RUN")
                    .font(Face.label(10)).tracking(1.2)
                    .foregroundStyle(Ink.dim)
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
            }
            .buttonStyle(.plain)
        }
    }

    private func orderButton(_ order: Order, tint: Color) -> some View {
        let enabled = game.canUse(order)
        return Button {
            game.order(order)
        } label: {
            VStack(spacing: 3) {
                Text(order.title)
                    .font(Face.mono(12, weight: .semibold))
                Text(order.hint)
                    .font(Face.label(8)).tracking(0.8)
                    .opacity(0.75)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(enabled ? tint.opacity(0.12) : Ink.panel)
            .overlay(Rectangle().stroke(enabled ? tint.opacity(0.55) : Ink.rule, lineWidth: 1))
            .foregroundStyle(enabled ? tint : Ink.dim.opacity(0.6))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private var logLine: some View {
        Text(game.logLine)
            .font(Face.label(10)).tracking(1.0)
            .foregroundStyle(Ink.dim)
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
    }
}

struct SalvageReportView: View {
    @ObservedObject var game: SalvageGame
    let onDone: () -> Void

    var body: some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    Caption(text: "SALVAGE REPORT")
                    Text(game.verdict.title)
                        .font(Face.mono(28, weight: .bold))
                        .foregroundStyle(game.verdict == .fragmented ? Ink.alarm : Ink.latent)
                    Text(game.verdict.line)
                        .font(Face.mono(11))
                        .foregroundStyle(Ink.dim)
                        .fixedSize(horizontal: false, vertical: true)
                    SheetRule()
                    HStack(spacing: 16) {
                        stat("SALVAGED", game.salvaged)
                        stat("FRAGMENTS", game.fragments)
                        stat("TURNS", game.turn)
                        stat("SCORE", game.score)
                    }
                    SheetRule()
                    ForEach(game.crew) { man in
                        HStack(spacing: 10) {
                            Text(man.name).font(Face.mono(12, weight: .medium))
                                .foregroundStyle(man.standing ? Ink.body : Ink.dim)
                            Spacer()
                            Text("HP \(man.hp) · STRESS \(man.stress)")
                                .font(Face.label(10)).tracking(1.0).foregroundStyle(Ink.dim)
                        }
                    }
                    SheetRule()
                    InstrumentButton(title: "BACK TO THE BAY") {
                        onDone()
                    }
                    .padding(.top, 4)
                }
                .padding(18)
                .frame(maxWidth: 660, alignment: .leading)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height, alignment: .center)
            }
        }
        .background(Ink.ground)
    }

    private func stat(_ label: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(Face.label(8)).tracking(1.1).foregroundStyle(Ink.dim)
            Text("\(value)").font(Face.mono(18, weight: .semibold)).foregroundStyle(Ink.body)
        }
    }
}
