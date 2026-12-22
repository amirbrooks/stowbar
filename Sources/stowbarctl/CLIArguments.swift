struct CLIArguments {
    let values: [String]

    init(_ values: [String]) {
        self.values = values
    }

    func contains(_ value: String) -> Bool {
        values.contains(value)
    }

    func value(after flag: String) -> String? {
        guard let index = values.firstIndex(of: flag) else {
            return nil
        }

        let valueIndex = values.index(after: index)
        guard values.indices.contains(valueIndex) else {
            return nil
        }

        return values[valueIndex]
    }

    /// Like `value(after:)`, but a flag given without a value is an error instead of being ignored.
    func requiredValue(after flag: String) throws -> String? {
        guard contains(flag) else {
            return nil
        }

        guard let value = value(after: flag), !value.hasPrefix("--") else {
            throw CLIError.usage("\(flag) requires a value.")
        }
        return value
    }

    func removing(_ flags: [String]) -> [String] {
        values.filter { !flags.contains($0) }
    }

    func removingValueFlags(_ flags: [String]) -> [String] {
        var removedIndices = Set<Int>()
        for flag in flags {
            guard let index = values.firstIndex(of: flag) else {
                continue
            }
            removedIndices.insert(index)
            let valueIndex = values.index(after: index)
            if values.indices.contains(valueIndex), !values[valueIndex].hasPrefix("--") {
                removedIndices.insert(valueIndex)
            }
        }

        return values.enumerated().compactMap { index, value in
            removedIndices.contains(index) ? nil : value
        }
    }
}
