import SwiftUI
import PhotosUI
import AVFoundation

@main
struct BiteSafeApp: App {
    var body: some Scene { WindowGroup { ScanView() } }
}

private enum Palette {
    static let forest = Color(red: 0.07, green: 0.28, blue: 0.21)
    static let meadow = Color(red: 0.76, green: 0.93, blue: 0.67)
    static let paper = Color(red: 0.96, green: 0.97, blue: 0.95)
    static let muted = Color(red: 0.28, green: 0.37, blue: 0.32)
    static let border = Color(red: 0.82, green: 0.87, blue: 0.82)
}

struct ScanView: View {
    @AppStorage("selected") private var saved = Allergen.allCases.map(\.rawValue).joined(separator: "|")
    @AppStorage("custom") private var custom = ""
    @State private var source = ""
    @State private var photo: PhotosPickerItem?
    @State private var replacementPhoto: PhotosPickerItem?
    @State private var status = ""
    @State private var scannedPhoto = false
    @State private var retakeRequested = false
    @State private var working = false
    @State private var restaurant = ""
    @State private var isMenu = false
    @State private var answers: [String: StaffAnswer] = [:]
    @State private var cameraOpen = false
    @State private var sameDishCapture = false
    @State private var secondaryMenuText = ""
    private struct Reading: Equatable {
        let primary: String
        let secondary: String
    }
    @State private var priorReadings: [Reading] = []
    @State private var priorConfirmed: Set<String> = []
    @State private var profileOpen = false
    @FocusState private var editing: Bool
    private var selected: Set<String> { Set(saved.components(separatedBy: "|")) }
    private var hasText: Bool { !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 10) {
                    Image("ShieldMark").resizable().scaledToFit().padding(1)
                        .frame(width: 40,height: 40).background(Palette.forest,in: RoundedRectangle(cornerRadius: 12))
                        .accessibilityHidden(true)
                    Text("BiteSafe").font(.system(.title,design: .serif,weight: .semibold))
                    Spacer()
                    Button { profileOpen = true } label: {
                        Label("Filters",systemImage: "slider.horizontal.3")
                            .font(.subheadline.weight(.semibold)).padding(.horizontal,13).frame(minHeight:44)
                            .background(.white,in: Capsule()).overlay(Capsule().stroke(Palette.border))
                    }.accessibilityLabel("Allergy filters")
                }
                scanCard
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Text("Menu or label text").font(.headline)
                        Spacer()
                        if editing { Button("Done") { editing = false }.font(.subheadline.bold()) }
                    }
                    ZStack(alignment: .topLeading) {
                        TextEditor(text: Binding(get: { source }, set: { value in
                            scannedPhoto = false
                            secondaryMenuText = ""
                            priorReadings.removeAll()
                            priorConfirmed.removeAll()
                            retakeRequested = false
                            status = ""
                            source = value
                        })).scrollContentBackground(.hidden).focused($editing)
                            .frame(minHeight: 92).disabled(working).accessibilityLabel("Menu or label text")
                        if source.isEmpty {
                            Text("Paste a dish description or ingredient list…")
                                .foregroundStyle(Palette.muted).padding(.horizontal,5).padding(.vertical,8)
                                .allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    if !status.isEmpty { Text(status).font(.footnote).foregroundStyle(Palette.muted) }
                    if retakeRequested || (isMenu && scannedPhoto) {
                        Button { Task { await openCamera(sameDish: true) } } label: {
                            Label(isMenu ? "Guided retake of this dish" : "Retake photo", systemImage: "camera.fill")
                        }.buttonStyle(.borderedProminent).disabled(working)
                        PhotosPicker(selection: $replacementPhoto, matching: .images) {
                            Text("Choose a clearer photo of this dish")
                        }.disabled(working)
                    }
                }.padding(16).background(.white,in: RoundedRectangle(cornerRadius: 18))
                let previous = previousWarnings
                if !previous.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Label("Warnings from earlier photos of this dish", systemImage: "exclamationmark.triangle")
                            .font(.headline)
                        Text(previous.joined(separator: ", "))
                    }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                        .background(.white, in: RoundedRectangle(cornerRadius: 18))
                }
                if hasText || (isMenu && !secondaryMenuText.isEmpty) { results }
                Label {
                    Text("Confirm ingredients and cross-contact with the restaurant or manufacturer before eating.")
                } icon: { Image(systemName: "info.circle") }
                .font(.footnote).foregroundStyle(Palette.muted)
            }.padding(20).frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Palette.paper).foregroundStyle(Palette.forest).tint(Palette.forest)
        .preferredColorScheme(.light)
        .sheet(isPresented: $profileOpen) { filters }
        .fullScreenCover(isPresented: $cameraOpen) {
            CameraCapture(guidedMenu: sameDishCapture && isMenu) { image in
                cameraOpen = false
                guard let image else { return }
                Task { await readCapture(image) }
            }.ignoresSafeArea()
        }
        .onChange(of: source) { _ in answers.removeAll() }
        .onChange(of: saved) { _ in answers.removeAll() }
        .onChange(of: custom) { _ in answers.removeAll() }
        .onChange(of: restaurant) { _ in answers.removeAll() }
        .onChange(of: isMenu) { _ in answers.removeAll() }
        .task(id: photo) { await readPhoto(photo, sameDish: false) }
        .task(id: replacementPhoto) { await readPhoto(replacementPhoto, sameDish: true) }
    }

    private var scanCard: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack(alignment: .top) {
                Text(isMenu ? "Scan a menu" : "Scan a label")
                    .font(.system(.largeTitle, design: .serif, weight: .medium)).foregroundStyle(.white)
                Spacer()
                Image(systemName: "viewfinder").font(.title).foregroundStyle(Palette.meadow).accessibilityHidden(true)
            }
            HStack(spacing: 4) {
                modeButton("Food label", menu: false)
                modeButton("Restaurant menu", menu: true)
            }.padding(4).background(Color.black.opacity(0.20),in: Capsule())
            if isMenu {
                Picker("Restaurant guide", selection: $restaurant) {
                    Text("Other restaurant").tag("")
                    ForEach((RestaurantGuides.bundled?.guides.keys.sorted() ?? []), id: \.self) { Text($0).tag($0) }
                }.pickerStyle(.menu).tint(.white)
            }
            Button {
                Task { await openCamera() }
            } label: {
                Label("Scan with camera", systemImage: "camera.fill")
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 46)
                    .foregroundStyle(Palette.forest).background(.white, in: RoundedRectangle(cornerRadius: 13))
            }.disabled(working)
            PhotosPicker(selection: $photo, matching: .images) {
                HStack {
                    Image(systemName: "photo.on.rectangle")
                    Text(working ? "Reading photo…" : "Choose a photo").fontWeight(.semibold)
                    Spacer()
                    if working { ProgressView() } else { Image(systemName: "arrow.up.right") }
                }.padding(15).foregroundStyle(Palette.forest)
                    .background(Palette.meadow,in: RoundedRectangle(cornerRadius: 13))
            }.disabled(working)
        }.padding(20).background(Palette.forest,in: RoundedRectangle(cornerRadius: 22))
    }

    private func modeButton(_ label: String, menu: Bool) -> some View {
        Button { isMenu = menu } label: {
            Text(label).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity,minHeight: 44)
                .foregroundStyle(isMenu == menu ? Palette.forest : Color.white)
                .background(isMenu == menu ? Color.white : .clear,in: Capsule())
        }.accessibilityAddTraits(isMenu == menu ? .isSelected : [])
    }

    private var filters: some View {
        NavigationStack {
            Form {
                Section("Allergens to check") {
                    ForEach(Allergen.allCases) { allergen in
                        Toggle(allergen.label,isOn: Binding(get: { selected.contains(allergen.rawValue) },set: { on in
                            var next = selected
                            if on { next.insert(allergen.rawValue) } else { next.remove(allergen.rawValue) }
                            saved = next.sorted().joined(separator:"|")
                        }))
                    }
                }
                Section("Custom terms") { TextField("Separate terms with commas",text: $custom) }
            }.navigationTitle("Allergy filters")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { profileOpen = false } } }
        }.tint(Palette.forest)
    }

    private var previousWarnings: [String] {
        var categories = Set(priorConfirmed.intersection(selected).map { $0.capitalized })
        for reading in priorReadings {
            let text = reading.primary
            let hits = Analyzer.findings(text, selected: selected, custom: custom)
            categories.formUnion(hits.map(\.category))
            var predicted = RiskModel.bundled?.alerts(for: text, selected: selected) ?? []
            if isMenu {
                predicted.formUnion(RiskModel.menu?.menuAlerts(for: text, selected: selected, evidence: RiskModel.menuEvidence) ?? [])
                let match = RestaurantGuides.bundled?.matched(text, restaurant: restaurant)
                if match == nil {
                    predicted = RiskModel.noGuideWarnings(primary: text, secondary: reading.secondary, selected: selected, predicted: predicted)
                }
                predicted.formUnion(selected.intersection(match?.allergens ?? []))
            }
            categories.formUnion(predicted.map { $0.capitalized })
        }
        return categories.sorted()
    }

    private var results: some View {
        let hits = Analyzer.findings(source,selected: selected,custom: custom)
        let alerts = RiskModel.bundled?.alerts(for: source,selected: selected) ?? []
        let menu = isMenu ? RiskModel.menu?.menuAlerts(for: source,selected: selected,evidence: RiskModel.menuEvidence) ?? [] : []
        let guides = RestaurantGuides.bundled
        let match = isMenu ? guides?.matched(source, restaurant: restaurant) : nil
        let declared = Set(match?.allergens ?? []).intersection(selected)
        let predicted = isMenu && match == nil ? RiskModel.noGuideWarnings(primary: source, secondary: secondaryMenuText, selected: selected, predicted: alerts.union(menu)) : alerts.union(menu)
        let inferred = predicted.subtracting(declared).map { $0.capitalized }.filter { category in
            !hits.contains { $0.category == category }
        }.sorted()
        let mentioned = Set(Allergen.allCases.filter { allergen in
            hits.contains { $0.category == allergen.label }
        }.map(\.rawValue))
        let questions = isMenu ? IngredientQuestion.questions(text: source, selected: selected, mentioned: mentioned,
            inferred: predicted, hasGuideMatch: match != nil) : []
        return VStack(alignment: .leading,spacing: 12) {
            Text(retakeRequested ? "Partial scan results" : "Scan results").font(.system(.title2,design: .serif,weight: .semibold))
            if let match {
                Text(restaurant + " · " + match.name.capitalized).font(.headline)
                if !declared.isEmpty { Text(declared.sorted().map { $0.capitalized }.joined(separator: ", ")) }
                Text("Saved US guide. Confirm the item, modifications and cross-contact with staff.").font(.caption)
            }
            if !hits.isEmpty {
                Text("Mentioned in the text").font(.headline)
                ForEach(hits) { hit in
                    VStack(alignment: .leading,spacing: 3) {
                        Label(hit.category,systemImage: "text.magnifyingglass").font(.subheadline.bold())
                        Text(hit.evidence).font(.subheadline)
                        Text(hit.context).font(.caption).foregroundStyle(Palette.muted)
                    }
                }
            }
            if !inferred.isEmpty {
                if !hits.isEmpty { Divider() }
                Text("Possible ingredients to confirm").font(.headline)
                Text(inferred.joined(separator: ", ")).font(.body)
            }
            if isMenu && match == nil && !secondaryMenuText.isEmpty && secondaryMenuText != source {
                DisclosureGroup("Second photo reading") {
                    Text(secondaryMenuText).font(.footnote).frame(maxWidth: .infinity, alignment: .leading)
                    Text("A question mark means the reader could not resolve a word.").font(.caption)
                }
            }
            if !questions.isEmpty {
                Divider()
                Text("Verify with the kitchen").font(.headline)
                Text("Ask about this dish as ordered. Record what staff tell you for this scan.").font(.footnote)
                ForEach(questions) { q in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(q.wording).font(.subheadline)
                        if answers[q.id] == .contains {
                            Label("Staff confirmed: " + q.allergen.label, systemImage: "exclamationmark.triangle.fill").bold()
                        }
                        Menu {
                            ForEach(StaffAnswer.allCases, id: \.self) { answer in
                                Button(answer.rawValue) { answers[q.id] = answer }
                            }
                            if answers[q.id] != nil { Button("Clear answer") { answers[q.id] = nil } }
                        } label: {
                            Label(answers[q.id]?.rawValue ?? "Record staff answer", systemImage: "bubble.left.and.bubble.right")
                        }
                    }
                }
            }
            if !retakeRequested && priorReadings.isEmpty && hits.isEmpty && inferred.isEmpty && declared.isEmpty && questions.isEmpty { Text(isMenu ? "Ingredients unverified. This scan found no matches for your filters. Ask the restaurant about ingredients and cross-contact before ordering." : "No alerts for your selected filters. Ingredients may be omitted.").font(.subheadline) }
            if RiskModel.bundled == nil || (isMenu && (RiskModel.menu == nil || RiskModel.menuEvidence == nil)) {
                Text("Some predictions are unavailable. Review the original text.").font(.footnote)
            }
        }.frame(maxWidth: .infinity,alignment: .leading).padding(16)
            .background(.white,in: RoundedRectangle(cornerRadius: 18))
    }

    @MainActor private func openCamera(sameDish: Bool = false) async {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            status = "Camera unavailable on this device. Choose a photo to scan."
            return
        }
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            status = "Camera access is off. Enable it in Settings or choose a photo."
            return
        }
        sameDishCapture = sameDish
        cameraOpen = true
    }

    private func beginPhoto(sameDish: Bool) {
        if sameDish {
            priorConfirmed.formUnion(answers.compactMap { $0.value == .contains ? $0.key : nil })
            let reading = Reading(primary: source, secondary: secondaryMenuText)
            if (hasText || !secondaryMenuText.isEmpty) && !priorReadings.contains(reading) { priorReadings.append(reading) }
        } else {
            scannedPhoto = false
            priorReadings.removeAll()
            priorConfirmed.removeAll()
            retakeRequested = false
            source = ""
        }
        secondaryMenuText = ""
        answers.removeAll()
        working = true
    }

    @MainActor private func readCapture(_ image: UIImage) async {
        beginPhoto(sameDish: sameDishCapture)
        defer { working = false }
        guard let data = image.jpegData(compressionQuality: 0.95) else {
            status = "Couldn’t read the capture. Try another photo."
            return
        }
        await recognize(data)
    }

    private func recognize(_ data: Data) async {
        do {
            let menuPhoto = isMenu
            let (scan, second) = try await Task.detached(priority: .userInitiated) {
                (try LabelReader.scan(data), menuPhoto ? LabelReader.secondMenuRead(data) : "")
            }.value
            scannedPhoto = true
            secondaryMenuText = second
            retakeRequested = scan.needsRetake
            if scan.needsRetake {
                source = scan.text
                status = "Partial scan. Take a clearer photo of the same dish or label. Move closer, frame one dish or ingredient list, and avoid glare. You can also type the text from the menu or label."
                return
            }
            source = scan.text
            status = source.isEmpty ? "No readable text. Try another photo or paste the text." : "Check the extracted words against your photo."
        } catch { status = "Couldn’t read the photo. Try another image or paste the text." }
    }

    private func readPhoto(_ photo: PhotosPickerItem?, sameDish: Bool) async {
        guard let photo else { return }
        beginPhoto(sameDish: sameDish)
        defer {
            working = false
            if sameDish { replacementPhoto = nil } else { self.photo = nil }
        }
        do {
            guard let data = try await photo.loadTransferable(type: Data.self) else { throw CocoaError(.fileReadUnknown) }
            await recognize(data)
        } catch { status = "Couldn’t read the photo. Try another image or paste the text." }
    }
}

