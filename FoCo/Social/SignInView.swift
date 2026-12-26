import PhotosUI
import SwiftUI

/// Shown in place of the social tabs until you're signed in with a profile.
struct SignInGate<Content: View>: View {
    @Environment(SocialStore.self) private var social
    /// Set when the gate is shown in a sheet, to offer a Cancel button.
    var onCancel: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        switch social.phase {
        // Just joined: adding friends is the last step, since seeing them at Foco is the point. Skippable.
        case .ready where social.showWelcome:
            NavigationStack {
                FriendsView(embedded: true, welcome: true)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(social.friends.isEmpty && social.outgoing.isEmpty ? "Later" : "Done") { social.showWelcome = false }
                        }
                    }
                    .tabRoot()
            }
        case .ready: content()
        case .loading: NavigationStack { ProfileLoadingView().toolbar { cancelButton }.tabRoot() }
        case .needsProfile: NavigationStack { ProfileSetupView().toolbar { cancelButton }.tabRoot() }
        // In a sheet the keyboard comes up right away; on a tab it waits for a tap, so the bottom bar stays.
        case .signedOut: NavigationStack { SignInView(autofocus: onCancel != nil).toolbar { cancelButton }.tabRoot() }
        }
    }

    @ToolbarContentBuilder private var cancelButton: some ToolbarContent {
        if let onCancel {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onCancel) }
        }
    }
}

/// Sign in from somewhere that works without an account (Me): a sheet that closes itself once you're in.
struct SignInSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SignInGate(onCancel: { dismiss() }) {
            Color.clear.onAppear { dismiss() }
        }
    }
}

/// Signed in, waiting for your profile. Only seen the first time on a phone.
private struct ProfileLoadingView: View {
    @Environment(SocialStore.self) private var social

