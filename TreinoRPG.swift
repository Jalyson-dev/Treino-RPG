import SwiftUI

// MARK: - Modelo

struct Entry: Codable, Identifiable { var id = UUID(); var date: Date; var text: String; var xp: Int }
struct Item: Identifiable { let id: String; let name: String; let slot: String; let level: Int; let color: Color; let emoji: String }
struct Gain { var muscles: [String: Int] = [:]; var stats: [String: Int] = [:]; var xp = 0; var recognized = 0 }
struct Game: Codable {
    var muscles: [String: Int] = [:]
    var stats: [String: Int] = [:]
    var totalXP = 0
    var streak = 0
    var lastDay: Date? = nil
    var history: [Entry] = []
    var equipped: [String: String] = [:]
}

let muscleNames = ["peito", "ombros", "bracos", "pernas", "abdomen"]
let muscleLabel = ["peito": "Peito", "ombros": "Ombros", "bracos": "Braços", "pernas": "Pernas", "abdomen": "Abdômen"]
let statNames = ["forca", "resistencia", "agilidade"]
let statLabel = ["forca": "Força", "resistencia": "Resistência", "agilidade": "Agilidade"]

let catalog: [Item] = [
    Item(id: "faixa", name: "Faixa Vermelha", slot: "cabeca", level: 2, color: .red, emoji: "🎽"),
    Item(id: "camisa_treino", name: "Camisa de Treino", slot: "camisa", level: 2, color: .blue, emoji: "👕"),
    Item(id: "tenis_run", name: "Tênis de Corrida", slot: "tenis", level: 3, color: .orange, emoji: "👟"),
    Item(id: "fones", name: "Fones", slot: "fones", level: 4, color: .black, emoji: "🎧"),
    Item(id: "time_vermelho", name: "Camisa Time Vermelho", slot: "camisa", level: 5, color: .red, emoji: "⚽️"),
    Item(id: "time_verde", name: "Camisa Time Verde", slot: "camisa", level: 6, color: .green, emoji: "⚽️"),
    Item(id: "bone", name: "Boné", slot: "cabeca", level: 7, color: .indigo, emoji: "🧢"),
    Item(id: "regata_pro", name: "Regata Pro", slot: "camisa", level: 9, color: Color(white: 0.12), emoji: "💪"),
    Item(id: "tenis_pro", name: "Tênis Pro", slot: "tenis", level: 10, color: .purple, emoji: "👟"),
    Item(id: "fones_ouro", name: "Fones Dourados", slot: "fones", level: 12, color: .yellow, emoji: "🎧"),
    Item(id: "coroa", name: "Coroa", slot: "cabeca", level: 15, color: .yellow, emoji: "👑")
]

func lvl(_ xp: Int) -> Int { Int((Double(xp) / 40).squareRoot()) + 1 }
func prog(_ xp: Int) -> Double {
    let l = lvl(xp)
    let a = 40 * (l - 1) * (l - 1)
    let b = 40 * l * l
    return Double(xp - a) / Double(b - a)
}

// MARK: - Leitura do treino

let groups: [([String], [String])] = [
    (["supino", "peito", "crucifixo", "flexão", "flexao", "peck", "voador"], ["peito"]),
    (["desenvolvimento", "ombro", "elevação", "elevacao", "remada alta", "militar"], ["ombros"]),
    (["rosca", "tríceps", "triceps", "bíceps", "biceps", "francesa", "mergulho", "paralela"], ["bracos"]),
    (["puxada", "remada", "barra fixa", "pulley", "costas"], ["bracos", "ombros"]),
    (["agachamento", "leg", "perna", "afundo", "stiff", "panturrilha", "extensora", "flexora", "hack", "terra", "glúteo", "gluteo"], ["pernas"]),
    (["abdominal", "prancha", "abdomen", "abdômen", "infra", "canivete"], ["abdomen"])
]
let cardioWords = ["corrida", "correr", "esteira", "bike", "bicicleta", "caminhada", "natação", "natacao", "nado", "pular corda", "hiit", "remo", "elíptico", "eliptico"]