private struct CameraCapture: UIViewControllerRepresentable {
    let guidedMenu: Bool
    let finish: (UIImage?) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(finish: finish) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        if guidedMenu {
            let overlay = MenuFramingGuide(frame: picker.view.bounds)
            overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            picker.cameraOverlayView = overlay
            UIAccessibility.post(notification: .announcement, argument: MenuFramingGuide.instructions)
        }
        return picker
    }
    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let finish: (UIImage?) -> Void
        init(finish: @escaping (UIImage?) -> Void) { self.finish = finish }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { finish(nil) }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            finish(info[.originalImage] as? UIImage)
        }
    }
}

private final class MenuFramingGuide: UIView {
    static let instructions = "Move closer until one dish name and its full description fill the frame. Tap the text to focus and tilt away from glare."
    private let hint = UILabel()
    private let target = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        hint.text = Self.instructions
        hint.font = .preferredFont(forTextStyle: .subheadline)
        hint.textColor = .white
        hint.textAlignment = .center
        hint.numberOfLines = 0
        hint.backgroundColor = UIColor.black.withAlphaComponent(0.8)
        hint.layer.cornerRadius = 8
        hint.clipsToBounds = true
        target.layer.borderColor = UIColor.white.cgColor
        target.layer.borderWidth = 2
        target.layer.cornerRadius = 12
        addSubview(target)
        addSubview(hint)
    }

    required init?(coder: NSCoder) { return nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = bounds.width * 0.88
        let left = (bounds.width - width) / 2
        target.frame = CGRect(x: left, y: bounds.height * 0.32, width: width, height: bounds.height * 0.21)
        let height = hint.sizeThatFits(CGSize(width: width - 12, height: .greatestFiniteMagnitude)).height + 12
        hint.frame = CGRect(x: left, y: target.frame.maxY + 8, width: width, height: height)
    }
}
