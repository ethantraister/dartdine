import SwiftUI
import UserNotifications

enum FoCoRoom {
    static let all = ["Dark side", "Light side", "Upstairs"]
}

struct CheckInSheet: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    @State private var spot: String?
    @State private var minutes = 45
    @State private var closedAlert: Date?
    @Bindable private var presence = PresenceMonitor.shared

    var body: some View {
        NavigationStack {
            Form {
                Section("Which side?") {
                    ChoiceRow(options: FoCoRoom.all, selected: spot) { room in spot = spot == room ? nil : room }
                        .padding(.vertical, 4)
                }
                .listRowBackground(Color.surface)
                Section {
                    Picker("Duration", selection: $minutes) {
                        ForEach([30, 45, 60], id: \.self) { Text("\($0) min").tag($0) }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("For about")
                } footer: {
                    Text("It disappears on its own after \(minutes) minutes.")
                }
                .listRowBackground(Color.surface)
                Section {
                    Toggle("Check me in automatically", isOn: $presence.enabled)
                } footer: {
                    Text("When you walk into Foco during a meal, your friends see you're there, and you're checked out when you leave. Uses your location only near Foco.")
                }
                .listRowBackground(Color.surface)
                if social.myCheckin != nil {
                    Section {
                        Button("I left Foco", role: .destructive) {
                            Task { await social.checkOut() }
                            dismiss()
                        }
                    }
                    .listRowBackground(Color.surface)
                }
            }
            .onPage()
            .navigationTitle("I'm at Foco")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if let mine = social.myCheckin {
                    spot = mine.spot.flatMap { FoCoRoom.all.contains($0) ? $0 : nil }
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Check in") {
                        guard FoCoHours.isOpen(at: .now) else { closedAlert = .now; return }
                        Task { await social.checkIn(spot: spot, minutes: minutes) }
                        dismiss()
                    }
                    .bold()
                }
            }
            .closedAlert($closedAlert)
        }
        .presentationDetents([.medium, .large])
    }
}

/// "I'll be at Foco in…": 15 min, 30 min, 1 hour, or a time you pick, and which side. Nothing else: all your friends
/// see it and get a notification (their own Notifications settings decide whether they hear about it).
struct HeadingSheet: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    @State private var minutes: Int? = 30
    @State private var customTime = HeadingSheet.fiveMinuteMark(after: .now.addingTimeInterval(45 * 60))
    @State private var spot: String?
    @State private var closedAlert: Date?
    @State private var tooLate = false
    /// Checking in by hand, for when automatic check-in is off: it lives here, not on the home screen, since most
    /// people never need it.
    private let alreadyHere: (() -> Void)?

    init(alreadyHere: (() -> Void)? = nil) { self.alreadyHere = alreadyHere }

    private static let options: [(Int, String)] = [(15, "15 min"), (30, "30 min"), (60, "1 hour")]

    /// The next five-minute mark, like the picker's steps.
    static func fiveMinuteMark(after date: Date) -> Date {
        let minute = FoCoCalendar.cal.component(.minute, from: date)
        return FoCoCalendar.cal.date(byAdding: .minute, value: (5 - minute % 5) % 5, to: date) ?? date
    }

    /// The time you picked, today (or just after midnight for Late Night).
    private var eta: Date {
        if let minutes { return Date.now.addingTimeInterval(Double(minutes) * 60) }
        let c = FoCoCalendar.cal.dateComponents([.hour, .minute], from: customTime)
        var date = FoCoCalendar.cal.date(bySettingHour: c.hour ?? 0, minute: c.minute ?? 0, second: 0, of: .now) ?? customTime
        if date < Date.now.addingTimeInterval(-5 * 60) { date = FoCoCalendar.adding(days: 1, to: date) }
        return date
    }

    /// That time on Foco's clock, as the picker shows it (not the phone's, which may be on another time zone).
    private var etaTime: String { eta.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: FoCoCalendar.tz)) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    FlowLayout {
                        ForEach(Self.options, id: \.0) { option in
                            Chip(title: option.1, selected: minutes == option.0) { minutes = option.0 }
                        }
                        Chip(title: "Custom", selected: minutes == nil, systemImage: "clock") { minutes = nil }
                    }
                    .padding(.vertical, 4)
                    if minutes == nil {
                        DatePicker("Time", selection: $customTime, displayedComponents: .hourAndMinute)
                            .environment(\.timeZone, FoCoCalendar.tz)
                    }
                } header: {
                    Text("I'll be at Foco in")
                } footer: {
                    Text(FoCoHours.isOpen(at: eta) ? "Around \(etaTime)." : "Foco is closed at \(etaTime).")
                }
                .listRowBackground(Color.surface)

                Section("Which side?") {
                    ChoiceRow(options: FoCoRoom.all, selected: spot) { room in spot = spot == room ? nil : room }
                        .padding(.vertical, 4)
                }
                .listRowBackground(Color.surface)

                if let alreadyHere {
                    Section {
                        Button("I'm already here") {
                            alreadyHere()
                            dismiss()
                        }
                    }
                    .listRowBackground(Color.surface)
                }

                if social.myHeading != nil {
                    Section {
                        Button("Not going anymore", role: .destructive) {
                            Task { await social.checkOut() }
                            dismiss()
                        }
                    }
                    .listRowBackground(Color.surface)
                }
            }
            .onPage()
            .navigationTitle("Heading over")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if let mine = social.myHeading { spot = mine.spot }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Post") {
                        let when = eta
                        guard FoCoHours.isOpen(at: when) else { closedAlert = when; return }
                        guard when < Date.now.addingTimeInterval(150 * 60) else { tooLate = true; return }
                        Task {
                            await social.headOver(at: when, spot: spot, notify: true)
                            // So you hear when someone's coming too (asks once; iOS remembers the answer).
                            await Push.registerIfAllowed(ask: true)
                        }
                        dismiss()
                    }
                    .bold()
                }
            }
            .closedAlert($closedAlert)
            .alert("That's a while from now", isPresented: $tooLate) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Going soon is for the next couple of hours.")
            }
        }
        .presentationDetents([.large])
    }
}

