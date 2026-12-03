import AVFoundation
import PhotosUI
import SwiftUI

enum PrimalStyle {
    static let ink = Color(white: 0.10)
    static let canvas = Color(white: 0.84)
    static let paper = Color(white: 0.96)
    static let chrome = Color(white: 0.89)
    static let muted = Color(white: 0.32)
    static let rule = Color(white: 0.62)

    static let body = Font.custom("Verdana", size: 14, relativeTo: .body)
    static let small = Font.custom("Verdana", size: 12, relativeTo: .footnote)
    static let button = Font.custom("Verdana-Bold", size: 14, relativeTo: .body)
    static let utility = Font.custom("CourierNewPS-BoldMT", size: 12, relativeTo: .caption)
    static let heading = Font.custom("Georgia-Bold", size: 30, relativeTo: .largeTitle)
}

struct PrimalButtonStyle: ButtonStyle {
    var prominent = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let dark = prominent && isEnabled
        let highlight = dark ? Color(white: 0.42) : .white
        let shadow = dark ? Color.black : PrimalStyle.rule

        configuration.label
            .font(PrimalStyle.button)
            .multilineTextAlignment(.center)
            .foregroundStyle(dark ? .white : isEnabled ? PrimalStyle.ink : PrimalStyle.muted)
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(dark ? PrimalStyle.ink : isEnabled ? PrimalStyle.chrome : PrimalStyle.canvas)
            .overlay(alignment: .top) {
                Rectangle().fill(pressed ? shadow : highlight).frame(height: 2).padding(1)
            }
            .overlay(alignment: .leading) {
                Rectangle().fill(pressed ? shadow : highlight).frame(width: 2).padding(1)
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(pressed ? highlight : shadow).frame(height: 2).padding(1)
            }
            .overlay(alignment: .trailing) {
                Rectangle().fill(pressed ? highlight : shadow).frame(width: 2).padding(1)
            }
            .overlay(Rectangle().strokeBorder(PrimalStyle.ink, lineWidth: 1))
            .contentShape(Rectangle())
    }
}

struct PrimalPanel<Content: View>: View {
    let title: String
    let icon: String
    var detail: String? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Label(title, systemImage: icon)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                if let detail {
                    Text(detail)
                        .accessibilityLabel("\(detail) characters")
                }
            }
            .font(PrimalStyle.utility)
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PrimalStyle.ink)

            content()
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(PrimalStyle.paper)
        }
        .overlay(Rectangle().strokeBorder(PrimalStyle.ink, lineWidth: 1))
    }
}

struct ScanView: View {
    @StateObject private var model = ScanModel()
    @AppStorage("apiBaseURL") private var apiBaseURL = ScanView.defaultServer
    @State private var photo: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var showingSettings = false
    @State private var importingPhoto = false
    @FocusState private var editingText: Bool