func numbers(_ s: String) -> [Double] {
    s.components(separatedBy: CharacterSet(charactersIn: "0123456789.").inverted).compactMap { Double($0) }
}

func parse(_ text: String) -> Gain {
    var g = Gain()
    let seps = CharacterSet(charactersIn: ",;\n")
    for raw in text.lowercased().components(separatedBy: seps) {
        let s = raw.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { continue }
        let n = numbers(s)
        let isCardio = cardioWords.contains { s.contains($0) }
        var ms: [String] = []
        for (words, targets) in groups {
            if words.contains(where: { s.contains($0) }) { ms += targets }
        }
        if isCardio {
            let a = n.first ?? 10
            let mins = n.count > 1 ? n[1] : 0
            let base = a * (s.contains("km") ? 10 : 1) + mins / 2
            let x = max(Int(base), 5)
            g.xp += x; g.recognized += 1
            g.stats["resistencia", default: 0] += x
            g.stats["agilidade", default: 0] += x / 2
            g.muscles["pernas", default: 0] += x / 2
        } else if !ms.isEmpty {
            var sets = 3.0, reps = 10.0, kg = 20.0
            if n.count >= 2 { sets = n[0]; reps = n[1] }
            if n.count >= 3 { kg = n[2] }
            let x = max(Int(sets * reps * (1 + kg / 40) / 2), 5)
            g.xp += x; g.recognized += 1
            g.stats["forca", default: 0] += x
            g.stats["agilidade", default: 0] += x / 6
            for m in Set(ms) { g.muscles[m, default: 0] += x }
        }
    }
    return g
}

// MARK: - Estado

final class Store: ObservableObject {
    @Published var g: Game { didSet { save() } }
    init() {
        if let d = UserDefaults.standard.data(forKey: "treinorpg.v2"),
           let x = try? JSONDecoder().decode(Game.self, from: d) { g = x } else { g = Game() }
    }
    func save() {
        if let d = try? JSONEncoder().encode(g) { UserDefaults.standard.set(d, forKey: "treinorpg.v2") }
    }
    var level: Int { lvl(g.totalXP) }
    var mlevels: [String: Int] {
        var r: [String: Int] = [:]
        for m in muscleNames { r[m] = lvl(g.muscles[m] ?? 0) }
        return r
    }
    func commit(_ text: String, _ gain: Gain) {
        var n = g
        for (k, v) in gain.muscles { n.muscles[k, default: 0] += v }
        for (k, v) in gain.stats { n.stats[k, default: 0] += v }
        n.totalXP += gain.xp
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        if let last = n.lastDay {
            let d = cal.dateComponents([.day], from: last, to: today).day ?? 0
            if d == 1 { n.streak += 1 } else if d > 1 { n.streak = 1 }
        } else { n.streak = 1 }
        n.lastDay = today
        n.history.append(Entry(date: Date(), text: text, xp: gain.xp))
        g = n
    }
}

// MARK: - Personagem

func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
    Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
}
func el(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h))
}

