import Foundation

/// O arrasto vira caminhada: para que lado ela anda e em que ritmo, a partir da posição do cursor.
struct Caminhada {
    enum Ritmo: String { case parada = "perfil-parada", andando = "perfil-andando", correndo = "perfil-correndo" }
    private(set) var lado = 0, ritmo = Ritmo.parada
    private var extremo: Double?, antes: (x: Double, y: Double, t: Double)?
    private(set) var rapidez = 0.0
    /// Só o movimento para os lados a põe de perfil. Para inverter, é preciso voltar um pouco: tremor da mão não conta.
    mutating func passou(x: Double, y: Double, em t: Double) {
        guard let a = antes, let e = extremo else { antes = (x, y, t); extremo = x; return }
        if lado == 0 { if abs(x - e) >= 6 { lado = x > e ? 1 : -1; extremo = x } }
        else if (x - e) * Double(lado) > 0 { extremo = x }
        else if abs(x - e) >= 12 { lado = -lado; extremo = x }
        let dt = max(0.004, t - a.t); rapidez += (hypot(x - a.x, y - a.y) / dt - rapidez) * min(1, dt / 0.09); antes = (x, y, t)
        // Entra no galope acima de 650 pontos por segundo e só volta ao passo abaixo de 400.
        ritmo = rapidez > (ritmo == .correndo ? 400 : 650) ? .correndo : .andando
    }
    /// O cursor parou, com o botão ainda apertado: ela espera de perfil.
    mutating func parou() { ritmo = .parada; rapidez = 0 }
}
