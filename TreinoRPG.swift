import SwiftUI

// MARK: - Modelos

enum Muscle: String, CaseIterable {
    case peito = "Peito", costas = "Costas", ombros = "Ombros"
    case bracos = "Braços", abdomen = "Abdômen", pernas = "Pernas"
}

enum Attr: String, CaseIterable {
    case forca = "Força", resistencia = "Resistência", agilidade = "Agilidade"
    case flexibilidade = "Flexibilidade", vitalidade = "Vitalidade"
}

struct Workout: Identifiable, Codable {
    var id = UUID()
    var date: Date
    var text: String
}

enum Kind { case strength, hold, cardio, flex }

struct Rule {
    let name: String
    let keys: [String]
    let kind: Kind
    let muscles: [Muscle: Double]
}

struct Exercise: Identifiable {
    let id = UUID()
    let name: String
    let detail: String
    let xp: Double
    let muscles: [Muscle: Double]
    let attrs: [Attr: Double]
}

// MARK: - Leitura do texto

enum Parser {
    // A ordem importa: nomes específicos vêm antes dos genéricos.
    static let rules: [Rule] = [
        Rule(name: "Tríceps", keys: ["triceps", "frances", "supino fechado", "mergulho"], kind: .strength, muscles: [.bracos: 1]),
        Rule(name: "Mesa/cadeira flexora", keys: ["flexora"], kind: .strength, muscles: [.pernas: 1]),
        Rule(name: "Rosca", keys: ["rosca", "biceps"], kind: .strength, muscles: [.bracos: 1]),
        Rule(name: "Crucifixo inverso", keys: ["crucifixo inverso", "face pull"], kind: .strength, muscles: [.ombros: 0.6, .costas: 0.4]),
        Rule(name: "Supino", keys: ["supino"], kind: .strength, muscles: [.peito: 0.7, .bracos: 0.15, .ombros: 0.15]),
        Rule(name: "Peitoral", keys: ["crucifixo", "peck", "voador", "crossover", "peito"], kind: .strength, muscles: [.peito: 1]),
        Rule(name: "Flexão de braço", keys: ["flexao", "flexoes"], kind: .strength, muscles: [.peito: 0.6, .bracos: 0.4]),
        Rule(name: "Remada", keys: ["remada"], kind: .strength, muscles: [.costas: 0.8, .bracos: 0.2]),
        Rule(name: "Puxada / barra fixa", keys: ["puxada", "puxador", "barra fixa", "pulldown", "pull up", "costas"], kind: .strength, muscles: [.costas: 0.8, .bracos: 0.2]),
        Rule(name: "Glúteos", keys: ["elevacao pelvica", "gluteo", "hip thrust", "abdutor", "adutor", "abducao", "aducao"], kind: .strength, muscles: [.pernas: 1]),
        Rule(name: "Ombros", keys: ["desenvolvimento", "elevacao lateral", "elevacao frontal", "ombro", "militar", "encolhimento"], kind: .strength, muscles: [.ombros: 1]),
        Rule(name: "Agachamento", keys: ["agachamento", "agachei", "hack"], kind: .strength, muscles: [.pernas: 0.9, .abdomen: 0.1]),
        Rule(name: "Levantamento terra", keys: ["terra", "stiff"], kind: .strength, muscles: [.pernas: 0.6, .costas: 0.4]),
        Rule(name: "Pernas", keys: ["leg", "extensora", "panturrilha", "afundo", "passada", "bulgaro", "perna"], kind: .strength, muscles: [.pernas: 1]),
        Rule(name: "Prancha", keys: ["prancha", "isometria"], kind: .hold, muscles: [.abdomen: 1]),
        Rule(name: "Abdominal", keys: ["abdomina", "abdomen", "infra", "obliquo"], kind: .strength, muscles: [.abdomen: 1]),
        Rule(name: "Corrida", keys: ["corrida", "corri", "correr", "esteira", "trote"], kind: .cardio, muscles: [.pernas: 0.3]),
        Rule(name: "Bike", keys: ["bike", "bicicleta", "pedal", "spinning"], kind: .cardio, muscles: [.pernas: 0.3]),
        Rule(name: "Caminhada", keys: ["caminhada", "caminhei", "caminhar"], kind: .cardio, muscles: [.pernas: 0.15]),
        Rule(name: "Natação", keys: ["natacao", "nadei", "nadar"], kind: .cardio, muscles: [.costas: 0.2, .ombros: 0.2]),
        Rule(name: "Cardio", keys: ["cardio", "eliptico", "transport", "escada", "pular corda", "pulei corda", "hiit", "futebol", "luta", "boxe"], kind: .cardio, muscles: [.pernas: 0.2]),
        Rule(name: "Alongamento / mobilidade", keys: ["alongamento", "alonguei", "alongar", "yoga", "ioga", "mobilidade", "pilates"], kind: .flex, muscles: [:])
    ]

