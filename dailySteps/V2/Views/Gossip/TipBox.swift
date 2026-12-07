//
//  TipBox.swift
//  dailySteps v2
//
//  "Got a Tip?" at the bottom of the Gossip Column: readers send the editor a scoop,
//  optionally signed, with up to 3 photos. The editor reads every tip before anything is printed.
//

import SwiftUI
import PhotosUI

struct TipBox: View {
    /// Called after a tip is filed, so the page can show its success popup.
    var onSent: () -> Void

    @State private var body_ = ""
    @State private var name = ""
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var photos: [UIImage] = []
    @State private var isSending = false
    @State private var errorText: String?
    @FocusState private var focused: Bool

    private var trimmed: String { body_.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSend: Bool { trimmed.count >= 3 && !isSending }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Got a Tip?")
                    .font(Paper.Typeface.handCaps(26))
                    .foregroundStyle(Paper.Ink.lavenderInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Kicker(text: "To the editor", color: Paper.Ink.inkQuiet)
            }
            Text("Seen something juicy on your walk? Send it in. The best tips make the Gossip Column.")
                .font(Paper.Typeface.body(13))
                .foregroundStyle(Paper.Ink.ink)
                .fixedSize(horizontal: false, vertical: true)

            // The scoop
            ZStack(alignment: .topLeading) {
                if body_.isEmpty {
                    Text("The pigeons by the bakery were walking in a perfect line…")
                        .font(Paper.Typeface.hand(18))
                        .foregroundStyle(Paper.Ink.faded)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $body_)
                    .font(Paper.Typeface.hand(18))
                    .foregroundStyle(Paper.Ink.ink)
                    .scrollContentBackground(.hidden)
                    .focused($focused)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .frame(minHeight: 96)
                    .onChange(of: body_) { _, text in
                        if text.count > TipService.maxLength { body_ = String(text.prefix(TipService.maxLength)) }
                    }
            }
            .background(RoundedRectangle(cornerRadius: 8).fill(Paper.Ink.card))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Paper.Ink.ink, lineWidth: 1.5))
            .accessibilityLabel("Your tip")

            HStack {
                TextField("", text: $name, prompt: Text("Sign it (optional)").foregroundStyle(Paper.Ink.inkQuiet))
                    .font(Paper.Typeface.body(14))
                    .foregroundStyle(Paper.Ink.ink)
                    .textContentType(.givenName)
                    .onChange(of: name) { _, text in
                        if text.count > TipService.maxNameLength { name = String(text.prefix(TipService.maxNameLength)) }
                    }
                Text("\(body_.count)/\(TipService.maxLength)")
                    .font(Paper.Typeface.body(11, weight: .bold, relativeTo: .caption))
                    .foregroundStyle(Paper.Ink.inkQuiet)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 42)
            .background(RoundedRectangle(cornerRadius: 8).fill(Paper.Ink.card))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Paper.Ink.rule, lineWidth: 1.5))

            // Photos
            HStack(spacing: 8) {
                ForEach(Array(photos.enumerated()), id: \.offset) { index, photo in
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Paper.Ink.ink, lineWidth: 1.5))
                        .overlay(alignment: .topTrailing) {
                            Button {
                                photos.remove(at: index)
                                if index < pickerItems.count { pickerItems.remove(at: index) }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundStyle(Paper.Ink.ink, Paper.Ink.card)
                            }
                            .offset(x: 7, y: -7)
                            .accessibilityLabel("Remove photo \(index + 1)")
                        }
                }
                if photos.count < TipService.maxPhotos {
                    PhotosPicker(selection: $pickerItems, maxSelectionCount: TipService.maxPhotos, matching: .images) {
                        Text(photos.isEmpty ? "Add photos \u{203A}" : "Change photos \u{203A}")
                    }
                    .buttonStyle(TicketButtonStyle(fill: Paper.Ink.lavender, ink: Paper.Ink.lavenderInk))
                }
                Spacer(minLength: 0)
            }
            .onChange(of: pickerItems) { _, items in
                Task { await loadPhotos(items) }
            }
            Text("Up to \(TipService.maxPhotos) photos. Please only send photos of people who said it's okay.")
                .font(Paper.Typeface.body(11, relativeTo: .caption))
                .foregroundStyle(Paper.Ink.inkQuiet)

            if let errorText {
                Text(errorText)
                    .font(Paper.Typeface.body(13, weight: .bold))
                    .foregroundStyle(Paper.Ink.rose)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                Task { await send() }
            } label: {
                if isSending {
                    HStack(spacing: 8) { ProgressView().tint(.white); Text("Sending\u{2026}") }
                } else {
                    Text("Send to the newsroom")
                }
            }
            .buttonStyle(PrimaryPaperButtonStyle(sound: .send, fill: Paper.Ink.lavenderInk))
            .disabled(!canSend)
            .opacity(canSend || isSending ? 1 : 0.5)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 10).fill(Paper.Ink.lavender))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Paper.Ink.lavenderInk, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
    }

    private func loadPhotos(_ items: [PhotosPickerItem]) async {
        var loaded: [UIImage] = []
        for item in items.prefix(TipService.maxPhotos) {
            if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                loaded.append(image)
            }
        }
        photos = loaded
    }

    private func send() async {
        focused = false
        errorText = nil
        isSending = true
        defer { isSending = false }
        do {
            try await TipService.shared.send(body: trimmed, signedName: name, photos: photos)
            body_ = ""; name = ""; photos = []; pickerItems = []
            onSent()
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? TipError.failed.errorDescription
        }
    }
}