struct FriendsView: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    var embedded = false
    /// Right after joining (the last step of signing up): the same screen, with a line about why, and the two
    /// switches that make Together work.
    var welcome = false
    @State private var notifications: UNAuthorizationStatus = .authorized
    @State private var query = ""
    @FocusState private var searchFocused: Bool
    @State private var results: [Person] = []
    @State private var searching = false

    var body: some View {
        if embedded {
            content
        } else {
            NavigationStack {
                content.toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                }
            }
            .toastHost()
        }
    }

    private var content: some View {
        List {
            Section {
                SearchField(text: $query, focused: $searchFocused, prompt: "Find people by name", id: "friendSearch")
                    .padding(.vertical, 12)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            .listRowBackground(Color.surface)

            if query.trimmingCharacters(in: .whitespaces).count >= 2 {
                Section {
                    if results.isEmpty {
                        if searching {
                            ProgressView().frame(maxWidth: .infinity)
                        } else {
                            Text("No one by that name has joined yet.").foregroundStyle(Color.inkSoft)
                        }
                    }
                    ForEach(results) { person in
                        PersonRow(person: person) { relationButton(person) }
                    }
                } header: {
                    SectionTitle("People at Dartmouth")
                }
                .listRowBackground(Color.surface)
            } else {
                if welcome {
                    Section {
                        Text("Add the people you eat with. You'll see when they're at Foco, and they'll see you.")
                            .font(.subheadline)
                            .foregroundStyle(Color.inkSoft)
                            .listRowBackground(Color.clear)
                    }
                    .listRowBackground(Color.surface)
                    // The two switches that make Together work without effort: hearing from friends, and showing up
                    // when you walk in. Both stay off unless you choose them.
                    Section {
                        if notifications == .notDetermined {
                            Button {
                                Task {
                                    await Push.registerIfAllowed(ask: true)
                                    notifications = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
                                }
                            } label: {
                                Label("Know when friends head to Foco", systemImage: "bell.badge").labelStyle(.row)
                            }
                        }
                        AutoCheckinSetting()
                    } footer: {
                        Text(notifications == .notDetermined
                             ? "Notifications are only what friends do: going soon and joining you. Automatic check-in shows friends you're at Foco when you walk in during a meal, nothing else. Change either in Me."
                             : "Shows friends you're at Foco when you walk in during a meal, nothing else. Change it anytime in Me.")
                    }
                    .listRowBackground(Color.surface)
                }

                // Every row below is laid out the same way: a photo, a name, and a gray line when there's more to say.
                if !social.incoming.isEmpty {
                    Section {
                        ForEach(social.incoming) { FriendRequestRow(person: $0) }
                    } header: {
                        SectionTitle("Friend requests")
                    }
                    .listRowBackground(Color.surface)
                }

                Section {
                    if social.friends.isEmpty {
                        Text("Search for people by name above to add them.").foregroundStyle(Color.inkSoft)
                    }
                    // Close friends say so in gray. Making someone one, or removing them, is on their page.
                    ForEach(social.friends) { person in
                        PersonRow(person: person, subtitle: person.isClose ? "Close friend" : nil) { EmptyView() }
                    }
                } header: {
                    SectionTitle("Friends")
                }
                .listRowBackground(Color.surface)

                if !social.outgoing.isEmpty {
                    Section {
                        ForEach(social.outgoing) { person in
                            PersonRow(person: person) {
                                Button("Cancel") { Task { await social.removeFriend(person) } }.buttonStyle(.secondaryAction)
                            }
                        }
                    } header: {
                        SectionTitle("Requests you sent")
                    }
                    .listRowBackground(Color.surface)
                }

            }
        }
        .onPage()
        .navigationTitle(welcome ? "Add your friends" : "Friends")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.immediately)
        .task(id: query) {
            let q = query.trimmingCharacters(in: .whitespaces)
            guard q.count >= 2 else { results = []; searching = false; return }
            searching = true
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            results = await social.search(q)
            searching = false
        }
        .refreshable { await social.refreshAll() }
        .task {
            if welcome { notifications = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus }
        }
    }

    @ViewBuilder private func relationButton(_ person: Person) -> some View {
        let relation = social.people.first { $0.id == person.id }?.relation ?? person.relation ?? "none"
        switch relation {
        case "friend": Label("Friends", systemImage: "checkmark").font(.subheadline).foregroundStyle(Color.inkSoft)
        case "outgoing": Text("Requested").font(.subheadline).foregroundStyle(Color.inkSoft)
        case "incoming": Button("Accept") { Task { await social.accept(person) } }.buttonStyle(.primaryCompact)
        default: Button("Add") { Task { await social.addFriend(person) } }.buttonStyle(.primaryCompact)
        }
    }
}