    static func normalize(_ s: String) -> String {
        let folded = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "pt_BR")).lowercased()
        return folded.replacingOccurrences(of: "(\\d),(\\d)", with: "$1.$2", options: .regularExpression)
    }

    static func rule(for s: String) -> Rule? {
        let padded = " " + s.replacingOccurrences(of: "-", with: " ")
        return rules.first { r in r.keys.contains { padded.contains(" " + $0) } }
    }

    static func numbers(_ pattern: String, _ s: String) -> [Double]? {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        var out: [Double] = []
        for i in 1..<m.numberOfRanges {
            if let r = Range(m.range(at: i), in: s), let v = Double(s[r]) { out.append(v) }
        }
        return out
    }

    // Junta pedaços como "supino, 4x10, 60kg" no mesmo exercício.
    static func segments(_ text: String) -> [String] {
        let clean = normalize(text).replacingOccurrences(of: "(, |\\+|;)", with: "\n", options: .regularExpression)
        var result: [String] = []
        var pending = ""
        for line in clean.split(separator: "\n") {
            let piece = String(line)
            if rule(for: piece) != nil {
                result.append(pending + " " + piece)
                pending = ""
            } else if result.isEmpty {
                pending += " " + piece
            } else {
                result[result.count - 1] += " " + piece
            }
        }
        return result
    }

    static func parse(_ text: String) -> [Exercise] {
        segments(text).compactMap { exercise(from: $0) }
    }

    static func exercise(from s: String) -> Exercise? {
        guard let r = rule(for: s) else { return nil }
        let num = "(\\d+(?:\\.\\d+)?)"

        var sets = 3.0, reps = 10.0, kg = 0.0
        var guessed = true
        if let v = numbers("(\\d+)\\s*(?:x|series?(?:\\s*de)?)\\s*(\\d+)", s), v.count == 2 {
            sets = v[0]; reps = v[1]; guessed = false
        }
        if let v = numbers(num + "\\s*(?:kg|quilos?\\b|kilos?\\b)", s), let w = v.first {
            kg = w
        } else if let v = numbers("\\d+\\s*x\\s*\\d+\\s*x\\s*" + num, s), let w = v.first {
            kg = w
        }
        sets = min(sets, 15); reps = min(reps, 100); kg = min(kg, 500)

        var minutes = 0.0
        if let h = numbers(num + "\\s*(?:h|horas?)\\b", s)?.first { minutes += h * 60 }
        if let m = numbers(num + "\\s*(?:min|minutos?)\\b", s)?.first { minutes += m }

        var xp = 0.0
        var detail = ""
        var attrs: [Attr: Double] = [:]

        switch r.kind {
        case .strength:
            xp = sets * reps * (1 + kg / 50)
            detail = "\(Int(sets))x\(Int(reps))"
            if kg > 0 { detail += " · \(String(format: "%g", kg)) kg" }
            if guessed { detail += " (séries estimadas)" }
            let heavy = reps <= 8
            attrs = [.forca: heavy ? 0.85 : 0.65, .resistencia: heavy ? 0.15 : 0.35]
        case .hold:
            var seconds = numbers("(\\d+)\\s*(?:s|seg|segundos?)\\b", s)?.first ?? 0
            if seconds == 0 { seconds = minutes > 0 ? minutes * 60 : 30 }
            let n = numbers("(\\d+)\\s*(?:x|series?)", s)?.first ?? 1
            xp = min(n * seconds, 1800) / 3
            detail = "\(Int(n))x \(Int(seconds)) s"
            attrs = [.resistencia: 0.6, .forca: 0.4]
        case .cardio:
            var km = numbers(num + "\\s*(?:km|quilometros?)\\b", s)?.first ?? 0
            if km == 0, let m = numbers("(\\d+)\\s*(?:m|metros)\\b", s)?.first { km = m / 1000 }
            var effort = minutes
            if effort == 0 { effort = km > 0 ? km * (r.name == "Bike" ? 3 : 7) : 20 }
            effort = min(effort, 300)
            xp = effort * 3
            var parts: [String] = []
            if km > 0 { parts.append("\(String(format: "%g", km)) km") }
            if minutes > 0 { parts.append("\(Int(minutes)) min") }
            detail = parts.isEmpty ? "20 min (estimado)" : parts.joined(separator: " · ")
            attrs = [.resistencia: 0.65, .agilidade: 0.35]
        case .flex:
            let effort = min(minutes > 0 ? minutes : 10, 120)
            xp = effort * 3
            detail = "\(Int(effort)) min"
            attrs = [.flexibilidade: 0.85, .agilidade: 0.15]
        }

        let muscleXP = r.muscles.mapValues { $0 * xp }
        var attrXP = attrs.mapValues { $0 * xp }
        attrXP[.vitalidade] = xp * 0.2
        return Exercise(name: r.name, detail: detail, xp: xp, muscles: muscleXP, attrs: attrXP)
    }
}

