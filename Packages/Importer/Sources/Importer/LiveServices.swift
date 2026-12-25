extension RecipeImporter.Services {
    static var live: Self {
        let loader = WebLoader()
        return Self(
            load: { try await loader.load($0, maxBytes: $1) },
            extractWithModel: { try await OnDeviceModel.extract(from: $0) },
            recognizeText: { try await ImageReader.recognizeText(in: $0) },
            thumbnail: { ImageReader.thumbnail(from: $0) }
        )
    }
}
