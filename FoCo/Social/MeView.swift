import UserNotifications
import SwiftUI

/// Top left on the Dart and Dine pages: your photo, as round and as big as the buttons beside it, opening your page.
struct MeButton: View {
    @Environment(SocialStore.self) private var social
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if social.phase == .ready, let me = social.me {
                    Avatar(person: me, size: TopBarSize.button)
                } else {
                    Image(systemName: "person.fill")
                        .font(.system(size: 21, weight: .medium))
                        .foregroundStyle(Color.inkSoft)
                        .frame(width: TopBarSize.button, height: TopBarSize.button)
                        .background(Color.surface, in: .circle)
                }
            }
            .overlay(Circle().strokeBorder(Color.hairline, lineWidth: 1.5))
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Me")
        .accessibilityHint("Your profile, diet, notifications, and settings")
        .accessibilityIdentifier("openMe")
    }
}

/// The row at the top of Dart and Dine, in exactly the same place on both so only the name changes as you swipe
/// between them (Ethan): your photo on the left, the page's name in the middle, friends on the right. A page's own
/// buttons sit beside those (Dine: search, and the food-alerts bell). Pinned: it stays put while the page scrolls.
enum TopBarSize {
    /// The round buttons and your photo: a little bigger than a plain icon button (Ethan).
    static let button: CGFloat = 48
}

struct TopBar<Leading: View, Trailing: View>: View {
    let title: String
    let requests: Int
    let openMe: () -> Void
    let openFriends: () -> Void
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        ZStack {
            HStack(spacing: 10) {
                MeButton(action: openMe)
                leading
                Spacer(minLength: Space.m)
                trailing
                AddFriendsButton(requests: requests, action: openFriends)
            }
            PageName(title)
        }
        .padding(.horizontal, Space.page)
        .frame(height: TopBarSize.button + Space.m * 2)
        .frame(maxWidth: .infinity)
        .background(Color.page)
    }
}

/// The page's name between its buttons, in Dartmouth Green: "Dart" (friends) and "Dine" (the menu), the app's name
/// across its two pages.
struct PageName: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(.title, design: .rounded, weight: .heavy))
            .foregroundStyle(Color.dartmouthGreen)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Top right on both pages: friends, as a person with a plus (like Snapchat's), with new requests as a count.
struct AddFriendsButton: View {
    let requests: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            // A person with a plus at their shoulder, drawn in the same line weight (no circle around the plus),
            // like the add-friend icons people know from Snapchat and Instagram.
            Image(systemName: "person")
                .font(.system(size: 19, weight: .medium))
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "plus")
                        .font(.system(size: 10.5, weight: .bold))
                        .offset(x: 8, y: 1)
                }
                .offset(x: -3)
        }
            .buttonStyle(.iconAction)
            .overlay(alignment: .topTrailing) { CountBadge(count: requests).offset(x: 4, y: -4).allowsHitTesting(false) }
            .accessibilityLabel(requests == 0 ? "Friends" : "Friends, \(requests) new requests")
            .accessibilityIdentifier("openFriends")
    }
}

/// Your own page, opened from your photo on the Menu or Foco page.
struct MeView: View {
    @Environment(SocialStore.self) private var social
    @State private var editing = false
    /// The camera badge on your photo: Edit profile, with the photo options already open.
    @State private var editingPhoto = false
    @State private var signingIn = false

    // Laid out like WhatsApp's own page: you at the top, then a few plain rows that each open a page.
    var body: some View {
            List {
                account

                Section {
                    NavigationLink { DietForm() } label: { Label("My diet", systemImage: "carrot").labelStyle(.row) }
                    if social.phase == .ready {
                        NavigationLink { NotificationSettingsView() } label: { Label("Notifications", systemImage: "bell").labelStyle(.row) }
                    }
                }
                .listRowBackground(Color.surface)

                Section {
                    NavigationLink { SettingsView() } label: { Label("Settings", systemImage: "gearshape").labelStyle(.row) }
                }
                .listRowBackground(Color.surface)
            }
            .onPage()
            .accessibilityIdentifier("page.Me")
            .navigationTitle("Me")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $editing) { EditProfileSheet() }
            .sheet(isPresented: $editingPhoto) { EditProfileSheet(photoFirst: true) }
            .sheet(isPresented: $signingIn) { SignInSheet() }
    }

    @ViewBuilder private var account: some View {
        switch social.phase {
        case .ready:
            if let me = social.me {
                // You, big, on the page. Tap your photo or name to change them.
                Section {
                    Button { editing = true } label: {
                        VStack(spacing: 8) {
                            Avatar(person: me, size: 124)
                                .padding(.bottom, 6)
                            Text(me.name)
                                .font(.display)
                                .foregroundStyle(Color.ink)
                                .multilineTextAlignment(.center)
                            if let year = PersonProfileView.classLine(me) {
                                Text(year).font(.subheadline).foregroundStyle(Color.inkSoft)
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
                    // A camera on your photo's corner, so it's clear the photo can change. Beside the button above,
                    // not inside it: a button in a button doesn't get its own taps.
                    .overlay(alignment: .top) {
                        Button { editingPhoto = true } label: {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Color.white)
                                .frame(width: 38, height: 38)
                                .background(Circle().fill(Color.dartmouthDeep))
                                .overlay(Circle().strokeBorder(Color.page, lineWidth: 3))
                                .frame(width: 44, height: 44)
                                .contentShape(.circle)
                        }
                        .buttonStyle(.plain)
                        .offset(x: 44, y: 84)
                        .accessibilityLabel("Change your photo")   // not "Edit photo": that's the button in Edit profile
                    }
                    .listRowBackground(Color.clear)
                }
                .listRowBackground(Color.surface)
                .listSectionSpacing(.compact)
            }
            Section {
                NavigationLink {
                    FriendsView(embedded: true)
                } label: {
                    Label("Friends", systemImage: "person.2").labelStyle(.row)
                        .badge(social.incoming.count)
                }
            }
            .listRowBackground(Color.surface)
        case .loading:
            Section {
                if social.loadFailed {
                    Button("Can't connect. Tap to try again.") { Task { await social.bootstrap() } }
                } else {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Loading your profile…").foregroundStyle(Color.inkSoft)
                    }
                }
            }
            .listRowBackground(Color.surface)
        case .needsProfile, .signedOut:
            Section {
                Button { signingIn = true } label: {
                    Label(social.phase == .needsProfile ? "Finish setting up your profile" : "Sign in with your NetID",
                          systemImage: "person.crop.circle.badge.plus")
                }
            } footer: {
                Text("The menu, alerts, and diet tools work without an account.")
            }
            .listRowBackground(Color.surface)
        }
    }
}