// MARK: - Progresso

func level(_ xp: Double) -> Int { Int((1 + (1 + 0.08 * xp).squareRoot()) / 2) }
func xpFloor(_ lv: Int) -> Double { 50 * Double(lv) * Double(lv - 1) }
func progress(_ xp: Double) -> Double {
    let lv = level(xp)
    return (xp - xpFloor(lv)) / (xpFloor(lv + 1) - xpFloor(lv))
}

struct Hero {
    var total = 0.0
    var muscles: [Muscle: Double] = [:]
    var attrs: [Attr: Double] = [:]

    init(_ workouts: [Workout]) {
        for w in workouts {
            for e in Parser.parse(w.text) {
                total += e.xp
                for (k, v) in e.muscles { muscles[k, default: 0] += v }
                for (k, v) in e.attrs { attrs[k, default: 0] += v }
            }
        }
    }

    var title: String {
        switch level(total) {
        case ..<3: return "Novato"
        case 3..<6: return "Aprendiz de Ferro"
        case 6..<10: return "Guerreiro"
        case 10..<15: return "Gladiador"
        case 15..<20: return "Campeão"
        default: return "Lenda da Academia"
        }
    }

    // 0 = sem ganho, 1 = máximo
    func size(_ m: Muscle) -> CGFloat {
        let lv = Double(level(muscles[m] ?? 0))
        return CGFloat(min(1, (lv - 1).squareRoot() / 4.5))
    }
}

final class Store: ObservableObject {
    @Published var workouts: [Workout] = [] {
        didSet {
            if let data = try? JSONEncoder().encode(workouts) {
                UserDefaults.standard.set(data, forKey: "workouts")
            }
        }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: "workouts"),
           let saved = try? JSONDecoder().decode([Workout].self, from: data) {
            workouts = saved
        }
    }

    var streak: Int {
        let cal = Calendar.current
        let days = Set(workouts.map { cal.startOfDay(for: $0.date) })
        var day = cal.startOfDay(for: Date())
        // Um dia de descanso não quebra a sequência.
        var count = 0, misses = 0
        while misses < 2 {
            if days.contains(day) { count += 1; misses = 0 } else { misses += 1 }
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }

    var backup: String {
        let f = DateFormatter()
        f.dateFormat = "dd/MM/yyyy"
        return workouts.map { "\(f.string(from: $0.date))\n\($0.text)" }.joined(separator: "\n\n")
    }
}

