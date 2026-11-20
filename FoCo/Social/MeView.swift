import UserNotifications
import SwiftUI

struct MeView: View {
    @Environment(SocialStore.self) private var social
    @State private var editing = false
    @State private var signingIn = false
    @State private var bar = TabBarState.shared

    // Laid out like WhatsApp's own page: you at the top, then a few plain rows that each open a page.
    var body: some View {
        NavigationStack {
            List {
                account

                Section {
                    NavigationLink { DietForm() } label: { Label("My diet", systemImage: "carrot").labelStyle(.row) }
                    if social.phase == .ready {
                        NavigationLink { NotificationSettingsView() } label: { Label("Notifications", systemImage: "bell").labelStyle(.row) }
                    }
                }

                Section {
                    NavigationLink { SettingsView() } label: { Label("Settings", systemImage: "gearshape").labelStyle(.row) }
                }
            }
            .onBackdrop()
            .untitledPage("Me")
            .tabRoot()
            .sheet(isPresented: $editing) { EditProfileSheet() }
            .sheet(isPresented: $signingIn) { SignInSheet() }
        }
        .id(bar.stackID(.me))
    }

    @ViewBuilder private var account: some View {
        switch social.phase {
        case .ready:
            if let me = social.me {
                // You, big, on the backdrop. Tap your photo or name to change them.
                Section {
                    Button { editing = true } label: {
                        VStack(spacing: 8) {
                            Avatar(person: me, size: 124)
                                .padding(.bottom, 6)
                            Text(me.name)
                                .font(.system(.largeTitle, design: .serif).weight(.bold))
                                .foregroundStyle(Color.primary)
                                .multilineTextAlignment(.center)
                            if let year = me.classYear {
                                Text("Class of \(String(year))").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(me.name)
                    .accessibilityHint("Edit your name, class year, and photo")
                    .accessibilityIdentifier("myProfile")
                    .listRowBackground(Color.clear)
                }
                .listSectionSpacing(.compact)
            }
            Section {
                NavigationLink {
                    FriendsView(embedded: true)
                } label: {
                    Label("Friends and groups", systemImage: "person.2").labelStyle(.row)
                        .badge(social.incoming.count)
                }
            }
        case .loading:
            Section {
                if social.loadFailed {
                    Button("Can't connect. Tap to try again.") { Task { await social.bootstrap() } }
                } else {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Loading your profile…").foregroundStyle(.secondary)
                    }
                }
            }
        case .needsProfile, .signedOut:
            Section {
                Button { signingIn = true } label: {
                    Label(social.phase == .needsProfile ? "Finish setting up your profile" : "Sign in with your NetID",
                          systemImage: "person.crop.circle.badge.plus")
                }
            } footer: {
                Text("The menu, alerts, and diet tools work without an account.")
            }
        }
    }
}

/// Everything that isn't used every day: automatic check-in, your profile, blocked people, the privacy policy, a way
/// to reach us, and signing out.
struct SettingsView: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var confirmSignOut = false
    @State private var deleting = false

    var body: some View {
        List {
            if social.phase == .ready {
                Section {
                    AutoCheckinSetting()
                }
                Section {
                    Button { editing = true } label: { Label("Edit profile", systemImage: "person.crop.circle").labelStyle(.row) }
                    NavigationLink { BlockedPeopleView() } label: { Label("Blocked people", systemImage: "hand.raised").labelStyle(.row) }
                }
            }

            if AppInfo.privacyPolicy != nil || AppInfo.supportEmail != nil {
                Section {
                    if let privacy = AppInfo.privacyPolicy {
                        Link(destination: privacy) { Label("Privacy policy", systemImage: "lock").labelStyle(.row) }
                    }
                    if let support = AppInfo.supportEmail {
                        Link(destination: support) { Label("Contact us", systemImage: "envelope").labelStyle(.row) }
                    }
                }
            }

            if social.phase != .signedOut {
                Section {
                    Button("Sign out") { confirmSignOut = true }
                    Button(role: .destructive) { confirmDelete = true } label: {
                        HStack { Text("Delete my account"); if deleting { Spacer(); ProgressView() } }
                    }
                    .disabled(deleting)
                } footer: {
                    Text(AppInfo.versionLine).frame(maxWidth: .infinity).padding(.top, 12)
                }
            } else {
                Section {} footer: { Text(AppInfo.versionLine).frame(maxWidth: .infinity) }
            }
        }
        .onBackdrop()
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $editing) { EditProfileSheet() }
        // Both in the middle of the screen, laid out the same: a title, a line, and two short buttons side by side
        // (a long button label makes iOS stack them).
        .alert("Sign out?", isPresented: $confirmSignOut) {
            Button("Cancel", role: .cancel) {}
            Button("Sign out", role: .destructive) { social.signOut(); dismiss() }
        } message: {
            Text("You can sign back in with your NetID anytime.")
        }
        .alert("Delete your account?", isPresented: $confirmDelete) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                Task {
                    deleting = true
                    let deleted = await social.deleteAccount()
                    deleting = false
                    if deleted { dismiss() }   // back to Me, signed out
                }
            }
        } message: {
            Text("Your profile, photos, plans, and friends are removed for good. This can't be undone.")
        }
    }
}

