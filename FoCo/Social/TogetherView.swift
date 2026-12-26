import SwiftUI

/// Home: who's at Foco, drawn as a plan of the place ('53 Commons) with your friends as pins in the room, like the pin
/// on the app icon. Friends heading over wait at the door with their minutes. Tapping a friend opens a small bubble
/// (how long they've been here and where they sit, or when they'll get here, and I'm coming); tapping them again there
/// opens their page. Low on the screen, the one thing you do by hand: say you're heading over (checking in is
/// automatic).
struct TogetherView: View {
    @Environment(SocialStore.self) private var social
    @Environment(\.tabIsActive) private var active
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showCheckIn = false
    @State private var showHeading = false
    @State private var showFriends = false
    @State private var closedAlert: Date?
    /// "I'm already here" in the heading-over sheet: check in once that sheet has closed.
    @State private var checkInNext = false
    /// Set once the first load has settled, so the pins don't all drop in when the app opens.
    @State private var settled = false
    @State private var bar = TabBarState.shared
    /// The page's visible height: the room takes a good share of it.
    @State private var pageHeight: CGFloat = 0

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
                .sheet(isPresented: $showHeading, onDismiss: {
                    guard checkInNext else { return }
                    checkInNext = false
                    if FoCoHours.isOpen(at: .now) { showCheckIn = true } else { closedAlert = .now }
                }) {
                    HeadingSheet(alreadyHere: showsCheckInByHand ? { checkInNext = true } : nil)
                }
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
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pageHeight = $0 }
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

            FocoPlan(here: here, heading: heading, myId: social.myId, now: now, roomHeight: max(220, pageHeight * 0.38),
                     loaded: social.loadedTogether)
                .animation(settled ? Motion.moment(reduced: reduceMotion) : nil, value: planKey)
                .padding(.top, Space.l)

            if let mine = social.myCheckin {
                MyCheckinCard(checkin: mine).padding(.top, Space.l)
            } else if let mine = social.myHeading {
                MyHeadingCard(checkin: mine).padding(.top, Space.l)
            }

            if social.isLocalDemo && !DemoBanner.hidden {
                DemoBanner().padding(.top, Space.xl)
            }
        }
    }

    private var friendsButton: some View {
        FriendsButton(requests: social.incoming.count) { showFriends = true }
    }

    /// The one thing to do, low on the screen where a thumb reaches it: one chunky button that sinks when you press it.
    /// Once you're on your way it's a small Change time.
    @ViewBuilder private var actionButton: some View {
        if noFriends {
            Button("Find friends") { showFriends = true }.buttonStyle(.chunkyAction)
        } else if social.myHeading != nil {
            Button("Change time") { showHeading = true }.buttonStyle(.secondaryAction)
        } else {
            Button { showHeading = true } label: {
                Label("I'm heading over", systemImage: "figure.walk")
            }
            .buttonStyle(.chunkyAction)
        }
    }

    private var actionBar: some View {
        actionButton
        .padding(.horizontal, Space.page)
        .padding(.top, Space.m)
        // Clear of the bottom bar, which floats over the page.
        .padding(.bottom, bar.visible ? bar.clearance + 10 : Space.m)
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

    /// Everyone in the room, you first.
    private var here: [Checkin] { (social.myCheckin.map { [$0] } ?? []) + social.friendsHere }
    private var heading: [Checkin] { (social.myHeading.map { [$0] } ?? []) + social.friendsHeading }

    /// Changes whenever someone arrives, leaves, or moves, so the pins move with a spring.
    private var planKey: String {
        (here + heading).map { "\($0.id):\($0.spot ?? "-"):\($0.isHeading)" }.joined(separator: ",")
    }

    /// The screen's one big line ("2 friends at Foco"). Who's on the way is at the door, so no line under it, except
    /// before you have friends.
    private func headline(now: Date) -> (title: String, detail: String?) {
        guard social.loadedTogether else { return ("2 friends at Foco", nil) }
        if noFriends { return ("Add your friends", "See when they're at Foco, and they'll see you.") }
        return (Self.title(friendsHere: social.friendsHere.count, imHere: social.myCheckin != nil, friends: social.friends.count), nil)
    }

    /// A rare one: when every friend you have (at least three) is inside, "Everyone's at Foco".
    static func title(friendsHere count: Int, imHere: Bool, friends: Int = 0) -> String {
        if count >= 3 && count == friends { return "Everyone's at Foco" }
        return switch count {
        case 0: imHere ? "You're at Foco" : "No friends here yet"
        case 1: "1 friend at Foco"
        default: "\(count) friends at Foco"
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

/// "Dinner · until 8:30 PM" with a marigold dot while a meal is on ("Dinner · ends in 12 min" in its last half hour,
/// as on the menu); "Closed · Breakfast at 7:30 AM" otherwise.
struct MealStatus: View {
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

    func text(_ serving: (meal: Meal, ends: Date)?) -> String {
        guard let serving else { return "Closed · \(FoCoHours.nextOpening(after: now).replacingOccurrences(of: " at ", with: " "))" }
        let left = Int((serving.ends.timeIntervalSince(now) / 60).rounded(.up))
        if left <= 30 { return "\(serving.meal.title) · ends in \(left) min" }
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
/// from the light side, so most people would have no side. (A side someone picks shows in their bubble.) When someone
/// arrives their pin slides in from the door; yours drops into the room when you check in.
struct FocoPlan: View {
    let here: [Checkin]
    let heading: [Checkin]
    let myId: UUID?
    let now: Date
    /// The room's least height; it grows past it when there are more pins than fit.
    let roomHeight: CGFloat
    /// Once who's here has loaded: until then an empty room says nothing.
    let loaded: Bool
    @Namespace private var pins
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.m) {
                Text("Here now").smallCaps().foregroundStyle(Color.inkSoft).accessibilityAddTraits(.isHeader)
                FlowLayout(spacing: Space.m) {
                    ForEach(here) { pin($0) }
                }
            }
            .padding(Space.l)
            .frame(maxWidth: .infinity, minHeight: roomHeight, alignment: .topLeading)
            // An empty room says so quietly, instead of being an empty box.
            .overlay {
                if loaded && here.isEmpty {
                    Text(Self.emptyRoom(at: now))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.inkSoft)
                        .transition(.opacity)
                }
            }
            .background(Color.room, in: .rect(cornerRadius: Radius.room, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.room, style: .continuous).strokeBorder(Color.roomEdge, lineWidth: 2))
            door
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// The door at the bottom, and whoever's heading over waiting at it.
    private var door: some View {
        VStack(spacing: Space.s) {
            Capsule().fill(Color.roomEdge).frame(width: 56, height: 4).accessibilityHidden(true)
            if !heading.isEmpty {
                Text("On their way").smallCaps().foregroundStyle(Color.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                FlowLayout(spacing: Space.s) {
                    ForEach(heading) { checkin in
                        let mine = checkin.user.id == myId
                        HStack(spacing: Space.s) {
                            Avatar(person: checkin.user, size: 32)
                                .matchedGeometryEffect(id: checkin.user.id, in: pins)
                            Text("\(mine ? "You" : checkin.user.firstName) · \(minutes(checkin))")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.ink)
                                .fixedSize()
                        }
                        .padding(.leading, 6)
                        .padding(.trailing, Space.m)
                        .frame(minHeight: 44)
                        .background(Color.surface, in: .capsule)
                        .overlay(Capsule().strokeBorder(mine ? Color.dartmouthGreen : Color.roomEdge, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                        .modifier(PersonTap(checkin: checkin, mine: mine, now: now))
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
            Avatar(person: checkin.user, size: 54)
                .padding(3)
                .background(Circle().fill(mine ? Color.dartmouthDeep : Color.white))
                .shadow(color: .black.opacity(0.22), radius: 3, y: 2)
                .matchedGeometryEffect(id: checkin.user.id, in: pins)
            // The pin's point, like the logo's.
            Image(systemName: "arrowtriangle.down.fill")
                .font(.system(size: 11))
                .foregroundStyle(mine ? Color.dartmouthDeep : Color.white)
                .offset(y: -3)
            Text(mine ? "You" : checkin.user.firstName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.ink)
                .fixedSize()
        }
        .frame(minWidth: 64)
        .modifier(PersonTap(checkin: checkin, mine: mine, now: now))
        .transition(reduceMotion ? .opacity : mine ? .pinDrop : .scale(scale: 0.6).combined(with: .opacity))
    }

    /// What the room says with no one in it: "Quiet in here" while Foco's open, "Closed till breakfast" or
    /// "Closed till Late Night" when it isn't.
    static func emptyRoom(at now: Date) -> String {
        guard !FoCoHours.isOpen(at: now) else { return "Quiet in here" }
        return FoCoHours.nextOpening(after: now).hasPrefix("Late Night") ? "Closed till Late Night" : "Closed till breakfast"
    }

    private func minutes(_ checkin: Checkin) -> String {
        guard let eta = checkin.eta else { return "soon" }
        let mins = Int(eta.timeIntervalSince(now) / 60)
        return mins <= 1 ? "any minute" : "\(mins) min"
    }
}

/// Tapping someone in the plan. A friend opens a small bubble (`FriendBubble`); tapping them again in it opens their
/// page. You open your own page. VoiceOver reads each pin as a button with the bubble's line.
private struct PersonTap: ViewModifier {
    let checkin: Checkin
    let mine: Bool
    let now: Date
    @State private var bubble = false
    @State private var page = false
    /// Their page waits for the bubble to finish closing: two presentations at once and the second is dropped.
    @State private var pageNext = false

    func body(content: Content) -> some View {
        content
            .contentShape(.rect)
            .onTapGesture { if mine { page = true } else { bubble = true } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(mine ? "You, \(FriendBubble.detail(checkin, now: now))" : "\(checkin.user.firstName), \(FriendBubble.detail(checkin, now: now))")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: Text("Open profile")) { page = true }
            .popover(isPresented: $bubble) {
                FriendBubble(checkin: checkin, now: now,
                             openPage: { pageNext = true; bubble = false },
                             close: { bubble = false })
                    .presentationCompactAdaptation(.popover)
                    .presentationBackground(Color.surface)
            }
            .onChange(of: bubble) { _, open in
                guard !open, pageNext else { return }
                pageNext = false
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    page = true
                }
            }
            .sheet(isPresented: $page) { PersonProfileView(person: checkin.user) }
    }
}

/// A friend's bubble: their photo and name (tap for their page), how long they've been here and where they sit (or
/// when they'll get here), and I'm coming while you're neither here nor on your way.
struct FriendBubble: View {
    @Environment(SocialStore.self) private var social
    let checkin: Checkin
    let now: Date
    let openPage: () -> Void
    let close: () -> Void

    private var canJoin: Bool { social.myCheckin == nil && social.myHeading == nil }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Button(action: openPage) {
                HStack(spacing: Space.m) {
                    Avatar(person: checkin.user, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text(checkin.user.displayName).font(.headline).foregroundStyle(Color.ink).lineLimit(2)
                            Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Color.inkSoft)
                        }
                        Text(Self.detail(checkin, now: now)).font(.subheadline).foregroundStyle(Color.inkSoft)
                        if checkin.joining == social.myId {
                            Text("Joining you").font(.caption.weight(.semibold)).foregroundStyle(Color.dartmouthGreen)
                        }
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(checkin.user.displayName), \(Self.detail(checkin, now: now))")
            .accessibilityHint("Opens their page")

            if canJoin {
                Button {
                    close()
                    Task { await social.join(checkin) }
                } label: {
                    Text("I'm coming").frame(maxWidth: .infinity)
                }
                .buttonStyle(.primaryCompact)
                .accessibilityHint(checkin.isHeading ? "Tells \(checkin.user.firstName) you're going at the same time"
                                                      : "Tells \(checkin.user.firstName) you'll be there in about 10 minutes")
            }
        }
        .padding(Space.l)
        .frame(width: 290)
    }

    /// Under their name: "Got here 25 min ago · Dark side" (not "Here for 25 min", which read like time left), or
    /// "Arriving in 14 min" for someone on the way.
    static func detail(_ checkin: Checkin, now: Date) -> String {
        var parts: [String] = []
        if let eta = checkin.eta {
            let mins = Int(eta.timeIntervalSince(now) / 60)
            parts.append(mins <= 1 ? "Arriving any minute" : "Arriving in \(mins) min")
        } else {
            parts.append(hereFor(since: checkin.startedAt, now: now))
        }
        if let spot = checkin.spot { parts.append(spot) }
        return parts.joined(separator: " · ")
    }

    static func hereFor(since start: Date, now: Date) -> String {
        let mins = max(0, Int(now.timeIntervalSince(start) / 60))
        if mins < 1 { return "Just got here" }
        if mins < 60 { return "Got here \(mins) min ago" }
        let hours = mins / 60, rest = mins % 60
        return rest == 0 ? "Got here \(hours) hr ago" : "Got here \(hours) hr \(rest) min ago"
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
                // Its own line, so it starts with a capital: "In 9 min · Dark side".
                let line = arrivalText(checkin) + (checkin.audience == .close ? " · close friends" : "")
                Text(line.prefix(1).uppercased() + line.dropFirst())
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