func drawHero(_ c: inout GraphicsContext, _ size: CGSize, _ t: Double, _ ml: [String: Int], _ eq: [String: String], _ level: Int) {
    let k = size.height / 330
    c.translateBy(x: (size.width - 240 * k) / 2, y: 0)
    c.scaleBy(x: k, y: k)
    let b = CGFloat(sin(t * 1.7) * 0.5 + 0.5)
    let sway = CGFloat(sin(t * 1.7 + 0.8)) * 1.5
    let skin = Color(red: 0.93, green: 0.74, blue: 0.58)
    let dark = Color(red: 0.78, green: 0.58, blue: 0.44)
    let hair = Color(red: 0.15, green: 0.10, blue: 0.08)
    func lv(_ n: String) -> CGFloat { CGFloat(min(ml[n] ?? 1, 12)) }
    func item(_ slot: String) -> Item? { catalog.first { $0.id == eq[slot] } }

    let tw: CGFloat = (70 + lv("peito") * 3 + lv("ombros") * 3) * (1 + 0.025 * b)
    let top: CGFloat = 98 - 2 * b
    let th: CGFloat = 112 + 4 * b
    let hy: CGFloat = 60 - 2.5 * b

    if level >= 10 {
        c.fill(el(10, 30, 220, 270), with: .color(Color.yellow.opacity(0.10 + 0.12 * Double(b))))
    }
    c.fill(el(50, 298, 140, 16), with: .color(Color.black.opacity(0.28)))

    // pernas, shorts e tênis
    let lw: CGFloat = 30 + lv("pernas") * 1.6
    let lx: CGFloat = 118 - lw
    let rx: CGFloat = 122
    c.fill(rr(lx, 200, lw, 92, 12), with: .color(skin))
    c.fill(rr(rx, 200, lw, 92, 12), with: .color(skin))
    let shorts = Color(red: 0.15, green: 0.16, blue: 0.22)
    c.fill(rr(lx - 2, 196, lw + 4, 50, 12), with: .color(shorts))
    c.fill(rr(rx - 2, 196, lw + 4, 50, 12), with: .color(shorts))
    let shoe = item("tenis")?.color ?? Color(white: 0.85)
    c.fill(rr(lx - 6, 286, lw + 10, 18, 9), with: .color(shoe))
    c.fill(rr(rx - 2, 286, lw + 10, 18, 9), with: .color(shoe))

    // braços
    let aw: CGFloat = 16 + lv("bracos") * 1.5
    let sr: CGFloat = 15 + lv("ombros") * 1.1
    let lax: CGFloat = 120 - tw / 2 - aw + 6 - sway
    let rax: CGFloat = 120 + tw / 2 - 6 + sway
    c.fill(rr(lax, top + 14, aw, 100, aw / 2), with: .color(skin))
    c.fill(rr(rax, top + 14, aw, 100, aw / 2), with: .color(skin))
    c.fill(el(120 - tw / 2 + 2 - sr, top + 18 - sr, sr * 2, sr * 2), with: .color(skin))
    c.fill(el(120 + tw / 2 - 2 - sr, top + 18 - sr, sr * 2, sr * 2), with: .color(skin))

    // pescoço e tronco
    c.fill(rr(108, hy + 18, 24, 30, 8), with: .color(dark))
    c.fill(rr(120 - tw / 2, top, tw, th, 28), with: .color(skin))
    if let sh = item("camisa") {
        c.fill(rr(120 - tw / 2, top, tw, th, 28), with: .color(sh.color))
        c.fill(rr(lax, top + 6, aw, 36, 12), with: .color(sh.color))
        c.fill(rr(rax, top + 6, aw, 36, 12), with: .color(sh.color))
        if sh.id.hasPrefix("time") {
            c.fill(rr(114, top, 12, th, 0), with: .color(Color.white.opacity(0.85)))
        }
    } else {
        c.stroke(Path { p in p.move(to: CGPoint(x: 120, y: top + 10)); p.addLine(to: CGPoint(x: 120, y: top + 40)) },
                 with: .color(dark), lineWidth: 2)
        let ab = ml["abdomen"] ?? 1
        if ab >= 2 {
            let rows = min(3, 1 + ab / 3)
            for r in 0..<rows {
                let y = top + 58 + CGFloat(r) * 15
                c.fill(rr(106, y, 12, 10, 4), with: .color(dark))
                c.fill(rr(122, y, 12, 10, 4), with: .color(dark))
            }
        }
    }

    // cabeça
    c.fill(el(92, hy - 30, 56, 62), with: .color(skin))
    c.fill(el(90, hy - 34, 60, 38), with: .color(hair))
    let blink = t.truncatingRemainder(dividingBy: 4.3) < 0.14
    if blink {
        for ex in [105.0, 129.0] {
            c.stroke(Path { p in p.move(to: CGPoint(x: ex, y: hy + 8)); p.addLine(to: CGPoint(x: ex + 7, y: hy + 8)) },
                     with: .color(.black), lineWidth: 2)
        }
    } else {
        c.fill(el(105, hy + 3, 6, 9), with: .color(.black))
        c.fill(el(129, hy + 3, 6, 9), with: .color(.black))
    }
    c.stroke(Path { p in p.move(to: CGPoint(x: 112, y: hy + 21)); p.addQuadCurve(to: CGPoint(x: 128, y: hy + 21), control: CGPoint(x: 120, y: hy + 28)) },
             with: .color(dark), lineWidth: 2)

    // acessórios da cabeça e fones
    if let h = item("cabeca") {
        if h.id == "faixa" {
            c.fill(rr(90, hy - 8, 60, 8, 3), with: .color(h.color))
        } else if h.id == "bone" {
            c.fill(el(88, hy - 40, 64, 40), with: .color(h.color))
            c.fill(rr(96, hy - 8, 62, 8, 4), with: .color(h.color))
        } else {
            let pts: [CGPoint] = [CGPoint(x: 94, y: hy - 28), CGPoint(x: 102, y: hy - 50), CGPoint(x: 111, y: hy - 34), CGPoint(x: 120, y: hy - 54),
                                  CGPoint(x: 129, y: hy - 34), CGPoint(x: 138, y: hy - 50), CGPoint(x: 146, y: hy - 28)]
            c.fill(Path { p in p.addLines(pts); p.closeSubpath() }, with: .color(h.color))
        }
    }
    if let f = item("fones") {
        c.stroke(Path { p in p.move(to: CGPoint(x: 88, y: hy + 6)); p.addQuadCurve(to: CGPoint(x: 152, y: hy + 6), control: CGPoint(x: 120, y: hy - 72)) },
                 with: .color(f.color), lineWidth: 5)
        c.fill(rr(82, hy - 2, 12, 22, 5), with: .color(f.color))
        c.fill(rr(146, hy - 2, 12, 22, 5), with: .color(f.color))
    }
}

