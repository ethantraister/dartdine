import SwiftUI
import UserNotifications

struct CheckInSheet: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 45
    @State private var closedAlert: Date?
    @Bindable private var presence = PresenceMonitor.shared

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Segments(selection: $minutes, options: [30, 45, 60].map { ($0, "\($0) min") }, label: "Duration")
                } header: {
                    Text("For about")
                }
                .listRowBackground(Color.surface)
                Section {
                    Toggle("Check me in automatically", isOn: $presence.enabled)
                } footer: {
                    Text("Checks you in and out when you walk in and leave.")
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
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Check in") {
                        guard FoCoHours.isOpen(at: .now) else { closedAlert = .now; return }
                        Task { await social.checkIn(minutes: minutes) }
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

/// Half the screen, but never too short for the times (on an iPhone SE, half cut them off).
private struct HalfwayDetent: CustomPresentationDetent {
    static func height(in context: Context) -> CGFloat? {
        min(max(context.maxDetentValue * 0.5, 440), context.maxDetentValue)
    }
}

/// "I'll be at Foco in…": 15 min, 30 min, 1 hour, or a time you pick. While Foco is closed, the choices are when it
/// opens and just after (9:30, 9:45, 10:00, 10:30 PM for Late Night). Nothing else, not even which side: you call
/// your friend when you get there (Ethan). All your friends see it and get a notification (their own Notifications
/// settings decide whether they hear about it).
struct HeadingSheet: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.dismiss) private var dismiss
    /// Minutes from now, or (while Foco is closed) from when it opens; nil for a time you pick.
    @State private var minutes: Int? = 30
    @State private var customTime = HeadingSheet.fiveMinuteMark(after: .now.addingTimeInterval(45 * 60))
    /// When Foco opens, if it's closed as the sheet opens.
    @State private var opensAt: Date?
    @State private var closedAlert: Date?
    @State private var tooLate = false
    /// Checking in by hand, for when automatic check-in is off: it lives here, not on the home screen, since most
    /// people never need it.
    private let alreadyHere: (() -> Void)?

    init(alreadyHere: (() -> Void)? = nil) { self.alreadyHere = alreadyHere }

    private static let options: [(Int, String)] = [(15, "15 min"), (30, "30 min"), (60, "1 hour")]

    /// While Foco is closed: when it opens, and 15, 30, and 60 minutes after ("9:30 PM", "9:45 PM", …).
    static func closedOptions(opensAt: Date) -> [(Int, String)] {
        [0, 15, 30, 60].map { ($0, opensAt.addingTimeInterval(Double($0) * 60)
            .formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: FoCoCalendar.tz))) }
    }

    private var choices: [(Int, String)] { opensAt.map(Self.closedOptions) ?? Self.options }

    /// The time picked when the sheet opens: 30 minutes, unless Foco is closed by then and 15 minutes still makes it
    /// (Late Night ends at 1:30; at 1:04 AM, 30 minutes was a time it turned away).
    static func defaultMinutes(now: Date) -> Int {
        if FoCoHours.isOpen(at: now.addingTimeInterval(30 * 60)) { return 30 }
        return FoCoHours.isOpen(at: now.addingTimeInterval(15 * 60)) ? 15 : 30
    }

    /// The next five-minute mark, like the picker's steps.
    static func fiveMinuteMark(after date: Date) -> Date {
        let minute = FoCoCalendar.cal.component(.minute, from: date)
        return FoCoCalendar.cal.date(byAdding: .minute, value: (5 - minute % 5) % 5, to: date) ?? date
    }

    /// The time you picked, today (or just after midnight for Late Night).
    private var eta: Date {
        if let minutes { return (opensAt ?? .now).addingTimeInterval(Double(minutes) * 60) }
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
                        ForEach(choices, id: \.0) { option in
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
                    Text(opensAt == nil ? "I'll be at Foco in" : "Foco is closed. I'll be there at")
                } footer: {
                    Text(FoCoHours.isOpen(at: eta) ? "Around \(etaTime)." : "Foco is closed at \(etaTime).")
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
                // Closed now: the choices start when it opens. Once it's open, back to 15 min, 30 min, 1 hour.
                if !FoCoHours.isOpen(at: .now) {
                    opensAt = FoCoHours.nextOpeningTime(after: .now)
                    minutes = 0
                } else if social.myHeading == nil {
                    minutes = Self.defaultMinutes(now: .now)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Post") {
                        let when = eta
                        guard FoCoHours.isOpen(at: when) else { closedAlert = when; return }
                        guard when < (opensAt ?? .now).addingTimeInterval(150 * 60) else { tooLate = true; return }
                        Task {
                            await social.headOver(at: when, notify: true)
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
                Text("Pick a time in the next 2 hours.")
            }
        }
        // Opens halfway up, over the room; drag it up for a custom time or I'm already here.
        .presentationDetents([.custom(HalfwayDetent.self), .large])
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

    /// Everyone at Foco or on the way right now (friends only see friends' check-ins).
    private var checkins: [Checkin] { social.friendsHere + social.friendsHeading }

    /// At Foco first, then on the way, then everyone else in the order the server gives (by name).
    private var sortedFriends: [Person] {
        let here = Set(social.friendsHere.map(\.user.id)), heading = Set(social.friendsHeading.map(\.user.id))
        func rank(_ p: Person) -> Int { here.contains(p.id) ? 0 : heading.contains(p.id) ? 1 : 2 }
        return social.friends.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }

    /// A friend's line in the list: "At Foco", "On the way · 14 min", or nothing.
    static func statusLine(_ checkin: Checkin?, now: Date) -> String? {
        guard let checkin else { return nil }
        guard let eta = checkin.eta else { return "At Foco" }
        let mins = Int(eta.timeIntervalSince(now) / 60)
        return "On the way · " + (mins <= 1 ? "any minute" : "\(mins) min")
    }

    private var content: some View {
        List {
            Section {
                SearchField(text: $query, focused: $searchFocused, prompt: "Find people by name", id: "friendSearch")
                    .padding(.vertical, 8)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            } header: {
                if welcome {
                    Text("See when friends are at Foco.")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSoft)
                        .textCase(nil)
                        .padding(.bottom, 4)
                }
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
                .listRowBackground(Color.clear)
            } else {
                if welcome {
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
                        Text("Only about Foco. Change anytime in Me.")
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
                    .listRowBackground(Color.clear)
                }

                Section {
                    if social.friends.isEmpty {
                        Text("Search above to add friends.").foregroundStyle(Color.inkSoft)
                    }
                    // Who's at Foco or on the way first, saying so in green. Removing a friend is on their page.
                    ForEach(sortedFriends) { person in
                        let line = Self.statusLine(checkins.first { $0.user.id == person.id }, now: .now)
                        PersonRow(person: person, subtitle: line, live: line != nil) {
                            // Whether their going to Foco notifies you. Only you see it.
                            if social.bellsLoaded { FriendBell(person: person) }
                        }
                    }
                } header: {
                    // Not under a "Friends" title: once is enough (Ethan). Signing up, the title is "Add your friends".
                    if welcome { SectionTitle("Friends") }
                }
                // On the page itself, not a white card (Ethan); the same for requests and search results.
                .listRowBackground(Color.clear)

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
                    .listRowBackground(Color.clear)
                }

            }
        }
        .onPage()
        .listSectionSpacing(.compact)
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

/// The bell beside a friend, at the row's right edge (Ethan: like close friends, without labels or stigma). On, filled in
/// Dartmouth Green: their saying they're going to Foco, or that they're there, notifies you. Off, struck through: it
/// doesn't. It rings as it comes on and drops as it goes off. Only you see it.
struct FriendBell: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let person: Person
    @State private var rang = 0
    @State private var hushed = 0

    private var on: Bool { !social.alertsOff.contains(person.id) }

    var body: some View {
        Button {
            let turnOn = !on
            if turnOn { rang += 1 } else { hushed += 1 }
            Task { await social.setBell(turnOn, for: person) }
        } label: {
            Image(systemName: on ? "bell.fill" : "bell.slash")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(on ? Color.dartmouthGreen : Color.inkSoft)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.wiggle, value: rang)
                .symbolEffect(.bounce.down, value: hushed)
                .symbolEffectsRemoved(reduceMotion)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .animation(Motion.quick, value: on)
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityLabel("Notify me about \(person.firstName)")
        .accessibilityValue(on ? "On" : "Off")
        .accessibilityHint("When they say they're going to Foco, or that they're there")
        .accessibilityIdentifier("bell.\(person.firstName)")
    }
}

