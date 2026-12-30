import Foundation
import Observation
import UIKit
import UserNotifications

@MainActor @Observable
final class SocialStore {
    static let shared = SocialStore()

    /// `loading` is signed in but waiting for your profile. It only happens the first time on a phone:
    /// after that your profile is saved, so the app opens straight to it, even offline.
    enum Phase { case signedOut, loading, needsProfile, ready }

    let client = SupabaseClient()
    private(set) var phase: Phase = .signedOut
    /// Loading your profile failed (usually no connection), so the screen offers Try again.
    private(set) var loadFailed = false
    private(set) var me: Person? {
        didSet {
            saveMe()
            if me?.photoPath != oldValue?.photoPath { preloadMyPhoto() }
        }
    }
    private(set) var together = Together()
    private(set) var people: [Person] = []
    private(set) var blocked: [Person] = []
    private(set) var loadedTogether = false
    /// Loading Together failed with nothing saved to show, so its screens offer Try again instead of spinning.
    private(set) var togetherFailed = false
    private(set) var loadedPeople = false
    /// Friends whose bell you turned off: their going to Foco, or being there, doesn't notify you (migration 022).
    private(set) var alertsOff: Set<UUID> = []
    /// The bells loaded from the server. Until then (or before the server has them) they don't show.
    private(set) var bellsLoaded = false
    /// The last request couldn't reach the server. Screens say so instead of spinning.
    private(set) var isOffline = false
    /// Just made a profile: signing up ends on "Add your friends", since seeing friends at Foco is the point.
    var showWelcome = false
    /// This phone's push token, once iOS hands it over.
    private var deviceToken: String? = UserDefaults.standard.string(forKey: "deviceToken")
    var errorMessage: String?

