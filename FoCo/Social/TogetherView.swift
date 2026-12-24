import SwiftUI

/// Home: who's at Foco, drawn as a plan of the place ('53 Commons) with your friends as pins in the room they're in,
/// like the pin on the app icon. Friends heading over wait at the door with their minutes. Under the plan, the same
/// people as rows (their page, and I'm coming), and low on the screen the one thing you do by hand: say you're heading
/// over (checking in is automatic).
struct TogetherView: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.tabIsActive) private var active
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showCheckIn = false
    @State private var showHeading = false
    @State private var showFriends = false
    @State private var closedAlert: Date?
    /// Set once the first load has settled, so the pins don't all drop in when the app opens.
    @State private var settled = false
    @State private var bar = TabBarState.shared

    private var noFriends: Bool { social.loadedPeople && social.friends.isEmpty && social.incoming.isEmpty }
    /// Without automatic check-in (off, or no location access), the only way to show up here.
    private var showsCheckInByHand: Bool { social.myCheckin == nil && !PresenceMonitor.shared.isWorking }
    private var hasMainAction: Bool { noFriends || social.myCheckin == nil }

    var body: some View {
        NavigationStack {
            page
                .untitledPage("Foco")
                .tabRoot()
                .refreshable { await social.refreshAll() }
                .task(id: active) {
                    guard active else { return }
                    social.noteUse(.together)
                    // Asked when it means something (adding friends, posting going soon), not on arrival.
                    await Push.registerIfAllowed(ask: false)
                    // Who's here refreshes every 30 s. During a meal, automatic check-in also takes a location reading
                    // then, since iOS can take minutes to report walking in while the app is open.
                    while !Task.isCancelled {
                        await social.refreshTogether()
                        if Meal.serving() != nil { PresenceMonitor.shared.refresh() }
                        try? await Task.sleep(for: .seconds(30))
                    }
                }
                .task(id: social.loadedTogether) {
                    guard social.loadedTogether, !settled else { return }
                    try? await Task.sleep(for: .seconds(1))
                    settled = true
                }
                .modifier(HomeMoments(settled: settled, active: active))
                .sheet(isPresented: $showCheckIn) { CheckInSheet() }
                .sheet(isPresented: $showHeading) { HeadingSheet() }
                .sheet(isPresented: $showFriends) { FriendsView() }
                .closedAlert($closedAlert)
        }
        .id(bar.stackID(.together))
    }

    private var page: some View {
        ScrollView {
            TimelineView(.everyMinute) { context in
                content(now: context.date)
            }
            .padding(.horizontal, Space.page)
        }
        .contentMargins(.bottom, Space.l, for: .scrollContent)
        .background { Color.page.ignoresSafeArea() }
        .safeAreaInset(edge: .bottom, spacing: 0) { if hasMainAction { actionBar } }
    }

    private func content(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Side by side, or stacked when the text is too big for one line.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center) {
                    MealStatus(now: now).fixedSize()
                    Spacer(minLength: Space.m)
                    friendsButton
                }
                VStack(alignment: .leading, spacing: Space.s) {
                    MealStatus(now: now)
                    friendsButton
                }
            }
            .padding(.top, Space.s)

            let line = headline(now: now)
            Text(line.title)
                .font(.display)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Space.m)
                .redacted(reason: social.loadedTogether ? [] : .placeholder)
                .accessibilityAddTraits(.isHeader)
            if let detail = line.detail {
                Text(detail)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Space.xs)
            }

            if social.isOffline {
                OfflineNote().padding(.top, Space.m)
            }

            FocoPlan(here: here, heading: heading, myId: social.myId, now: now)
                .animation(settled ? Motion.moment(reduced: reduceMotion) : nil, value: planKey)
                .padding(.top, Space.l)

            if let mine = social.myCheckin {
                MyCheckinCard(checkin: mine).padding(.top, Space.l)
            } else if let mine = social.myHeading {
                MyHeadingCard(checkin: mine).padding(.top, Space.l)
            }

            if !social.friendsHeading.isEmpty {
                group("On the way") {
                    ForEach(social.friendsHeading) { checkin in
                        FriendRow(checkin: checkin, detail: arrivalText(checkin), joiningYou: checkin.joining == social.myId,
                                  join: canJoin && checkin.eta != nil ? {
                                      Task { await social.headOver(at: max(checkin.eta!, .now.addingTimeInterval(60)), spot: checkin.spot, joining: checkin.user.id) }
                                  } : nil,
                                  joinHint: "Tells \(checkin.user.firstName) you're going at the same time")
                    }
                }
            }
            if !social.friendsHere.isEmpty {
                group("Here now") {
                    ForEach(social.friendsHere) { checkin in
                        FriendRow(checkin: checkin, detail: checkin.spot ?? "At Foco",
                                  join: canJoin ? {
                                      Task { await social.headOver(at: .now.addingTimeInterval(10 * 60), spot: checkin.spot, joining: checkin.user.id) }
                                  } : nil,
                                  joinHint: "Tells \(checkin.user.firstName) you'll be there in about 10 minutes")
                    }
                }
            }

            if social.isLocalDemo && !DemoBanner.hidden {
                DemoBanner().padding(.top, Space.xl)
            }
        }
    }

    private var friendsButton: some View {
        FriendsButton(requests: social.incoming.count) { showFriends = true }
    }

    /// The one thing to do, low on the screen where a thumb reaches it.
    private var actionBar: some View {
        VStack(spacing: Space.xs) {
            if noFriends {
                Button("Find friends") { showFriends = true }.buttonStyle(.primaryAction)
            } else {
                Button(social.myHeading == nil ? "I'm heading over" : "Change time") { showHeading = true }
                    .buttonStyle(.primaryAction)
                if showsCheckInByHand {
                    Button("I'm already here") {
                        if FoCoHours.isOpen(at: .now) { showCheckIn = true } else { closedAlert = .now }
                    }
                    .buttonStyle(.quietAction)
                }
            }
        }
        .padding(.horizontal, Space.page)
        .padding(.top, Space.m)
        // Clear of the bottom bar, which floats over the page.
        .padding(.bottom, bar.visible ? TabBarState.height + 10 : Space.m)
        .frame(maxWidth: .infinity)
        .background(alignment: .top) {
            VStack(spacing: 0) {
                LinearGradient(colors: [Color.page.opacity(0), Color.page], startPoint: .top, endPoint: .bottom).frame(height: 20)
                Color.page
            }
            .padding(.top, -20)
            .ignoresSafeArea(edges: .bottom)
        }
    }

    private func group<Rows: View>(_ title: String, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).smallCaps().foregroundStyle(Color.dartmouthGreen).accessibilityAddTraits(.isHeader)
            rows()
        }
        .padding(.top, Space.xl - Space.s)
    }

    /// I'm coming shows only while you're neither here nor on your way.
    private var canJoin: Bool { social.myCheckin == nil && social.myHeading == nil }

    /// Everyone in the room, you first.
    private var here: [Checkin] { (social.myCheckin.map { [$0] } ?? []) + social.friendsHere }
    private var heading: [Checkin] { (social.myHeading.map { [$0] } ?? []) + social.friendsHeading }

    /// Changes whenever someone arrives, leaves, or moves, so the pins move with a spring.
    private var planKey: String {
        (here + heading).map { "\($0.id):\($0.spot ?? "-"):\($0.isHeading)" }.joined(separator: ",")
    }

    /// The screen's one big line, and the line under it.
    private func headline(now: Date) -> (title: String, detail: String?) {
        guard social.loadedTogether else { return ("2 friends at Foco", nil) }
        if noFriends { return ("Add your friends", "See when they're at Foco, and they'll see you.") }
        let count = social.friendsHere.count
        let onTheWay = Self.onTheWay(social.friendsHeading.map(\.user.firstName))
        if count == 0 {
            if social.myCheckin != nil {
                return ("You're at Foco", onTheWay ?? "None of your friends are here yet. They'll see you're here.")
            }
            let closed = FoCoHours.isOpen(at: now) ? nil : "Foco is closed. \(FoCoHours.nextOpening(after: now))."
            return ("No friends here yet", onTheWay ?? closed ?? "None of your friends are at Foco right now.")
        }
        let title = count == 1 ? "1 friend at Foco" : "\(count) friends at Foco"
        if let onTheWay { return (title, onTheWay) }
        if social.myCheckin != nil { return (title, "And they can see you're here.") }
        if social.myHeading != nil { return (title, "They'll see you're on the way.") }
        return (title, "Heading over? Let them know.")
    }

    static func onTheWay(_ names: [String]) -> String? {
        switch names.count {
        case 0: nil
        case 1: "\(names[0])'s on the way."
        case 2: "\(names[0]) and \(names[1]) are on the way."
        default: "\(names[0]) and \(names.count - 1) others are on the way."
        }
    }
}