enum AppInfo {
    static var versionLine: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "Foco \(version) (\(build))"
    }

    /// SUPPORT_EMAIL in Info.plist; shown as "Contact us" (App Store apps with profiles need a published way to reach you).
    static var supportEmail: URL? {
        guard let address = supportAddress else { return nil }
        return URL(string: "mailto:\(address)?subject=Foco%20app%20\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")")
    }

    /// PRIVACY_POLICY_URL in Info.plist (the hosted docs/privacy.html); shown as "Privacy policy" once it's set.
    /// The App Store needs a privacy policy link inside the app.
    static var privacyPolicy: URL? {
        let address = (Bundle.main.object(forInfoDictionaryKey: "PRIVACY_POLICY_URL") as? String ?? "").trimmingCharacters(in: .whitespaces)
        return address.hasPrefix("https://") ? URL(string: address) : nil
    }

    /// "Report Maya": an email to SUPPORT_EMAIL saying who, for a person to look into.
    static func reportEmail(about person: Person) -> URL? {
        guard let address = supportAddress else { return nil }
        var mail = URLComponents()
        mail.scheme = "mailto"
        mail.path = address
        mail.queryItems = [
            URLQueryItem(name: "subject", value: "Report: \(person.name)"),
            URLQueryItem(name: "body", value: "What happened:\n\n\n(Their account, for our records: \(person.id.uuidString.lowercased()))"),
        ]
        return mail.url
    }

    private static var supportAddress: String? {
        let address = (Bundle.main.object(forInfoDictionaryKey: "SUPPORT_EMAIL") as? String ?? "").trimmingCharacters(in: .whitespaces)
        return address.isEmpty ? nil : address
    }
}

struct EditProfileSheet: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var classYear = 2030
    @State private var photo: UIImage?
    @State private var removeSaved = false
    @State private var saving = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ProfilePictureEditor(name: name, newPhoto: $photo, removeSaved: $removeSaved, savedPath: social.me?.photoPath)
                }
                .listRowBackground(Color.clear)
                Section {
                    LabeledContent("Name") {
                        TextField("Name", text: $name)
                            .textContentType(.name)
                            .multilineTextAlignment(.trailing)
                    }
                    Picker("Class of", selection: $classYear) {
                        ForEach(2026...2033, id: \.self) { Text(String($0)).tag($0) }
                    }
                }
            }
            .disabled(saving)
            .navigationTitle("Edit profile")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(saving)
            .onAppear {
                if let me = social.me {
                    name = me.name
                    classYear = me.classYear ?? 2030
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(saving) }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task {
                            saving = true
                            let change: SocialStore.PhotoChange = photo.map { .set($0) }
                                ?? (removeSaved && social.me?.photoPath != nil ? .remove : .keep)
                            let ok = await social.updateProfile(name: name.trimmingCharacters(in: .whitespaces), classYear: classYear, photo: change)
                            saving = false
                            if ok { dismiss() }   // on failure the sheet stays open with your changes
                        }
                    } label: {
                        if saving { ProgressView() } else { Text("Save").bold() }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || saving)
                }
            }
        }
    }
}

/// The people you blocked, in Settings, where you can unblock them.
struct BlockedPeopleView: View {
    @Environment(SocialStore.self) private var social
    @State private var loaded = false

    var body: some View {
        List {
            if social.blocked.isEmpty {
                if loaded {
                    Text("You haven't blocked anyone.").foregroundStyle(.secondary)
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
            }
            ForEach(social.blocked) { person in
                PersonRow(person: person) {
                    Button("Unblock") { Task { await social.unblock(person) } }
                        .glassButton()
                }
            }
        }
        .onBackdrop()
        .navigationTitle("Blocked people")
        .task {
            await social.refreshBlocked()
            loaded = true
        }
    }
}

/// What you get notified about. Friends' going soon and arrivals can be everyone, close friends, or off.
struct NotificationSettingsView: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.openURL) private var openURL
    @State private var settings = NotifySettings()
    @State private var loaded = false
    @State private var allowed = true

    var body: some View {
        Form {
            if !allowed {
                Section {
                    Button {
                        openURL(URL(string: UIApplication.openSettingsURLString)!)
                    } label: {
                        Label("Notifications are off for this app. Tap to turn them on in Settings.", systemImage: "bell.slash")
                    }
                }
            }

            Section {
                InlinePicker(selection: $settings.going, options: NotifyScope.allCases, title: \.title, name: "Friends going soon") {
                    Label("Friends going soon", systemImage: "figure.walk").labelStyle(.tile(.dartmouthDeep))
                }
                InlinePicker(selection: $settings.arrivals, options: NotifyScope.allCases, title: \.title, name: "Friends walking into Foco") {
                    Label("Friends walking into Foco", systemImage: "fork.knife").labelStyle(.tile(.orange))
                }
                Toggle(isOn: $settings.joins) { Label("Someone joins me", systemImage: "person.2").labelStyle(.tile(.indigo)) }
            } header: {
                Text("Friends")
            }

            Section {
                Toggle(isOn: $settings.plans) { Label("Meal invites and changes", systemImage: "calendar").labelStyle(.tile(.red)) }
                Toggle(isOn: $settings.groups) { Label("Group invites and team meals", systemImage: "flag").labelStyle(.tile(.teal)) }
            } header: {
                Text("Plans and groups")
            }

        }
        .onBackdrop()
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .disabled(!loaded)
        .task {
            let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            allowed = status != .denied
            await Push.registerIfAllowed(ask: true)
            await social.loadNotifySettings()
            settings = social.notifySettings
            loaded = true
        }
        .onChange(of: settings) {
            guard loaded, settings != social.notifySettings else { return }
            Task { await social.save(settings) }
        }

    }
}