    /// A short note at the bottom of the screen, like "Blocked Maya."
    struct Toast: Identifiable {
        let id = UUID()
        let message: String
    }
    /// Several tabs can show the toast at once, so it times out here rather than in a view, where a hidden tab
    /// tearing down its copy would cut it short for the screen you're looking at.
    var toast: Toast? {
        didSet {
            guard let toast, toast.id != oldValue?.id else { return }
            UIAccessibility.post(notification: .announcement, argument: toast.message)
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(4))
                if self?.toast?.id == toast.id { self?.toast = nil }
            }
        }
    }

    var isLocalDemo: Bool { SocialConfig.isLocalDemo }
    var myId: UUID? { client.session?.userId }
    var email: String? { client.session?.email }

    private static let meKey = "me.v1"
    /// Who's at Foco and heading over, saved so the Together tab opens with them even without a connection.
    private static var togetherCache: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("together.v1.json")
    }

    private init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-resetForUITests") {
            UserDefaults.standard.removeObject(forKey: Self.meKey)
        }
        #endif
        guard let session = client.session else { return }
        if let data = UserDefaults.standard.data(forKey: Self.meKey),
           let saved = try? JSONDecoder().decode(Person.self, from: data), saved.id == session.userId {
            me = saved
            phase = .ready
            loadSavedTogether()
            preloadMyPhoto()
        } else {
            phase = .loading
        }
    }

    private func loadSavedTogether() {
        guard let data = try? Data(contentsOf: Self.togetherCache),
              var saved = try? JSONDecoder().decode(Together.self, from: data) else { return }
        // Nothing stale: check-ins that have run out are dropped.
        saved.checkins.removeAll { $0.expiresAt <= .now }
        together = saved
        loadedTogether = true
    }

    private func saveTogether() {
        guard let data = try? JSONEncoder().encode(together) else { return }
        try? data.write(to: Self.togetherCache, options: .atomic)
    }

    /// Your photo, ready before you open Me or your page, so they show it at once instead of your initials first.
    private func preloadMyPhoto() {
        guard let path = me?.photoPath else { return }
        let url = photoURL(path: path)
        Task { _ = await ImageCache.shared.load(url, maxPixels: Avatar.pixels(for: 124)) }
    }

    private func saveMe() {
        if let me, let data = try? JSONEncoder().encode(me) {
            UserDefaults.standard.set(data, forKey: Self.meKey)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.meKey)
        }
    }

    // MARK: Derived

    var friends: [Person] { people.filter { $0.relation == "friend" } }
    var incoming: [Person] { people.filter { $0.relation == "incoming" } }
    var outgoing: [Person] { people.filter { $0.relation == "outgoing" } }

    /// Friend requests waiting for you: the number on Together's tab.
    var togetherBadge: Int { incoming.count }

    private var myRow: Checkin? { together.checkins.first { $0.user.id == myId } }
    var myCheckin: Checkin? { myRow.flatMap { $0.isHeading ? nil : $0 } }
    var myHeading: Checkin? { myRow.flatMap { $0.isHeading ? $0 : nil } }
    var friendsHere: [Checkin] { together.checkins.filter { $0.user.id != myId && !$0.isHeading } }
    var friendsHeading: [Checkin] {
        together.checkins.filter { $0.user.id != myId && $0.isHeading }.sorted { ($0.eta ?? .now) < ($1.eta ?? .now) }
    }

    // MARK: Session

    private var bootstrapping: Task<Void, Never>?
    private var lastFullRefresh = Date.distantPast

    /// Loads your profile and everything else. Launch and coming back to the app can both ask at once; that's one request.
    func bootstrap() async {
        if let bootstrapping { return await bootstrapping.value }
        let task = Task { await loadProfile() }
        bootstrapping = task
        await task.value
        bootstrapping = nil
    }

    private func loadProfile() async {
        guard let id = myId else { phase = .signedOut; return }
        if me == nil { phase = .loading }
        loadFailed = false
        do {
            let rows: [Person] = try await client.select("profiles", ["id": "eq.\(id.uuidString)", "select": "id,name,emoji,photo_path,class_year"])
            if let mine = rows.first {
                me = mine
                phase = .ready
                noteUse(.open)
                await registerDevice()
                await refreshAll()
                await turnOffPlanAndGroupNotifications()
            } else {
                me = nil
                phase = .needsProfile
            }
        } catch APIError.notSignedIn {
            reset()
        } catch {
            // Usually no connection. With a saved profile the app keeps working from what it has.
            loadFailed = true
            if case APIError.offline = error { isOffline = true }
        }
    }

    /// When the app comes back to the foreground. Who's at Foco always; friends if it's been a few minutes.
    func resume() async {
        switch phase {
        case .loading: await bootstrap()
        case .ready:
            noteUse(.open)
            if Date.now.timeIntervalSince(lastFullRefresh) > 5 * 60 {
                await refreshAll()
            } else {
                await refreshTogether()
            }
        default: break
        }
    }

    func sendCode(to email: String) async -> Bool {
        await run { try await client.sendCode(to: email) }
    }

    func verify(email: String, code: String) async -> Bool {
        let ok = await run { try await client.verify(email: email, code: code) }
        if ok { await bootstrap() }
        return ok
    }

    /// The App Review account signs in with a password, since it can't get the emailed code.
    func signIn(email: String, password: String) async -> Bool {
        let ok = await run { try await client.signIn(email: email, password: password) }
        if ok { await bootstrap() }
        return ok
    }

    enum PhotoChange { case keep, set(UIImage), remove }

    func createProfile(name: String, classYear: Int?, photo: UIImage? = nil) async -> Bool {
        guard let id = myId, let email else { return false }
        var values: [String: Any] = ["name": name]
        if let classYear { values["class_year"] = classYear }
        let ok = await run {
            do {
                try await client.insert("profiles", values.merging(["id": id.uuidString, "email": email]) { a, _ in a })
            } catch let error as APIError where error.status == 409 {
                // Made on an earlier try (say the photo upload failed), so update it instead.
                try await client.update("profiles", where: ["id": "eq.\(id.uuidString)"], values)
            }
            if let photo { try await savePhoto(.set(photo), for: id) }
        }
        if ok {
            await bootstrap()
            showWelcome = true
        }
        return ok
    }

    @discardableResult
    func updateProfile(name: String, classYear: Int?, photo: PhotoChange = .keep) async -> Bool {
        guard let id = myId else { return false }
        let oldPhoto = me?.photoPath
        let ok = await run {
            try await client.update("profiles", where: ["id": "eq.\(id.uuidString)"],
                                    ["name": name, "class_year": classYear.map { $0 as Any } ?? NSNull()])
            try await savePhoto(photo, for: id)
        }
        guard ok else { return false }
        if case .keep = photo {} else if let oldPhoto { try? await client.deletePhotos([oldPhoto]) }
        await bootstrap()
        return true
    }

    /// A profile photo change: keep it, a new one, or back to initials.
    private func savePhoto(_ change: PhotoChange, for id: UUID) async throws {
        switch change {
        case .keep: return
        case .remove:
            try await client.update("profiles", where: ["id": "eq.\(id.uuidString)"], ["photo_path": NSNull()])
        case .set(let image):
            let path = try await uploadSquarePhoto(image, kind: "avatar")
            try await client.update("profiles", where: ["id": "eq.\(id.uuidString)"], ["photo_path": path])
        }
    }

    /// A square profile photo into your own folder, under a new name each time so nobody sees a cached old one.
    private func uploadSquarePhoto(_ image: UIImage, kind: String) async throws -> String {
        guard let id = myId, let jpeg = image.squareAvatar() else { throw APIError.server("Couldn't use that photo. Try another one.") }
        let path = "\(id.uuidString.lowercased())/\(kind)-\(UUID().uuidString.lowercased()).jpg"
        try await client.upload(jpeg: jpeg, to: path)
        await ImageCache.shared.store(jpeg, for: photoURL(path: path), maxPixels: Avatar.pixels(for: 124))
        return path
    }

    func photoURL(path: String) -> URL { client.publicURL(path) }

    func signOut() {
        // Signed out here at once; this phone stops getting the account's notifications in the background (best effort;
        // the server also forgets dead tokens).
        client.signOut(unregistering: deviceToken)
        reset()
    }

    func deleteAccount() async -> Bool {
        let ok = await run {
            // Photos go first: once the account is gone, nothing can delete them. If they can't be removed (no
            // connection, a storage error), the account stays and the error shows, so the photos never outlive it.
            do {
                let paths = try await client.myPhotoPaths()
                if !paths.isEmpty { try await client.deletePhotos(paths) }
            } catch APIError.offline {
                throw APIError.offline
            } catch {
                throw APIError.server("Couldn't remove your photos, so your account wasn't deleted. Try again in a minute.")
            }
            try await client.rpcVoid("delete_my_account")
        }
        if ok {
            client.signOut()
            reset()
        }
        return ok
    }

    private func reset() {
        FocoWidgetSync.clear()
        phase = .signedOut
        loadFailed = false
        me = nil
        together = Together()
        people = []
        blocked = []
        loadedTogether = false
        togetherFailed = false
        loadedPeople = false
        alertsOff = []
        bellsLoaded = false
        toast = nil
        isOffline = false
        try? FileManager.default.removeItem(at: Self.togetherCache)
        showWelcome = false
        notifySettings = NotifySettings()
        Self.forgetAccountDefaults()
    }

    /// What this phone kept for the signed-in account, forgotten at sign-out so the next person starts fresh
    /// (recent people, reports; "headingSide" from build 18, when heading over remembered your side).
    static func forgetAccountDefaults() {
        for key in ["hiddenPlans", "reportedMessages", "recentPeople", "headingSide"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    // MARK: Loading

    func refreshAll() async {
        lastFullRefresh = .now
        async let a: Void = refreshTogether()
        async let b: Void = refreshPeople()
        async let c: Void = refreshBells()
        _ = await (a, b, c)
    }

    func refreshTogether() async {
        guard phase == .ready else { return }
        let ok = await run(silent: true) {
            together = try await client.rpc("together", ["window_hours": 24 * 8])
            loadedTogether = true
            saveTogether()
        }
        togetherFailed = !ok && !loadedTogether
        // The Home Screen widget shows who's here too.
        if ok { await FocoWidgetSync.update(self) }
    }

    func refreshPeople() async {
        guard phase == .ready else { return }
        await run(silent: true) {
            people = try await client.rpc("my_people")
            loadedPeople = true
        }
    }

    func refreshBells() async {
        guard phase == .ready else { return }
        struct Row: Decodable { let friendId: UUID }
        await run(silent: true) {
            let rows: [Row] = try await client.select("friend_alerts_off", ["select": "friend_id"])
            alertsOff = Set(rows.map(\.friendId))
            bellsLoaded = true
        }
    }

    /// A friend's bell on or off, shown at once; put back if the server says no.
    func setBell(_ on: Bool, for person: Person) async {
        guard let id = myId else { return }
        let before = alertsOff
        if on { alertsOff.remove(person.id) } else { alertsOff.insert(person.id) }
        let ok = await run {
            if on {
                try await client.delete("friend_alerts_off", where: ["user_id": "eq.\(id.uuidString)", "friend_id": "eq.\(person.id.uuidString)"])
            } else {
                try await client.insert("friend_alerts_off", ["user_id": id.uuidString, "friend_id": person.id.uuidString], ignoreDuplicates: true)
            }
        }
        if !ok { alertsOff = before }
    }

    func refreshBlocked() async {
        guard phase == .ready else { return }
        struct Row: Decodable { let profiles: Person }
        await run(silent: true) {
            let rows: [Row] = try await client.select("blocks", [
                "select": "blocked,profiles!blocks_blocked_fkey(id,name,emoji,photo_path,class_year)",
                "order": "created_at.desc",
            ])
            blocked = rows.map(\.profiles)
        }
    }

    // MARK: Eating together

    private func setMyCheckin(_ checkin: Checkin?) {
        together.checkins.removeAll { $0.user.id == myId }
        if let checkin { together.checkins.insert(checkin, at: 0) }
    }

    @discardableResult
    /// Checks you in for all your friends to see (that's the point of the app, so there's no choosing who).
    func checkIn(minutes: Int, auto: Bool = false, joining: UUID? = nil) async -> Bool {
        guard let id = myId else { return false }
        let before = together.checkins
        let expires = Date.now.addingTimeInterval(Double(minutes) * 60)
        let share = ShareWith.friends
        if let me { setMyCheckin(Checkin(user: me, spot: nil, eta: nil, startedAt: .now, expiresAt: expires, audience: share, joining: joining)) }
        let ok = await run(silent: auto) {
            try await client.insert("checkins", [
                "user_id": id.uuidString,
                "spot": NSNull(),
                "eta": NSNull(),
                "started_at": SupabaseClient.isoString(.now),
                "expires_at": SupabaseClient.isoString(expires),
                "audience": share.rawValue,
                "joining": joining.map { $0.uuidString as Any } ?? NSNull(),
                // Saying you're here tells your friends; automatic check-in when you walk in tells nobody (Ethan).
                "notify": !auto,
            ], upsert: true)
        }
        if ok {
            UserDefaults.standard.set(auto, forKey: "autoCheckin.active")
            noteUse(auto ? .autoCheckin : .checkin)
        } else {
            together.checkins = before
        }
        await refreshTogether()
        return ok
    }

    /// I'm coming, on a friend: if they're here, you'll be there in about 10 minutes; if they're on the way, you go at
    /// the same time. They're told you're joining them.
    func join(_ checkin: Checkin) async {
        let at = checkin.eta.map { max($0, .now.addingTimeInterval(60)) } ?? .now.addingTimeInterval(10 * 60)
        await headOver(at: at, joining: checkin.user.id)
    }

    /// "I'll be at Foco around 6:30": friends see it until 20 minutes after you said you'd arrive.
    /// `notify` is "out loud": friends get a notification. `joining` is the friend you tapped I'm coming for.
    func headOver(at eta: Date, notify: Bool = false, joining: UUID? = nil) async {
        guard let id = myId else { return }
        let before = together.checkins
        let share = ShareWith.friends
        if let me {
            setMyCheckin(Checkin(user: me, spot: nil, eta: eta, startedAt: .now, expiresAt: eta.addingTimeInterval(20 * 60),
                                 audience: share, joining: joining))
        }
        let ok = await run {
            try await client.insert("checkins", [
                "user_id": id.uuidString,
                "spot": NSNull(),
                "eta": SupabaseClient.isoString(eta),
                "started_at": SupabaseClient.isoString(.now),
                "expires_at": SupabaseClient.isoString(eta.addingTimeInterval(20 * 60)),
                "audience": share.rawValue,
                "joining": joining.map { $0.uuidString as Any } ?? NSNull(),
                "notify": notify,
            ], upsert: true)
        }
        if ok {
            UserDefaults.standard.set(false, forKey: "autoCheckin.active")
            noteUse(joining == nil ? .goingSoon : .join)
        } else {
            together.checkins = before
        }
        await refreshTogether()
    }

    func checkOut(manual: Bool = true) async {
        guard let id = myId else { return }
        if manual { PresenceMonitor.shared.userLeft() }
        let before = together.checkins
        setMyCheckin(nil)
        let ok = await run(silent: !manual) { try await client.delete("checkins", where: ["user_id": "eq.\(id.uuidString)"]) }
        if ok { UserDefaults.standard.set(false, forKey: "autoCheckin.active") } else { together.checkins = before }
        await refreshTogether()
    }

    // MARK: Friends

    func search(_ q: String) async -> [Person] {
        var out: [Person] = []
        await run(silent: true) { out = try await client.rpc("search_people", ["q": q]) }
        return out
    }

    /// Shows the new friend status right away; the server catches up.
    private func setRelation(_ person: Person, _ relation: String?) {
        people.removeAll { $0.id == person.id }
        guard let relation else { return }
        var p = person
        p.relation = relation
        people.append(p)
        people.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func addFriend(_ person: Person) async {
        guard let id = myId else { return }
        setRelation(person, "outgoing")
        if await run({ try await client.insert("friendships", ["requester": id.uuidString, "addressee": person.id.uuidString]) }) {
            noteUse(.friend)
        }
        await refreshPeople()
        await refreshTogether()
    }

    func accept(_ person: Person) async {
        guard let id = myId else { return }
        setRelation(person, "friend")
        let ok = await run {
            try await client.update("friendships", where: ["requester": "eq.\(person.id.uuidString)", "addressee": "eq.\(id.uuidString)"], ["status": "accepted"])
        }
        if ok { noteUse(.friend) }
        await refreshPeople()
        await refreshTogether()
    }

    /// Unfriend, turn down a request, or take back one you sent.
    func removeFriend(_ person: Person) async {
        guard let id = myId else { return }
        setRelation(person, nil)
        await run {
            try await client.delete("friendships", where: ["requester": "eq.\(id.uuidString)", "addressee": "eq.\(person.id.uuidString)"])
            try await client.delete("friendships", where: ["requester": "eq.\(person.id.uuidString)", "addressee": "eq.\(id.uuidString)"])
        }
        await refreshPeople()
        await refreshTogether()
    }

    func block(_ person: Person) async {
        guard let id = myId else { return }
        setRelation(person, nil)
        if !blocked.contains(where: { $0.id == person.id }) { blocked.insert(person, at: 0) }
        let ok = await run { try await client.insert("blocks", ["blocker": id.uuidString, "blocked": person.id.uuidString], upsert: true) }
        if ok { toast = Toast(message: "Blocked \(person.firstName).") }
        await refreshPeople()
        await refreshTogether()
    }

    func unblock(_ person: Person) async {
        guard let id = myId else { return }
        blocked.removeAll { $0.id == person.id }
        await run { try await client.delete("blocks", where: ["blocker": "eq.\(id.uuidString)", "blocked": "eq.\(person.id.uuidString)"]) }
        await refreshBlocked()
        await refreshPeople()
        await refreshTogether()
    }

    // MARK: Notifications

    private(set) var notifySettings = NotifySettings()

    func loadNotifySettings() async {
        guard phase == .ready else { return }
        await run(silent: true) {
            let rows: [NotifySettings] = try await client.select("notify_settings", ["select": "going,arrivals,joins,plans,groups,messages"])
            notifySettings = rows.first ?? NotifySettings()
        }
    }

    func save(_ settings: NotifySettings, silent: Bool = false) async {
        guard let id = myId else { return }
        let before = notifySettings
        notifySettings = settings
        let ok = await run(silent: silent) {
            try await client.insert("notify_settings", [
                "user_id": id.uuidString, "going": settings.going.rawValue, "arrivals": settings.arrivals.rawValue,
                "joins": settings.joins, "plans": settings.plans, "groups": settings.groups, "messages": settings.messages,
                "updated_at": SupabaseClient.isoString(.now),
            ], upsert: true)
        }
        if !ok { notifySettings = before }
    }

    /// Plans and groups aren't in the app anymore, but someone on an older version can still invite you, and the
    /// server would tell you about it. Those two notifications are switched off for you, once; nothing is deleted.
    private func turnOffPlanAndGroupNotifications() async {
        await loadNotifySettings()
        guard notifySettings.plans || notifySettings.groups else { return }
        var settings = notifySettings
        settings.plans = false
        settings.groups = false
        await save(settings, silent: true)
    }

    /// iOS gave this phone a push token (it can change); the server needs it to reach you.
    func setDeviceToken(_ token: String) async {
        deviceToken = token
        UserDefaults.standard.set(token, forKey: "deviceToken")
        await registerDevice()
    }

    private func registerDevice() async {
        guard phase == .ready, let token = deviceToken else { return }
        #if DEBUG
        let sandbox = true   // builds installed from Xcode get development push tokens
        #else
        let sandbox = false
        #endif
        await run(silent: true) { try await client.rpcVoid("register_device", ["device_token": token, "use_sandbox": sandbox]) }
    }

    // MARK: What gets used

    /// The things counted, once a day each (migration 011).
    enum Feature: String {
        case open, menu, together, goingSoon = "going_soon", join, checkin, autoCheckin = "auto_checkin"
        case alert, friend
    }

    /// Notes that you used something today: one row per feature per day, with no times, places, or content, so we
    /// can see what students actually use. Does nothing (quietly) offline, or before the server has the table.
    func noteUse(_ feature: Feature) {
        guard phase == .ready, let id = myId else { return }
        let day = Date.now.formatted(Date.ISO8601FormatStyle(timeZone: FoCoCalendar.tz).year().month().day())
        let key = "\(id.uuidString)|\(day)|\(feature.rawValue)"
        let noted = UserDefaults.standard.stringArray(forKey: "usageNoted") ?? []
        guard !noted.contains(key) else { return }
        Task {
            guard (try? await client.insert("usage_days", ["feature": feature.rawValue], ignoreDuplicates: true)) != nil else { return }
            let today = (UserDefaults.standard.stringArray(forKey: "usageNoted") ?? []).filter { $0.contains("|\(day)|") }
            UserDefaults.standard.set(today + [key], forKey: "usageNoted")
        }
    }

    // MARK: Helpers

    @discardableResult
    private func run(silent: Bool = false, _ work: () async throws -> Void) async -> Bool {
        do {
            try await work()
            isOffline = false
            return true
        } catch APIError.notSignedIn {
            reset()
            return false
        } catch {
            if case APIError.offline = error { isOffline = true }
            if !silent { errorMessage = error.localizedDescription }
            return false
        }
    }
}

extension UIImage {
    /// Center-cropped to a 600 px square for profile photos.
    func squareAvatar() -> Data? {
        let side = min(size.width, size.height)
        guard side > 0 else { return nil }
        let target: CGFloat = 600
        let scale = target / side
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let square = UIGraphicsImageRenderer(size: CGSize(width: target, height: target), format: format).image { _ in
            draw(in: CGRect(x: (target - size.width * scale) / 2, y: (target - size.height * scale) / 2,
                            width: size.width * scale, height: size.height * scale))
        }
        return square.jpegData(compressionQuality: 0.8)
    }
}

