/// Whether macOS keeps the keyboard light off and ignores levels set by apps. macOS also calls the light suppressed when
/// it's turned all the way down, so at level 0 only the light sensor's reading of a bright room counts.
public func keyboardIsKeptOff(isAutomatic: Bool, isSuppressed: Bool, isBrightRoom: Bool, level: Double) -> Bool {
    isAutomatic && (isBrightRoom || (isSuppressed && level > 0))
}
