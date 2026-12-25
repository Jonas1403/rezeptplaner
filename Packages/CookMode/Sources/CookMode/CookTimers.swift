/// Zugang der App zu den Küchentimern.
@MainActor
public enum CookTimers {
    /// Gleicht die Timer mit dem System ab. Bei jedem Aktivwerden der App aufrufen, der erste Aufruf stellt sie wieder her.
    /// Fragt nie nach einer Erlaubnis.
    public static func refresh() async {
        await CookTimerStore.shared.refresh()
    }
}
