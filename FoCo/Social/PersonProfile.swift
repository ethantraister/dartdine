import SwiftUI

/// A person's photo filling its frame, cropped to fill, or their initials on their own color, for showing it big.
struct PersonPicture: View {
    @Environment(SocialStore.self) private var social
    let person: Person
    /// The longest side it's shown at, in points, for decoding the photo sharp enough.
    var points: CGFloat = 200

    var body: some View {
        GeometryReader { geo in
            Group {
                if let path = person.photoPath {
                    RemoteImage(url: social.photoURL(path: path), maxPixels: points * 3) { initials(geo.size) }
                } else {
                    initials(geo.size)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .accessibilityHidden(true)
    }

    private func initials(_ size: CGSize) -> some View {
        ZStack {
            Rectangle().fill(Avatar.tint(for: person).gradient)
            if let letters = Avatar.initials(person.name) {
                Text(letters)
                    .font(.system(size: min(size.width, size.height) * 0.4, weight: .semibold))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.5)
            } else {
                Image(systemName: "person.fill").font(.system(size: min(size.width, size.height) * 0.45)).foregroundStyle(.white)
            }
        }
    }
}

/// Someone's photo, big, the way Instagram shows it when you tap a profile picture: a circle as wide as the screen
/// allows, over the dimmed page. Tap anywhere to close.
struct PhotoViewer: View {
    @Environment(\.dismiss) private var dismiss
    let person: Person

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width - 48, 400)
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Color.black.opacity(0.4)
                VStack(spacing: 18) {
                    PersonPicture(person: person, points: side)
                        .frame(width: side, height: side)
                        .clipShape(.circle)
                        .overlay(Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1))
                        .shadow(color: .black.opacity(0.35), radius: 24, y: 10)
                    Text(person.displayName)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .contentShape(.rect)
        .onTapGesture { dismiss() }
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44)
            }
            .buttonStyle(.secondaryAction)
            .buttonBorderShape(.circle)
            .padding(.trailing, 16)
            .accessibilityLabel("Close")
        }
        .presentationBackground(.clear)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(person.firstName)'s photo")
        .accessibilityAction(.escape) { dismiss() }
    }
}

/// Someone's page, opened by tapping their photo or name (like Instagram): their photo big (tap it to see it full
/// screen), where they are right now, and being friends. Yours has Edit profile.
struct PersonProfileView: View {
    /// The words in their status capsule: "Heading to Foco · In 29 min · Light side", or "At Foco now · Dark side".
    /// Each part after a dot starts with a capital (Ethan), like the line under "You're heading over".
    static func statusText(_ checkin: Checkin) -> String {
        guard checkin.isHeading else { return "At Foco now · \(checkin.spot ?? "inside")" }
        let arriving = arrivalText(checkin)
        return "Heading to Foco · " + arriving.prefix(1).uppercased() + arriving.dropFirst()
    }

    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let person: Person
    @State private var viewing = false
    @State private var showingMore = false
    @State private var editing = false