struct HeroView: View {
    @EnvironmentObject var s: Store
    var body: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                drawHero(&ctx, size, tl.date.timeIntervalSinceReferenceDate, s.mlevels, s.g.equipped, s.level)
            }
        }
    }
}

struct Bar: View {
    var v: Double
    var color: Color
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.12))
                Capsule().fill(color).frame(width: geo.size.width * CGFloat(min(max(v, 0), 1)))
            }
        }.frame(height: 8)
    }
}

// MARK: - Telas

@main
struct TreinoRPGApp: App {
    var body: some Scene { WindowGroup { RootView() } }
}

struct RootView: View {
    @StateObject var s = Store()
    var body: some View {
        TabView {
            HeroTab().tabItem { Label("Herói", systemImage: "person.fill") }
            TrainTab().tabItem { Label("Treinar", systemImage: "dumbbell.fill") }
            ShopTab().tabItem { Label("Loja", systemImage: "bag.fill") }
        }
        .environmentObject(s)
        .preferredColorScheme(.dark)
        .tint(.orange)
    }
}

struct HeroTab: View {
    @EnvironmentObject var s: Store
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 28)
                        .fill(LinearGradient(colors: [Color(red: 0.20, green: 0.12, blue: 0.38), Color(red: 0.07, green: 0.07, blue: 0.14)], startPoint: .top, endPoint: .bottom))
                    HeroView().padding(.vertical, 8)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Nível \(s.level)").font(.title2.bold())
                        Text("🔥 \(s.g.streak) dia(s) seguidos").font(.caption).foregroundColor(.orange)
                    }.padding(16)
                }.frame(height: 340)

                VStack(alignment: .leading, spacing: 6) {
                    HStack { Text("XP total").bold(); Spacer(); Text("\(s.g.totalXP)").foregroundColor(.secondary) }
                    Bar(v: prog(s.g.totalXP), color: .orange)
                }.padding().background(Color.white.opacity(0.07)).cornerRadius(16)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Músculos").font(.headline)
                    ForEach(muscleNames, id: \.self) { m in
                        VStack(spacing: 4) {
                            HStack { Text(muscleLabel[m] ?? m); Spacer(); Text("Nv \(lvl(s.g.muscles[m] ?? 0))").foregroundColor(.secondary) }
                            Bar(v: prog(s.g.muscles[m] ?? 0), color: .pink)
                        }
                    }
                    Text("Atributos").font(.headline).padding(.top, 6)
                    ForEach(statNames, id: \.self) { m in
                        VStack(spacing: 4) {
                            HStack { Text(statLabel[m] ?? m); Spacer(); Text("Nv \(lvl(s.g.stats[m] ?? 0))").foregroundColor(.secondary) }
                            Bar(v: prog(s.g.stats[m] ?? 0), color: .cyan)
                        }
                    }
                }.padding().background(Color.white.opacity(0.07)).cornerRadius(16)
            }.padding()
        }
    }
}