/// A friend request: who it's from on one line, then Accept and Decline side by side underneath.
private struct FriendRequestRow: View {
    @Environment(SocialStore.self) private var social
    let person: Person

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Avatar(person: person, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(person.displayName).font(.headline).lineLimit(1)
                    Text("Wants to be friends").font(.subheadline).foregroundStyle(Color.inkSoft)
                }
            }
            .accessibilityElement(children: .combine)
            .opensProfile(person)
            HStack(spacing: 10) {
                Button { Task { await social.accept(person) } } label: {
                    Text("Accept").frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.primaryCompact)
                .accessibilityLabel("Accept \(person.firstName)")
                Button { Task { await social.removeFriend(person) } } label: {
                    Text("Decline").frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.secondaryAction)
                .accessibilityLabel("Decline \(person.firstName)")
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding(.vertical, 4)
    }
}

/// How big pictures are in list rows.
enum RowSize {
    static let avatar: CGFloat = 44
}

/// The one row layout for people in lists: a round picture, the name, and an optional gray line under it.
struct ListRow<Picture: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder let picture: () -> Picture

    var body: some View {
        HStack(spacing: 12) {
            picture()
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body).foregroundStyle(Color.ink).lineLimit(1)
                if let subtitle {
                    Text(subtitle).font(.subheadline).foregroundStyle(Color.inkSoft).lineLimit(1)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

struct PersonRow<Trailing: View>: View {
    let person: Person
    var subtitle: String? = nil
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            // Their photo and name open their page.
            ListRow(title: person.displayName, subtitle: subtitle) { Avatar(person: person, size: RowSize.avatar) }
                .opensProfile(person)
            Spacer(minLength: 8)
            trailing().fixedSize()
        }
    }
}