/// The moments: your pin dropping into the room when you check in (a firm tap), posting that you're heading over (a
/// success tap), and a friend walking in while you're looking (a light tap). Not on the first load.
private struct HomeMoments: ViewModifier {
    @Environment(SocialStore.self) private var social
    let settled: Bool
    let active: Bool

    func body(content: Content) -> some View {
        let checkedIn: Date? = social.myCheckin?.startedAt
        let heading: Date? = social.myHeading?.eta
        let here: Int = social.friendsHere.count
        return content
            .sensoryFeedback(.impact(weight: .heavy), trigger: checkedIn) { (old: Date?, new: Date?) -> Bool in
                settled && old == nil && new != nil
            }
            .sensoryFeedback(.success, trigger: heading) { (old: Date?, new: Date?) -> Bool in
                settled && new != nil && old != new
            }
            .sensoryFeedback(.impact(weight: .light), trigger: here) { (old: Int, new: Int) -> Bool in
                settled && active && new > old
            }
    }
}

/// "Dinner · until 8:30 PM" with a marigold dot while a meal is on; "Closed · Breakfast at 7:30 AM" otherwise.
private struct MealStatus: View {
    let now: Date

    var body: some View {
        let serving = Meal.serving(at: now)
        HStack(spacing: Space.s) {
            Circle()
                .fill(serving == nil ? Color.inkSoft.opacity(0.5) : Color.live)
                .frame(width: 9, height: 9)
                .background(Circle().fill(Color.live.opacity(serving == nil ? 0 : 0.25)).frame(width: 17, height: 17))
                .accessibilityHidden(true)
            Text(text(serving))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.inkSoft)
        }
    }

    private func text(_ serving: (meal: Meal, ends: Date)?) -> String {
        guard let serving else { return "Closed · \(FoCoHours.nextOpening(after: now).replacingOccurrences(of: " at ", with: " "))" }
        let ends = serving.ends.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: FoCoCalendar.tz))
        return "\(serving.meal.title) · until \(ends)"
    }
}