    var body: some View {
        Group {
            if social.loadFailed {
                ContentUnavailableView {
                    Label("Can't connect", systemImage: "wifi.exclamationmark")
                } description: {
                    Text("Check your connection and try again.")
                } actions: {
                    Button("Try again") { Task { await social.bootstrap() } }
                        .buttonStyle(.primaryCompact)
                        .controlSize(.large)
                }
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct SignInView: View {
    @Environment(SocialStore.self) private var social
    var autofocus = true
    @State private var email = ""
    @State private var code = ""
    @State private var password = ""
    @State private var sentTo: String?
    @State private var sentAt: Date?
    @State private var working = false
    @FocusState private var focused: Bool

    /// Supabase sends at most one code a minute to the same address.
    private static let resendDelay: TimeInterval = 60

    private var normalized: String {
        let e = email.trimmingCharacters(in: .whitespaces).lowercased()
        return e.contains("@") ? e : e + "@dartmouth.edu"
    }
    private var validEmail: Bool { normalized.hasSuffix("@dartmouth.edu") && normalized.count > "@dartmouth.edu".count }

    /// The App Review account can't receive the emailed code, so it signs in with a password (set REVIEW_NETID in Info.plist).
    private var isReviewAccount: Bool {
        let review = (Bundle.main.object(forInfoDictionaryKey: "REVIEW_NETID") as? String ?? "").lowercased()
        return !review.isEmpty && normalized == review + "@dartmouth.edu"
    }

    var body: some View {
        ScrollViewReader { proxy in
            Form {
                Section {
                    BrandHeader(title: "Eat with friends")
                }
                .listRowBackground(Color.clear)

                if let sentTo {
                    Section {
                        TextField("6-digit code", text: $code)
                            .keyboardType(.numberPad)
                            .textContentType(.oneTimeCode)
                            .font(.title2.monospacedDigit())
                            .focused($focused)
                            .disabled(working)
                            .onChange(of: code) {
                                // Digits only; a pasted or autofilled code signs you in without another tap.
                                let digits = String(code.filter(\.isNumber).prefix(6))
                                if digits != code { code = digits }
                                if digits.count == 6 && !working { Task { await verify(sentTo) } }
                            }
                        Button {
                            Task { await verify(sentTo) }
                        } label: {
                            HStack { Text("Sign in"); if working { Spacer(); ProgressView() } }
                        }
                        .disabled(code.count < 6 || working)
                    } header: {
                        Text("Enter the code we emailed to \(sentTo)")
                    } footer: {
                        VStack(alignment: .leading, spacing: 10) {
                            if social.isLocalDemo { Text("Local test server: the code is printed in the server window, and 123456 always works.") }
                            Text("It can take a minute to arrive. Check your junk folder too.")
                            TimelineView(.periodic(from: .now, by: 1)) { context in
                                let wait = Int(ceil((sentAt ?? .distantPast).addingTimeInterval(Self.resendDelay).timeIntervalSince(context.date)))
                                Button(wait > 0 ? "Send a new code in \(wait)s" : "Send a new code") {
                                    Task { await sendCode(to: sentTo) }
                                }
                                .disabled(wait > 0 || working)
                            }
                            Button("Use a different NetID") { self.sentTo = nil; code = "" }
                        }
                    }
                    .listRowBackground(Color.surface)
                } else {
                    Section {
                        HStack(spacing: 2) {
                            TextField("NetID", text: $email)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.emailAddress)
                                .textContentType(.username)
                                .submitLabel(.continue)
                                .focused($focused)
                                .onSubmit { if validEmail && !isReviewAccount { Task { await sendCode(to: normalized) } } }
                            if !email.contains("@") {
                                Text("@dartmouth.edu").foregroundStyle(Color.inkSoft)
                            }
                        }
                        if isReviewAccount {
                            // Sign in on the password's own line: the keyboard (taller for a password) would cover a
                            // row underneath. Return signs in too.
                            HStack(spacing: 10) {
                                SecureField("Password", text: $password)
                                    .textContentType(.password)
                                    .submitLabel(.go)
                                    .onSubmit { if !password.isEmpty && !working { Task { await reviewSignIn() } } }
                                Button {
                                    Task { await reviewSignIn() }
                                } label: {
                                    if working { ProgressView() } else { Text("Sign in") }
                                }
                                .buttonStyle(.primaryCompact)
                                .disabled(password.isEmpty || working)
                            }
                            .id("reviewSignIn")
                        }
                    } header: {
                        Text("Your NetID")
                    }
                    .listRowBackground(Color.surface)
                    if !isReviewAccount {
                        // The screen's one action, as a full button under the field rather than a row in its card.
                        Section {
                            Button {
                                Task { await sendCode(to: normalized) }
                            } label: {
                                HStack(spacing: Space.s) {
                                    Text("Email me a code")
                                    if working { ProgressView().tint(.white) }
                                }
                            }
                            .buttonStyle(.primaryAction)
                            .disabled(!validEmail || working)
                            .listRowInsets(EdgeInsets())
                        }
                        .listRowBackground(Color.clear)
                    }
                }
            }
            // The password (with its Sign in button) appears under the NetID, where the keyboard would cover it.
            .onChange(of: isReviewAccount) { _, review in
                if review { withAnimation(Motion.quick) { proxy.scrollTo("reviewSignIn", anchor: .bottom) } }
            }
        }
        .onPage()
        .navigationBarTitleDisplayMode(.inline)
        .task(id: sentTo) {
            // Always for the emailed code; for the NetID only when asked (not on a tab, where it would hide the bottom bar).
            guard sentTo != nil || autofocus else { return }
            try? await Task.sleep(for: .milliseconds(350))
            focused = true
        }
    }

    /// The review account: its password instead of an emailed code.
    private func reviewSignIn() async {
        working = true
        _ = await social.signIn(email: normalized, password: password)
        working = false
    }

    private func sendCode(to address: String) async {
        working = true
        if await social.sendCode(to: address) {
            sentTo = address
            sentAt = .now
            code = ""
        }
        working = false
    }

    private func verify(_ address: String) async {
        guard !working else { return }
        working = true
        if !(await social.verify(email: address, code: code)) { code = "" }
        working = false
    }
}

struct ProfileSetupView: View {
    @Environment(SocialStore.self) private var social
    @State private var name = ""
    @State private var classYear = 2030
    @State private var photo: UIImage?
    @State private var removeSaved = false
    @State private var working = false

    var body: some View {
        Form {
            Section {
                ProfilePictureEditor(name: name, newPhoto: $photo, removeSaved: $removeSaved, savedPath: nil)
            }
            .listRowBackground(Color.clear)

            Section {
                TextField("First and last name", text: $name)
                    .textContentType(.name)
                Picker("Class of", selection: $classYear) {
                    ForEach(ClassYear.choices, id: \.self) { Text(String($0)).tag($0) }
                }
            } header: {
                Text("How friends will see you")
            }
            .listRowBackground(Color.surface)

            Section {
                Button {
                    Task {
                        working = true
                        _ = await social.createProfile(name: name.trimmingCharacters(in: .whitespaces), classYear: classYear, photo: photo)
                        working = false
                    }
                } label: {
                    ZStack {
                        Text("Agree and join").font(.headline).opacity(working ? 0 : 1)
                        if working { ProgressView() }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.primaryCompact)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || working)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } footer: {
                // The App Store asks that people agree to the rules for what they post: the button says so, and the
                // rule is the one line under it.
                VStack(spacing: 14) {
                    Text("No harassment or hate.")
                    Button("Use a different NetID") { social.signOut() }
                }
                .font(.footnote)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
            }
            .listRowBackground(Color.surface)
        }
        .scrollDismissesKeyboard(.interactively)
        .onPage()
        .navigationTitle("Set up your profile")
    }
}

struct Avatar: View {
    @Environment(SocialStore.self) private var social
    let person: Person
    var size: CGFloat = 40
    var ring: Color? = nil

    var body: some View {
        Group {
            if let path = person.photoPath {
                RemoteImage(url: social.photoURL(path: path), maxPixels: Self.pixels(for: size)) { initials }
            } else {
                initials
            }
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        .overlay(Circle().stroke(ring ?? .clear, lineWidth: 2.5))
        .accessibilityHidden(true)
    }

    /// How big to decode a photo, in pixels: three times its size, and one size for every big one (on Me and a person's
    /// page) so they share one copy that can be loaded ahead.
    static func pixels(for size: CGFloat) -> CGFloat { size >= 100 ? 480 : size * 3 }

    /// No photo: initials on a color that stays the same for each person.
    private var initials: some View {
        ZStack {
            Circle().fill(Self.tint(for: person).gradient)
            if let letters = Self.initials(person.name) {
                Text(letters)
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.5)
            } else {
                Image(systemName: "person.fill").font(.system(size: size * 0.45)).foregroundStyle(.white)
            }
        }
    }

    /// The color behind someone's initials: always the same for the same person.
    static func tint(for person: Person) -> Color { tints[Int(person.id.uuid.15) % tints.count] }

    /// Dark enough for white letters in light and dark mode.
    private static let tints: [Color] = [
        Color(red: 0.00, green: 0.41, blue: 0.24), Color(red: 0.16, green: 0.42, blue: 0.55),
        Color(red: 0.33, green: 0.31, blue: 0.62), Color(red: 0.55, green: 0.27, blue: 0.48),
        Color(red: 0.70, green: 0.33, blue: 0.20), Color(red: 0.42, green: 0.40, blue: 0.16),
    ]

    /// "Ethan Traister" → "ET", "Ethan" → "E".
    static func initials(_ name: String) -> String? {
        let words = name.split(separator: " ").filter { $0.first?.isLetter == true }
        guard let first = words.first?.first else { return nil }
        let last = words.count > 1 ? words.last?.first.map(String.init) ?? "" : ""
        return (String(first) + last).uppercased()
    }
}

struct DemoBanner: View {
    /// App Store screenshots use the test server's made-up students but leave this note out (launch with
    /// -appStoreShots; debug builds only).
    static var hidden: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-appStoreShots")
        #else
        false
        #endif
    }

    var body: some View {
        Label("Local test server: these people and check-ins are made up so you can try things out.", systemImage: "testtube.2")
            .font(.footnote)
            .foregroundStyle(Color.inkSoft)
    }
}