    private static var defaultServer: String {
        if let configured = Bundle.main.object(forInfoDictionaryKey: "APIBaseURL") as? String,
           !configured.isEmpty { return configured }
        #if DEBUG && targetEnvironment(simulator)
        return "http://localhost:8000"
        #else
        return ""
        #endif
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        brand.id("masthead")
                        if let result = model.result {
                            ResultView(result: result)
                            Button("Scan another label", systemImage: "camera") { model.reset() }
                                .buttonStyle(PrimalButtonStyle(prominent: true))
                                .accessibilityIdentifier("newScan")
                            Button("Edit this ingredient list", systemImage: "pencil") { model.editIngredients() }
                                .buttonStyle(PrimalButtonStyle())
                        } else {
                            captureControls
                            ingredientEditor
                            if model.isBusy || importingPhoto {
                                HStack(spacing: 10) {
                                    ProgressView().tint(PrimalStyle.ink)
                                    Text(importingPhoto ? "Opening your photo…" : model.progress)
                                        .font(PrimalStyle.small)
                                }
                                .accessibilityElement(children: .combine)
                            }
                            Button("Understand this label", systemImage: "arrow.right") {
                                editingText = false
                                model.evaluate(server: apiBaseURL)
                            }
                            .buttonStyle(PrimalButtonStyle(prominent: true))
                            .accessibilityIdentifier("evaluateLabel")
                            .disabled(model.isBusy || importingPhoto || model.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                            Text("Photos stay on your phone. Only the ingredient text you confirm is sent for evaluation.")
                                .font(PrimalStyle.small)
                                .foregroundStyle(PrimalStyle.muted)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: 600)
                    .frame(maxWidth: .infinity)
                }
                .onChange(of: model.result != nil) { _, _ in
                    scroll.scrollTo("masthead", anchor: .top)
                }
            }
            .background(PrimalStyle.canvas.ignoresSafeArea())
            .foregroundStyle(PrimalStyle.ink)
            .tint(PrimalStyle.ink)
            .font(PrimalStyle.body)
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { editingText = false }
                }
            }
            .sheet(isPresented: $showingSettings) { ConnectionView(server: $apiBaseURL) }
            .fullScreenCover(isPresented: $showingCamera) {
                CameraCapture(onImage: { data in
                    showingCamera = false
                    model.recognize(data)
                }, onCancel: { showingCamera = false })
                .ignoresSafeArea()
            }
            .onChange(of: photo) { _, item in
                guard let item else { return }
                importingPhoto = true
                Task { @MainActor in
                    defer { importingPhoto = false; photo = nil }
                    do {
                        guard let data = try await item.loadTransferable(type: Data.self),
                              data.count <= 25_000_000 else {
                            throw ScanError.message("Choose a photo smaller than 25 MB.")
                        }
                        model.recognize(data)
                    } catch {
                        model.errorMessage = "Could not open this photo. Choose another or enter the text."
                    }
                }
            }
            .alert("Let’s try that again", isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { if !$0 { model.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { model.errorMessage = nil }
            } message: {
                Text(model.errorMessage ?? "")
            }
        }
    }

    private var brand: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text("PRIMAL")
                    .font(PrimalStyle.utility)
                    .tracking(2)
                Spacer(minLength: 4)
                Button("Connection", systemImage: "gearshape") { showingSettings = true }
                    .font(PrimalStyle.utility)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 44)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(PrimalStyle.rule).frame(width: 1)
                    }
                    .buttonStyle(.plain)
                    .disabled(model.isBusy || importingPhoto)
            }
            .padding(.leading, 14)
            .background(PrimalStyle.chrome)

            Rectangle().fill(PrimalStyle.ink).frame(height: 1)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Ingredient Scanner")
                        .font(PrimalStyle.heading)
                        .accessibilityAddTraits(.isHeader)
                    Text("Photograph a label or enter its ingredients to check them against the draft whole-food rules.")
                        .font(PrimalStyle.small)
                        .foregroundStyle(PrimalStyle.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "barcode")
                    .font(.system(size: 42, weight: .regular))
                    .accessibilityHidden(true)
            }
            .padding(14)
            .background(PrimalStyle.paper)
        }
        .overlay(Rectangle().strokeBorder(PrimalStyle.ink, lineWidth: 1))
    }

    private var captureControls: some View {
        PrimalPanel(title: "GET THE LABEL", icon: "camera") {
            VStack(alignment: .leading, spacing: 8) {
                Button("Photograph a label", systemImage: "camera.viewfinder") {
                    Task { await openCamera() }
                }
                .buttonStyle(PrimalButtonStyle(prominent: true))

                PhotosPicker(selection: $photo, matching: .images) {
                    Label("Choose a photo", systemImage: "photo.on.rectangle")
                }
                .buttonStyle(PrimalButtonStyle())
            }
        }
        .disabled(model.isBusy || importingPhoto)
    }

    private var ingredientEditor: some View {
        PrimalPanel(title: "INGREDIENT LIST", icon: "text.alignleft", detail: "\(model.text.count)/8000") {
            VStack(alignment: .leading, spacing: 10) {
                Text("Enter the full ingredient list, separated by commas. Correct any text the camera missed.")
                    .font(PrimalStyle.small)
                    .foregroundStyle(PrimalStyle.muted)

                TextEditor(text: $model.text)
                    .font(PrimalStyle.body)
                    .frame(minHeight: 118)
                    .padding(6)
                    .scrollContentBackground(.hidden)
                    .background(.white)
                    .overlay(Rectangle().strokeBorder(PrimalStyle.ink, lineWidth: editingText ? 2 : 1))
                    .focused($editingText)
                    .accessibilityLabel("Ingredient list")
                    .accessibilityIdentifier("ingredientText")
                    .accessibilityHint("Review and correct recognized text before submitting")
                    .disabled(model.isBusy || importingPhoto)

                if model.text.count > 8000 {
                    Label("The ingredient list exceeds 8,000 characters.", systemImage: "exclamationmark.square")
                        .font(PrimalStyle.small)
                }

                if model.text.isEmpty {
                    Button("Try an example: oats, almonds, honey", systemImage: "text.badge.plus") {
                        model.text = "oats, almonds, honey"
                    }
                    .buttonStyle(PrimalButtonStyle())
                    .accessibilityIdentifier("exampleLabel")
                    .disabled(model.isBusy || importingPhoto)
                }
            }
        }
    }

    @MainActor
    private func openCamera() async {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            model.errorMessage = "This device has no available camera. Choose a photo or enter ingredients instead."
            return
        }
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        guard granted else {
            model.errorMessage = "Camera access is off. Enable it in iPhone Settings → Primal, or choose a photo."
            return
        }
        showingCamera = true
    }
}

struct ConnectionView: View {
    @Binding var server: String
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PrimalPanel(title: "CONNECTION", icon: "gearshape") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Backend address")
                            .font(PrimalStyle.button)
                        TextField("https://your-api.example.com", text: $draft)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .accessibilityLabel("API base URL")
                            .padding(10)
                            .frame(minHeight: 44)
                            .background(.white)
                            .overlay(Rectangle().strokeBorder(PrimalStyle.ink, lineWidth: 1))
                        Text("Use the root address of your Django server. Text you submit is sent to this address.")
                            .font(PrimalStyle.small)
                            .foregroundStyle(PrimalStyle.muted)
                    }
                }

                PrimalPanel(title: "PRIVACY", icon: "lock") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Photos and recognized text are kept only in the active scan. There are no accounts or saved scan history. The API address is saved on this device.")
                        Text("The draft model describes ingredient preferences, not medical advice or allergen safety.")
                    }
                    .font(PrimalStyle.small)
                }

                Button("Save") {
                    server = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                    dismiss()
                }
                .buttonStyle(PrimalButtonStyle(prominent: true))
                .disabled(APIClient.validatedURL(draft) == nil)

                Button("Cancel") { dismiss() }
                    .buttonStyle(PrimalButtonStyle())
            }
            .padding(16)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background(PrimalStyle.canvas.ignoresSafeArea())
        .foregroundStyle(PrimalStyle.ink)
        .font(PrimalStyle.body)
        .tint(PrimalStyle.ink)
        .onAppear { draft = server }
    }
}