/// Friends, top right: your friends list, with new requests as a count.
private struct FriendsButton: View {
    let requests: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "person.2").font(.subheadline.weight(.semibold))
                Text("Friends").font(.subheadline.weight(.semibold))
                CountBadge(count: requests)
            }
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .solid(in: Capsule())
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(requests == 0 ? "Friends" : "Friends, \(requests) new requests")
    }
}

// MARK: - The plan of Foco

/// The home's one picture: Foco as one room with everyone there as a pin, like the pin on the app icon, and people
/// heading over waiting at the door with their minutes. Not split by side: automatic check-in can't tell the dark side
/// from the light side, so most people would have no side. (A side someone picks shows in their row.) When someone
/// arrives their pin slides in from the door; yours drops into the room when you check in.
private struct FocoPlan: View {
    let here: [Checkin]
    let heading: [Checkin]
    let myId: UUID?
    let now: Date
    @Namespace private var pins
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.s) {
                Text("Inside").smallCaps().foregroundStyle(Color.inkSoft)
                FlowLayout(spacing: Space.s) {
                    ForEach(here) { pin($0) }
                }
            }
            .padding(Space.m)
            .frame(maxWidth: .infinity, minHeight: 124, alignment: .topLeading)
            .background(Color.room, in: .rect(cornerRadius: Radius.room, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.room, style: .continuous).strokeBorder(Color.roomEdge, lineWidth: 2))
            door
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
    }

    /// The door at the bottom, and whoever's heading over waiting at it.
    private var door: some View {
        VStack(spacing: Space.s) {
            Capsule().fill(Color.roomEdge).frame(width: 56, height: 4).accessibilityHidden(true)
            if !heading.isEmpty {
                FlowLayout(spacing: Space.s) {
                    ForEach(heading) { checkin in
                        let mine = checkin.user.id == myId
                        HStack(spacing: Space.s) {
                            Avatar(person: checkin.user, size: 28)
                                .matchedGeometryEffect(id: checkin.user.id, in: pins)
                            Text("\(mine ? "You" : checkin.user.firstName) · \(minutes(checkin))")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.ink)
                                .fixedSize()
                        }
                        .padding(.leading, 4)
                        .padding(.trailing, Space.m)
                        .frame(minHeight: 36)
                        .background(Color.surface, in: .capsule)
                        .overlay(Capsule().strokeBorder(mine ? Color.dartmouthGreen : Color.roomEdge, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                        .opensProfile(checkin.user)
                        .transition(reduceMotion ? .opacity : .scale(scale: 0.7).combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func pin(_ checkin: Checkin) -> some View {
        let mine = checkin.user.id == myId
        return VStack(spacing: 0) {
            Avatar(person: checkin.user, size: 40)
                .padding(3)
                .background(Circle().fill(mine ? Color.dartmouthDeep : Color.white))
                .shadow(color: .black.opacity(0.22), radius: 3, y: 2)
                .matchedGeometryEffect(id: checkin.user.id, in: pins)
            // The pin's point, like the logo's.
            Image(systemName: "arrowtriangle.down.fill")
                .font(.system(size: 9))
                .foregroundStyle(mine ? Color.dartmouthDeep : Color.white)
                .offset(y: -3)
            Text(mine ? "You" : checkin.user.firstName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.ink)
                .fixedSize()
        }
        .frame(minWidth: 52)
        .opensProfile(checkin.user)
        .transition(reduceMotion ? .opacity : mine ? .pinDrop : .scale(scale: 0.6).combined(with: .opacity))
    }

    private func minutes(_ checkin: Checkin) -> String {
        guard let eta = checkin.eta else { return "soon" }
        let mins = Int(eta.timeIntervalSince(now) / 60)
        return mins <= 1 ? "any minute" : "\(mins) min"
    }

    /// The plan, read aloud: who's inside, and who's on the way.
    private var summary: String {
        func names(_ list: [Checkin]) -> String {
            ListFormatter.localizedString(byJoining: list.map { $0.user.id == myId ? "you" : $0.user.firstName })
        }
        var parts: [String] = []
        if !here.isEmpty { parts.append("Inside: \(names(here))") }
        if !heading.isEmpty { parts.append("On the way: \(names(heading))") }
        return "Plan of Foco. " + (parts.isEmpty ? "No one's here yet." : parts.joined(separator: ". ") + ".")
    }
}

private struct PinDrop: ViewModifier {
    let up: Bool
    func body(content: Content) -> some View {
        content.offset(y: up ? -56 : 0).opacity(up ? 0 : 1)
    }
}

extension AnyTransition {
    /// Your pin falling into its room when you check in (with the moment's spring, it lands with a little bounce).
    static var pinDrop: AnyTransition { .modifier(active: PinDrop(up: true), identity: PinDrop(up: false)) }
}

// MARK: - You

/// You're here: which side (so friends can find you), and Leave.
private struct MyCheckinCard: View {
    @Environment(SocialStore.self) private var social
    let checkin: Checkin

    private var room: String? { checkin.spot.flatMap { FoCoRoom.all.contains($0) ? $0 : nil } }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            // No photo of you here: your pin in the plan already shows you.
            HStack(spacing: Space.m) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("You're here").font(.headline).foregroundStyle(Color.ink)
                    // Which side and who sees it. Not when it runs out: how long you'll stay isn't anyone's business.
                    let detail = [room ?? "Pick your side so friends can find you", checkin.audience == .close ? "close friends" : nil]
                        .compactMap { $0 }
                    Text(detail.joined(separator: " · ")).font(.subheadline).foregroundStyle(Color.inkSoft)
                }
                Spacer(minLength: Space.s)
                Button("Leave") { Task { await social.checkOut() } }.buttonStyle(.secondaryAction)
            }
            .accessibilityElement(children: .combine)
            ChoiceRow(options: FoCoRoom.all, selected: room) { r in Task { await social.setSpot(r) } }
        }
        .padding(Space.m + Space.xs)
        .background(Color.surface, in: .rect(cornerRadius: Radius.card, style: .continuous))
    }
}

/// You're heading over: when, and Not going.
private struct MyHeadingCard: View {
    @Environment(SocialStore.self) private var social
    let checkin: Checkin

    var body: some View {
        HStack(spacing: Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text("You're heading over").font(.headline).foregroundStyle(Color.ink)
                Text(arrivalText(checkin) + (checkin.audience == .close ? " · close friends" : ""))
                    .font(.subheadline).foregroundStyle(Color.inkSoft)
            }
            Spacer(minLength: Space.s)
            Button("Not going") { Task { await social.checkOut() } }.buttonStyle(.secondaryAction)
        }
        .accessibilityElement(children: .combine)
        .padding(Space.m + Space.xs)
        .background(Color.surface, in: .rect(cornerRadius: Radius.card, style: .continuous))
    }
}

// MARK: - Friends as rows

/// A friend at Foco or on the way: their photo and name open their page; I'm coming tells them you're joining.
private struct FriendRow: View {
    let checkin: Checkin
    let detail: String
    var joiningYou = false
    let join: (() -> Void)?
    let joinHint: String

    var body: some View {
        HStack(spacing: Space.m) {
            HStack(spacing: Space.m) {
                Avatar(person: checkin.user, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(checkin.user.displayName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(detail).font(.subheadline).foregroundStyle(Color.inkSoft)
                    if joiningYou {
                        Text("Joining you").font(.caption.weight(.semibold)).foregroundStyle(Color.dartmouthGreen)
                    }
                }
            }
            .opensProfile(checkin.user)
            Spacer(minLength: Space.s)
            if let join {
                Button("I'm coming", action: join)
                    .buttonStyle(.secondaryAction)
                    .accessibilityHint(joinHint)
            }
        }
        .padding(.vertical, Space.m)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.hairline).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}

/// Shown when the app can't reach the server, in place of spinners.
struct OfflineNote: View {
    var body: some View {
        Label("No connection. Pull down to try again.", systemImage: "wifi.slash")
            .font(.subheadline)
            .foregroundStyle(Color.inkSoft)
    }
}

extension View {
    /// "Foco is closed at 9:00 PM", for when you pick a time Foco isn't open.
    func closedAlert(_ time: Binding<Date?>) -> some View {
        alert(time.wrappedValue.map(FoCoHours.closedTitle) ?? "Foco is closed",
              isPresented: Binding(get: { time.wrappedValue != nil }, set: { if !$0 { time.wrappedValue = nil } }),
              presenting: time.wrappedValue) { _ in
            Button("OK", role: .cancel) {}
        } message: { date in
            Text(FoCoHours.closedMessage(at: date))
        }
    }
}

/// The automatic check-in switch, with a way to fix location access when it can't work. In Me, and on the last step
/// of signing up.
struct AutoCheckinSetting: View {
    @Bindable private var presence = PresenceMonitor.shared
    @Environment(\.openURL) private var openURL

    var body: some View {
        Toggle(isOn: $presence.enabled) {
            Label("Check me in automatically", systemImage: "location").labelStyle(.row)
        }
        if presence.enabled && (presence.isDenied || presence.needsAlways) {
            Button {
                openURL(URL(string: UIApplication.openSettingsURLString)!)
            } label: {
                Label(presence.isDenied
                      ? "Location is off for this app, so this can't work. Tap to turn it on in Settings."
                      : "Set Location to “Always” in Settings so the app can check you in when it's closed.",
                      systemImage: "location.slash")
                    .font(.subheadline)
            }
        }
    }
}

func arrivalText(_ checkin: Checkin) -> String {
    var parts: [String] = []
    if let eta = checkin.eta {
        let mins = Int(eta.timeIntervalSinceNow / 60)
        // How long until they're there, on one line next to the I'm coming button (not the clock time as well).
        parts.append(mins <= 1 ? "any minute" : "in \(mins) min")
    } else {
        parts.append("soon")
    }
    if let spot = checkin.spot { parts.append(spot) }
    return parts.joined(separator: " · ")
}

/// "Blocked Maya…" and other short notes, shown for a few seconds at the bottom of the screen.
struct ToastBar: View {
    let toast: SocialStore.Toast

    var body: some View {
        HStack(spacing: 12) {
            Text(toast.message).font(.subheadline.weight(.medium))
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.page)
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(Color.ink, in: .rect(cornerRadius: Radius.card, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

private struct ToastHost: ViewModifier {
    @Environment(SocialStore.self) private var social

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom) {
                if let toast = social.toast { ToastBar(toast: toast) }
            }
            .animation(Motion.quick, value: social.toast?.id)
    }
}

extension View {
    /// Shows the store's toast at the bottom of a sheet. (In the tabs, the app shows it just above the bottom bar.)
    func toastHost() -> some View { modifier(ToastHost()) }
}