    private var isMe: Bool { person.id == social.myId }
    /// The freshest copy, so a new photo or an accepted request shows up here right away.
    private var current: Person { isMe ? (social.me ?? person) : (social.people.first { $0.id == person.id } ?? person) }
    private var relation: String { current.relation ?? "none" }
    private var checkin: Checkin? { social.together.checkins.first { $0.user.id == person.id } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 6) {
                        Button { viewing = true } label: {
                            Avatar(person: current, size: 150)
                                .padding(5)
                                .background(Circle().fill(Color(uiColor: .systemBackground).opacity(0.6)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(isMe ? "Your photo" : "\(current.firstName)'s photo")
                        .accessibilityHint("Shows it full screen")
                        .padding(.bottom, 8)
                        Text(current.name)
                            .font(.display)
                            .foregroundStyle(Color.ink)
                            .multilineTextAlignment(.center)
                        Text(subtitle).font(.subheadline).foregroundStyle(Color.inkSoft)
                        if let checkin { status(checkin).padding(.top, 4) }
                        actions.padding(.top, 12)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
                .listRowBackground(Color.surface)
            }
            .onPage()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                if !isMe {
                    // Report, remove, and block (the App Store asks for a way to report and block people), as the
                    // system's list of actions, attached to the ⋯ so it opens from there (a toolbar menu here didn't
                    // open on iOS 26.5).
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showingMore = true } label: { Image(systemName: "ellipsis") }
                            .accessibilityLabel("More")
                            .confirmationDialog(current.firstName, isPresented: $showingMore, titleVisibility: .hidden) {
                                if let report = AppInfo.reportEmail(about: current) {
                                    Button("Report \(current.firstName)") { openURL(report) }
                                }
                                if relation == "friend" {
                                    Button("Remove friend") { Task { await social.removeFriend(current) } }
                                }
                                // The red Block in this list is the confirmation (as iOS does it); a second "Block Maya?" on top of
                                // the closing list didn't work on iOS 26.5. Their page closes, and a note says where to unblock.
                                Button("Block \(current.firstName)", role: .destructive) {
                                    let person = current
                                    dismiss()
                                    Task { await social.block(person) }
                                }
                            }
                    }
                }
            }
            .fullScreenCover(isPresented: $viewing) { PhotoViewer(person: current) }
            .sheet(isPresented: $editing) { EditProfileSheet() }
        }
    }

    private var subtitle: String {
        var parts: [String] = []
        if let year = current.classYear { parts.append("Class of \(String(year))") }
        if isMe {
            parts.append("You")
        } else if relation == "friend" {
            parts.append(current.isClose ? "Close friend" : "Friends")
        }
        return parts.joined(separator: " · ")
    }

    /// Where they are right now, if they're at Foco or on the way. Just the words, centered in their capsule (a dot
    /// beside them pushed them off center).
    private func status(_ checkin: Checkin) -> some View {
        Text(Self.statusText(checkin))
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .solid(in: Capsule())
    }

    @ViewBuilder private var actions: some View {
        if isMe {
            Button("Edit profile") { editing = true }.buttonStyle(.secondaryAction)
        } else {
            HStack(spacing: 10) {
                switch relation {
                case "friend":
                    Button { Task { await social.setClose(current, !current.isClose) } } label: {
                        // The star and its words side by side, not a Label: in this list a Label's words came out
                        // invisible, leaving the star off to one side of an empty capsule.
                        HStack(spacing: 6) {
                            Image(systemName: current.isClose ? "star.fill" : "star")
                            Text("Close friend")
                        }
                    }
                    .buttonStyle(.secondaryAction)
                    .accessibilityLabel(current.isClose ? "\(current.firstName) is a close friend" : "Make \(current.firstName) a close friend")
                    if let checkin, social.myCheckin == nil && social.myHeading == nil {
                        Button("I'm coming") { Task { await social.join(checkin) } }.buttonStyle(.primaryCompact)
                    }
                case "incoming":
                    Button("Accept") { Task { await social.accept(current) } }.buttonStyle(.primaryCompact)
                    Button("Decline") { Task { await social.removeFriend(current) } }.buttonStyle(.secondaryAction)
                case "outgoing":
                    Button("Cancel request") { Task { await social.removeFriend(current) } }.buttonStyle(.secondaryAction)
                default:
                    Button { Task { await social.addFriend(current) } } label: {
                        // White like its text: in a list row the icon took the accent green, vanished into the button,
                        // and left the words off center.
                        Label("Add friend", systemImage: "person.badge.plus").foregroundStyle(.white)
                    }
                    .buttonStyle(.primaryCompact)
                }
            }
            .controlSize(.large)
        }
    }
}

/// Tapping opens this person's page. The view keeps its own look and parts for VoiceOver, which gets an
/// "Open profile" action instead.
private struct OpensProfile: ViewModifier {
    let person: Person
    @State private var open = false

    func body(content: Content) -> some View {
        content
            .contentShape(.rect)
            .onTapGesture { open = true }
            .accessibilityAction(named: Text("Open profile")) { open = true }
            .sheet(isPresented: $open) { PersonProfileView(person: person) }
    }
}

extension View {
    /// Tap to open this person's page (their photo big, where they are, being friends).
    func opensProfile(_ person: Person) -> some View { modifier(OpensProfile(person: person)) }
}