struct TrainTab: View {
    @EnvironmentObject var s: Store
    @State var text = ""
    @State var msg: String? = nil
    var body: some View {
        let gain = parse(text)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Descreva o treino de hoje").font(.headline)
                    TextEditor(text: $text)
                        .scrollContentBackground(.hidden)
                        .padding(10).frame(height: 140)
                        .background(Color.white.opacity(0.08)).cornerRadius(14)
                    Text("Ex.: Supino 4x10 60kg, Corrida 5km 30min").font(.caption).foregroundColor(.secondary)
                    if gain.xp > 0 {
                        Text("+\(gain.xp) XP · \(gain.recognized) exercício(s) reconhecido(s)").foregroundColor(.orange)
                    } else if !text.isEmpty {
                        Text("Nenhum exercício reconhecido ainda").foregroundColor(.secondary)
                    }
                    Button {
                        let old = s.level
                        s.commit(text, gain)
                        text = ""
                        let n = s.level
                        msg = n > old ? "Subiu para o nível \(n)! Veja a Loja: novos itens podem ter sido liberados." : "Treino salvo! +\(gain.xp) XP"
                    } label: {
                        Text("Salvar treino").bold().frame(maxWidth: .infinity).padding()
                            .background(gain.xp > 0 ? Color.orange : Color.gray.opacity(0.4))
                            .foregroundColor(.white).cornerRadius(14)
                    }.disabled(gain.xp == 0)

                    Text("Histórico").font(.headline).padding(.top)
                    ForEach(s.g.history.reversed()) { e in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.text).font(.subheadline)
                            Text("+\(e.xp) XP · \(e.date.formatted(date: .abbreviated, time: .omitted))").font(.caption).foregroundColor(.secondary)
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(12)
                            .background(Color.white.opacity(0.06)).cornerRadius(12)
                    }
                }.padding()
            }
            .navigationTitle("Treinar")
            .alert("Treino RPG", isPresented: Binding(get: { msg != nil }, set: { if !$0 { msg = nil } })) {
                Button("OK") {}
            } message: { Text(msg ?? "") }
        }
    }
}

struct ShopTab: View {
    @EnvironmentObject var s: Store
    let cols = [GridItem(.adaptive(minimum: 100), spacing: 12)]
    var body: some View {
        NavigationStack {
            ScrollView {
                HeroView().frame(height: 230)
                LazyVGrid(columns: cols, spacing: 12) {
                    ForEach(catalog) { it in
                        let open = s.level >= it.level
                        let on = s.g.equipped[it.slot] == it.id
                        Button {
                            if open {
                                if on { s.g.equipped[it.slot] = nil } else { s.g.equipped[it.slot] = it.id }
                            }
                        } label: {
                            VStack(spacing: 6) {
                                Text(open ? it.emoji : "🔒").font(.largeTitle)
                                Text(it.name).font(.caption).multilineTextAlignment(.center)
                                Text(open ? (on ? "Equipado" : "Toque p/ equipar") : "Nível \(it.level)")
                                    .font(.caption2).foregroundColor(on ? .orange : .secondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 110).padding(8)
                            .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(open ? 0.10 : 0.04)))
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(on ? Color.orange : Color.clear, lineWidth: 2))
                            .opacity(open ? 1 : 0.55)
                        }.buttonStyle(.plain)
                    }
                }.padding()
            }.navigationTitle("Loja")
        }
    }
}