// MARK: - Personagem

struct Torso: Shape {
    var top: CGFloat
    var bottom: CGFloat
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX - top / 2, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX + top / 2, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX + bottom / 2, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX - bottom / 2, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

struct Avatar: View {
    let hero: Hero
    private let skin = Color(red: 0.87, green: 0.64, blue: 0.47)

    private var outfit: Color {
        switch level(hero.total) {
        case ..<3: return .gray
        case 3..<6: return .green
        case 6..<10: return .blue
        case 10..<15: return .purple
        case 15..<20: return .red
        default: return .orange
        }
    }

    var body: some View {
        let shoulders = 66 + 34 * hero.size(.ombros) + 14 * hero.size(.costas)
        let waist = 50 + 10 * hero.size(.abdomen)
        let arm = 15 + 17 * hero.size(.bracos)
        let leg = 22 + 18 * hero.size(.pernas)
        let armX = shoulders / 2 + arm / 2 - 4

        ZStack {
            if level(hero.total) >= 5 {
                Circle()
                    .fill(RadialGradient(colors: [outfit.opacity(0.55), .clear], center: .center, startRadius: 20, endRadius: 140))
                    .frame(width: 280, height: 280)
            }
            // pernas
            ForEach([-1.0, 1.0], id: \.self) { side in
                Capsule().fill(skin)
                    .frame(width: leg, height: 100)
                    .offset(x: CGFloat(side) * (leg / 2 + 2), y: 76)
                Capsule().fill(Color.black)
                    .frame(width: leg + 8, height: 16)
                    .offset(x: CGFloat(side) * (leg / 2 + 4), y: 126)
                RoundedRectangle(cornerRadius: 8).fill(Color.indigo)
                    .frame(width: leg + 4, height: 44)
                    .offset(x: CGFloat(side) * (leg / 2 + 1), y: 46)
            }
            // braços
            ForEach([-1.0, 1.0], id: \.self) { side in
                Capsule().fill(skin)
                    .frame(width: arm, height: 96)
                    .rotationEffect(.degrees(side * -10))
                    .offset(x: CGFloat(side) * (armX + 6), y: -8)
                Circle().fill(skin)
                    .frame(width: 14 + 24 * hero.size(.ombros))
                    .offset(x: CGFloat(side) * (shoulders / 2 - 2), y: -44)
            }
            // tronco
            Torso(top: shoulders, bottom: waist).fill(outfit)
                .frame(width: 180, height: 90)
                .offset(y: -10)
            // peitoral
            HStack(spacing: 3) {
                ForEach(0..<2, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.white.opacity(Double(0.35 * hero.size(.peito))))
                        .frame(width: 22 + 12 * hero.size(.peito), height: 14 + 12 * hero.size(.peito))
                }
            }
            .offset(y: -34)
            // gominhos
            VStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { _ in
                    HStack(spacing: 3) {
                        RoundedRectangle(cornerRadius: 3).frame(width: 12, height: 9)
                        RoundedRectangle(cornerRadius: 3).frame(width: 12, height: 9)
                    }
                }
            }
            .foregroundColor(Color.black.opacity(Double(0.45 * hero.size(.abdomen))))
            .offset(y: 8)
            // cabeça
            Circle().fill(skin).frame(width: 54).offset(y: -84)
            Capsule().fill(Color.brown).frame(width: 52, height: 18).offset(y: -107)
            HStack(spacing: 14) {
                Circle().frame(width: 6)
                Circle().frame(width: 6)
            }
            .foregroundColor(.black)
            .offset(y: -84)
            Capsule().fill(Color.black).frame(width: 16, height: 3).offset(y: -70)
            if level(hero.total) >= 3 {
                Rectangle().fill(Color.red).frame(width: 54, height: 7).offset(y: -97)
            }
            if level(hero.total) >= 10 {
                Text("👑").font(.system(size: 34)).offset(y: -130)
            }
        }
        .frame(height: 300)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Telas

struct StatRow: View {
    let name: String
    let xp: Double
    let color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(name)
                Spacer()
                Text("Nv. \(level(xp))").bold()
            }
            ProgressView(value: progress(xp)).tint(color)
        }
    }
}

