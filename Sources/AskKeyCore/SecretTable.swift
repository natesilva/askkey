public enum SecretTable {
    public static func lines(for secrets: [(name: SecretName, policy: Policy?)]) -> [String] {
        guard !secrets.isEmpty else {
            return []
        }
        let rows = [("NAME", "APPROVAL")] + secrets.map { ($0.name.description, $0.policy?.rawValue ?? "unknown") }
        let width = rows.map(\.0.count).max() ?? 0
        return rows.map { name, approval in
            name + String(repeating: " ", count: width - name.count + 2) + approval
        }
    }
}
