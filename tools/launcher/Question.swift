#if canImport(FoundationModels)
import FoundationModels
#endif

func answer(_ question: String) async -> String {
    #if canImport(FoundationModels)
    if #available(macOS 26.0, *), SystemLanguageModel.default.isAvailable {
        do {
            let session = LanguageModelSession(instructions: "Answer briefly in three sentences or less.")
            return try await session.respond(to: question).content
        } catch { return "No answer available. Try a shorter question." }
    }
    #endif
    return "Apple’s on-device model is unavailable. Press Esc to return to search."
}