struct HeroView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let hero = Hero(store.workouts)
        NavigationStack {
            List {
                Section {
                    Avatar(hero: hero)
                    VStack(spacing: 6) {
                        Text(hero.title).font(.title2.bold())
                        Text("Nível \(level(hero.total)) · \(Int(hero.total)) XP")
                        ProgressView(value: progress(hero.total)).tint(.yellow)
                        Text("🔥 Sequência: \(store.streak) treino(s)").font(.footnote)
                    }
                    .frame(maxWidth: .infinity)
                }
                Section("Atributos") {
                    ForEach(Attr.allCases, id: \.self) { a in
                        StatRow(name: a.rawValue, xp: hero.attrs[a] ?? 0, color: .orange)
                    }
                }
                Section("Músculos") {
                    ForEach(Muscle.allCases, id: \.self) { m in
                        StatRow(name: m.rawValue, xp: hero.muscles[m] ?? 0, color: .cyan)
                    }
                }
            }
            .navigationTitle("Meu Herói")
        }
    }
}

struct TrainView: View {
    @EnvironmentObject var store: Store
    @State private var text = ""
    @State private var date = Date()
    @State private var message = ""
    @State private var showResult = false
    @FocusState private var typing: Bool

    var body: some View {
        let found = Parser.parse(text)
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $text)
                        .frame(minHeight: 160)
                        .focused($typing)
                    DatePicker("Data", selection: $date, in: ...Date(), displayedComponents: .date)
                } header: {
                    Text("Descreva o treino")
                } footer: {
                    Text("Um exercício por linha. Ex.:\nSupino 4x10 60kg\nAgachamento 4x8 80kg\nPrancha 3x45s\nCorrida 5km 30min")
                }
                if !found.isEmpty {
                    Section("Reconhecido") {
                        ForEach(found) { e in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(e.name)
                                    Text(e.detail).font(.caption).foregroundColor(.secondary)
                                }
                                Spacer()
                                Text("+\(Int(e.xp)) XP").foregroundColor(.green)
                            }
                        }
                    }
                }
                Button("Concluir treino ⚔️") { save(found) }
                    .disabled(found.isEmpty)
            }
            .navigationTitle("Treinar")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("OK") { typing = false }
                }
            }
            .alert("Treino salvo!", isPresented: $showResult) {
                Button("Boa!") {}
            } message: {
                Text(message)
            }
        }
    }

    private func save(_ found: [Exercise]) {
        let before = level(Hero(store.workouts).total)
        store.workouts.insert(Workout(date: date, text: text), at: 0)
        store.workouts.sort { $0.date > $1.date }
        let after = level(Hero(store.workouts).total)
        let gained = Int(found.reduce(0) { $0 + $1.xp })
        message = "+\(gained) XP"
        if after > before { message += "\nSUBIU PARA O NÍVEL \(after)! 🎉" }
        text = ""
        date = Date()
        typing = false
        showResult = true
    }
}

struct HistoryView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            List {
                if store.workouts.isEmpty {
                    Text("Nenhum treino ainda.").foregroundColor(.secondary)
                }
                ForEach(store.workouts) { w in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(w.date, style: .date).font(.headline)
                        Text(w.text).font(.subheadline)
                    }
                }
                .onDelete { store.workouts.remove(atOffsets: $0) }
            }
            .navigationTitle("Histórico")
            .toolbar {
                ShareLink(item: store.backup) { Image(systemName: "square.and.arrow.up") }
            }
        }
    }
}

@main
struct TreinoRPGApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup {
            TabView {
                HeroView().tabItem { Label("Herói", systemImage: "person.fill") }
                TrainView().tabItem { Label("Treinar", systemImage: "bolt.fill") }
                HistoryView().tabItem { Label("Histórico", systemImage: "list.bullet") }
            }
            .environmentObject(store)
            .preferredColorScheme(.dark)
        }
    }
}