/// A friend request: who it's from on one line, then Accept and Decline side by side underneath.
private struct FriendRequestRow: View {
    @Environment(SocialStore.self) private var social
    let person: Person
    /// Accepting is a good moment: it gets the success tap.
    @State private var accepted = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Avatar(person: person, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(person.name).font(.headline).lineLimit(1)
                    Text("Wants to be friends").font(.subheadline).foregroundStyle(Color.inkSoft)
                }
            }
            .accessibilityElement(children: .combine)
            .opensProfile(person)
            HStack(spacing: 10) {
                Button {
                    accepted += 1
                    Task { await social.accept(person) }
                } label: {
                    Text("Accept").frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.primaryCompact)
                .sensoryFeedback(.success, trigger: accepted)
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
    static let avatar: CGFloat = 48
}

/// The one row layout for people in lists: a round picture, the name, and an optional line under it, gray, or green
/// when it's live ("At Foco").
struct ListRow<Picture: View>: View {
    let title: String
    var subtitle: String? = nil
    var live = false
    @ViewBuilder let picture: () -> Picture

    var body: some View {
        HStack(spacing: 14) {
            picture()
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(Color.ink).lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(.subheadline.weight(live ? .medium : .regular))
                        .foregroundStyle(live ? Color.dartmouthGreen : Color.inkSoft)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct PersonRow<Trailing: View>: View {
    let person: Person
    var subtitle: String? = nil
    var live = false
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            // Their photo and name open their page.
            ListRow(title: person.name, subtitle: subtitle, live: live) {
                Avatar(person: person, size: RowSize.avatar)
            }
                .opensProfile(person)
            Spacer(minLength: 8)
            trailing().fixedSize()
        }
    }
}