/// Everything that isn't used every day: automatic check-in, blocked people, the privacy policy, a way to reach us,
/// and signing out. (Your profile is edited from Me: tap your photo or name.)
struct SettingsView: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @State private var confirmSignOut = false
    @State private var deleting = false

    var body: some View {
        List {
            PageHeading("Settings")
            if social.phase == .ready {
                Section {
                    AutoCheckinSetting()
                }
                .listRowBackground(Color.surface)
                Section {
                    NavigationLink { BlockedPeopleView() } label: { Label("Blocked people", systemImage: "hand.raised").labelStyle(.row) }
                }
                .listRowBackground(Color.surface)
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
                .listRowBackground(Color.surface)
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
                .listRowBackground(Color.surface)
            } else {
                Section {} footer: { Text(AppInfo.versionLine).frame(maxWidth: .infinity) }
            }
        }
        .onPage()
        .titledPage("Settings")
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
            Text("Your profile, photos, and friends are removed for good. This can't be undone.")
        }
    }
}

enum AppInfo {
    static var versionLine: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "Dart Dine \(version) (\(build))"
    }

    /// SUPPORT_EMAIL in Info.plist; shown as "Contact us" (App Store apps with profiles need a published way to reach you).
    static var supportEmail: URL? {
        guard let address = supportAddress else { return nil }
        return URL(string: "mailto:\(address)?subject=Dart%20Dine%20app%20\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")")
    }

    /// PRIVACY_POLICY_URL in Info.plist (site/privacy.html, at dartdine.com/privacy); shown as "Privacy policy" once it's set.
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
    /// Opened from the camera on your photo: the photo options open right away.
    var photoFirst = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ProfilePictureEditor(name: name, newPhoto: $photo, removeSaved: $removeSaved, savedPath: social.me?.photoPath,
                                         opensOptions: photoFirst)
                }
                .listRowBackground(Color.clear)
                Section {
                    LabeledContent("Name") {
                        TextField("Name", text: $name)
                            .textContentType(.name)
                            .multilineTextAlignment(.trailing)
                    }
                    Picker("Class of", selection: $classYear) {
                        ForEach(ClassYear.choices, id: \.self) { Text(String($0)).tag($0) }
                    }
                }
                .listRowBackground(Color.surface)
            }
            .disabled(saving)
            .onPage()
            .navigationTitle("Edit profile")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(saving)
            .onAppear {
                if let me = social.me {
                    name = me.name
                    classYear = ClassYear.picked(me.classYear)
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
            PageHeading("Blocked people")
            if social.blocked.isEmpty {
                if loaded {
                    Text("You haven't blocked anyone.").foregroundStyle(Color.inkSoft)
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
            }
            ForEach(social.blocked) { person in
                PersonRow(person: person) {
                    Button("Unblock") { Task { await social.unblock(person) } }
                        .buttonStyle(.secondaryAction)
                }
            }
        }
        .onPage()
        .titledPage("Blocked people")
        .task {
            await social.refreshBlocked()
            loaded = true
        }
    }
}

/// What you get notified about: only what friends say out loud (going soon, I'm here), and someone joining you or
/// backing out. Walking in with automatic check-in notifies nobody.
struct NotificationSettingsView: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.openURL) private var openURL
    @State private var settings = NotifySettings()
    @State private var loaded = false
    @State private var allowed = true

    var body: some View {
        Form {
            PageHeading("Notifications")
            if !allowed {
                Section {
                    Button {
                        openURL(URL(string: UIApplication.openSettingsURLString)!)
                    } label: {
                        Label("Notifications are off for this app. Tap to turn them on in Settings.", systemImage: "bell.slash")
                    }
                }
                .listRowBackground(Color.surface)
            }

            Section {
                Toggle(isOn: on($settings.going)) { Label("Friends going soon", systemImage: "figure.walk").labelStyle(.row) }
                Toggle(isOn: on($settings.arrivals)) { Label("Friends say they're at Foco", systemImage: "fork.knife").labelStyle(.row) }
                Toggle(isOn: $settings.joins) { Label("Someone joins or backs out", systemImage: "person.2").labelStyle(.row) }
            } header: {
                Text("Friends")
            }
            .listRowBackground(Color.surface)

        }
        .onPage()
        .titledPage("Notifications")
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

    /// On means from all friends.
    private func on(_ scope: Binding<NotifyScope>) -> Binding<Bool> {
        Binding(get: { scope.wrappedValue != .off }, set: { scope.wrappedValue = $0 ? .all : .off })
    }
}
