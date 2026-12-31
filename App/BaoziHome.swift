import PondKit
import SwiftUI

// 包子音乐全新主界面：奶油底 + 大封面 + 播放控制，替换原来的卵石鱼池主屏。
// 搜索 / 今天 / 我的 / 设置等原功能仍走 MusicPanel（已改奶油风）（sheet 打开，见 BaoziPanelHost）。

enum BaoziTheme {
    static let cream = Color(red: 1.0, green: 0.95, blue: 0.87)
    static let creamDeep = Color(red: 1.0, green: 0.89, blue: 0.75)
    static let pink = Color(red: 1.0, green: 0.56, blue: 0.42)
    static let pinkSoft = Color(red: 1.0, green: 0.78, blue: 0.68)
    static let brown = Color(red: 0.32, green: 0.19, blue: 0.12)
    static let brownSoft = Color(red: 0.55, green: 0.40, blue: 0.30)
    static let panelBG = Color(red: 1.0, green: 0.95, blue: 0.87)
}

struct BaoziRoot: View {
    @StateObject private var player = SongPlayer.shared
    @ObservedObject private var songMenu = SongMenuCenter.shared
    @ObservedObject private var relogin = ReloginNav.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var panelShown = false
    @State private var scrub: Double?

    var body: some View {
        ZStack {
            LinearGradient(colors: [BaoziTheme.cream, BaoziTheme.creamDeep],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            // 蒸笼粉色圆点装饰
            Circle().fill(BaoziTheme.pinkSoft.opacity(0.35))
                .frame(width: 260, height: 260).offset(x: 150, y: -330)
            Circle().fill(BaoziTheme.pinkSoft.opacity(0.25))
                .frame(width: 180, height: 180).offset(x: -160, y: 300)

            VStack(spacing: 0) {
                header
                Spacer(minLength: 8)
                coverCard
                titleBlock
                lyricLine
                progressBlock
                controls
                Spacer(minLength: 8)
                bottomEntries
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 10)
        }
        .foregroundStyle(BaoziTheme.brown)
        .sheet(isPresented: $panelShown) {
            BaoziPanelHost(player: player, close: { panelShown = false })
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .modifier(CoreScene(player: player))
        .overlay(alignment: .top) { PlayFailBannerView() }
        .modifier(SettingsFeedbackHost())
        .modifier(YinDuoServicesHost())
        .onAppear {
            CoreSlots.debugAutoplay(player)
            CacheLimit.startMonitoring()
            UIApplication.shared.isIdleTimerDisabled = SleepClock.keepScreenAwake(foreground: true)
            player.startFusionIfIdle()
        }
        .onChange(of: scenePhase) { _, ph in
            if ph == .active || ph == .background {
                UIApplication.shared.isIdleTimerDisabled = SleepClock.keepScreenAwake(foreground: ph == .active)
            }
            if ph == .active { player.onScreen = true }
            if ph == .background { player.onScreen = false }
        }
        // 原面板内部的跳转信号：菜单去歌手页 / 待播清单 / 评论 / 重新登录，都把面板打开接住
        .onChange(of: songMenu.routeToken) { _, _ in panelShown = true }
        .onChange(of: songMenu.queueOpen) { _, open in if open { panelShown = true } }
        .onChange(of: songMenu.commentsOpen) { _, open in if open { panelShown = true } }
        .onChange(of: relogin.openToken) { _, _ in
            UserDefaults.standard.set(PanelTab.mine.rawValue, forKey: "panelTab")
            panelShown = true
        }
    }

    private func openPanel(_ tab: PanelTab) {
        UserDefaults.standard.set(tab.rawValue, forKey: "panelTab")
        panelShown = true
    }

    // MARK: 顶部品牌条

    private var header: some View {
        HStack(spacing: 12) {
            Image("BaoziAvatar")
                .resizable().scaledToFill()
                .frame(width: 52, height: 52)
                .clipShape(Circle())
                .overlay(Circle().stroke(.white, lineWidth: 2.5))
                .shadow(color: BaoziTheme.pink.opacity(0.35), radius: 6, y: 3)
            VStack(alignment: .leading, spacing: 2) {
                Text("包子音乐").font(.system(size: 22, weight: .heavy))
                Text("今天想听什么？").font(.system(size: 13)).foregroundStyle(BaoziTheme.brownSoft)
            }
            Spacer()
            Button { openPanel(.search) } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.75), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("搜索")
        }
    }

    // MARK: 大封面

    private var coverCard: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: 36, style: .continuous)
                    .fill(.white.opacity(0.55))
                if let url = player.cover ?? player.current?.coverURL {
                    AsyncImage(url: url) { img in
                        img.resizable().scaledToFill()
                    } placeholder: {
                        Image("BaoziAvatar").resizable().scaledToFill().opacity(0.85)
                    }
                } else {
                    Image("BaoziAvatar").resizable().scaledToFill()
                }
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 36, style: .continuous)
                .stroke(.white.opacity(0.8), lineWidth: 2))
            .shadow(color: BaoziTheme.brown.opacity(0.22), radius: 22, y: 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 360, maxHeight: 340)
    }

    // MARK: 歌名 / 歌手 / 歌词

    private var titleBlock: some View {
        VStack(spacing: 4) {
            Text(player.current?.title ?? (player.title.isEmpty ? "包子音乐" : player.title))
                .font(.system(size: 24, weight: .bold))
                .lineLimit(1)
            Text(player.current?.artist ?? (player.artist.isEmpty ? "点下面「今天」选首歌吧" : player.artist))
                .font(.system(size: 15))
                .foregroundStyle(BaoziTheme.brownSoft)
                .lineLimit(1)
        }
        .padding(.top, 18)
    }

    private var lyricLine: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            let t = player.currentTime
            let line = player.lines.last { $0.start <= t }?.text ?? ""
            Text(statusText ?? (line.isEmpty ? " " : line))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(BaoziTheme.pink)
                .lineLimit(1)
                .frame(height: 22)
                .padding(.top, 6)
        }
    }

    private var statusText: String? {
        if let e = player.errorText { return e }
        if let l = player.loadingText { return l }
        return nil
    }

    // MARK: 进度

    private var progressBlock: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            let dur = max(player.duration, 1)
            let value = scrub ?? min(player.currentTime, dur)
            VStack(spacing: 2) {
                Slider(value: Binding(get: { value },
                                      set: { scrub = $0 }),
                       in: 0...dur) { editing in
                    if !editing, let s = scrub {
                        player.seek(s)
                        scrub = nil
                    }
                }
                .tint(BaoziTheme.pink)
                HStack {
                    Text(Scrubber.clock(value))
                    Spacer()
                    Text(Scrubber.clock(dur))
                }
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(BaoziTheme.brownSoft)
            }
        }
        .padding(.top, 10)
    }

    // MARK: 播放控制

    private var controls: some View {
        HStack(spacing: 0) {
            Button { cyclePlayMode() } label: {
                Image(systemName: player.playMode.icon)
                    .font(.system(size: 19, weight: .semibold))
                    .frame(width: 48, height: 48)
            }
            .accessibilityLabel(player.playMode.title)
            Spacer()
            Button { player.previousSong() } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 30, weight: .bold))
                    .frame(width: 56, height: 56)
            }
            .accessibilityLabel("上一首")
            Spacer()
            Button { player.toggle() } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 76, height: 76)
                    .background(BaoziTheme.pink, in: Circle())
                    .shadow(color: BaoziTheme.pink.opacity(0.45), radius: 12, y: 6)
            }
            .accessibilityLabel(player.isPlaying ? "暂停" : "播放")
            Spacer()
            Button { player.nextSong() } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 30, weight: .bold))
                    .frame(width: 56, height: 56)
            }
            .accessibilityLabel("下一首")
            Spacer()
            Button { player.toggleLike() } label: {
                Image(systemName: player.liked ? "heart.fill" : "heart")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(player.liked ? BaoziTheme.pink : BaoziTheme.brown)
                    .frame(width: 48, height: 48)
            }
            .accessibilityLabel(player.liked ? "取消收藏" : "收藏")
        }
        .buttonStyle(.plain)
        .padding(.top, 8)
    }

    private func cyclePlayMode() {
        switch player.playMode {
        case .order: player.setPlayMode(.shuffle)
        case .shuffle: player.setPlayMode(.repeatOne)
        case .repeatOne: player.setPlayMode(.order)
        }
    }

    // MARK: 底部入口（打开原面板）

    private var bottomEntries: some View {
        HStack(spacing: 0) {
            entry("今天", "sun.max.fill", .today)
            entry("搜索", "magnifyingglass", .search)
            entry("我的", "person.fill", .mine)
            entry("设置", "gearshape.fill", .settings)
        }
        .padding(.vertical, 10)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: BaoziTheme.brown.opacity(0.10), radius: 12, y: 4)
    }

    private func entry(_ title: String, _ icon: String, _ tab: PanelTab) -> some View {
        Button { openPanel(tab) } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 21, weight: .semibold))
                Text(title).font(.system(size: 12, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 原面板宿主（MusicPanel + 推进页 / 评论 / 待播清单 / 设置分类）

struct BaoziPanelHost: View {
    @ObservedObject var player: SongPlayer
    let close: () -> Void
    @ObservedObject private var explore = CorePushNav.shared
    @ObservedObject private var songMenu = SongMenuCenter.shared
    @ObservedObject private var settingsNav = SettingsNav.shared
    @State private var paletteOpen = false
    @State private var commentsPage = false
    @State private var queueEditing = false
    // 外观表单（PondPickerForm）需要的绑定，沿用原根视图的存储键
    @State private var pondController = PondController(theme: "pebbles")
    @AppStorage("lyricFont") private var lyricFont = AppFonts.brush
    @AppStorage("lyricMode2") private var lyricMode: LyricMode = .lid
    @AppStorage("lyricBacking") private var backing: LyricBacking = .mist
    @AppStorage("lyricTemplate") private var lyricTemplate = "karaoke"

    var body: some View {
        ZStack {
            LinearGradient(colors: [BaoziTheme.cream, BaoziTheme.creamDeep], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            content
        }
        .foregroundStyle(BaoziTheme.brown)
        .environment(\.insideGlass, true)
        .onChange(of: songMenu.commentsOpen) { _, open in
            if open { commentsPage = true; songMenu.commentsOpen = false }
        }
        .onAppear {
            if songMenu.commentsOpen { commentsPage = true; songMenu.commentsOpen = false }
        }
    }

    @ViewBuilder private var content: some View {
        if commentsPage, let song = player.current {
            CoreSlots.commentsPage(song: song, total: player.info?.commentCount ?? 0,
                                   back: { commentsPage = false })
                .id(song.id)
        } else if songMenu.queueOpen {
            queuePage
        } else if paletteOpen {
            appearancePage
        } else if let route = explore.stack.last {
            CoreSlots.pushPage(player: player, route: route,
                               played: { close() }, back: { explore.pop() })
        } else {
            VStack(spacing: 0) {
                HStack {
                    Text("包子音乐").font(.system(size: 17, weight: .bold))
                    Spacer()
                    Button { close() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(BaoziTheme.brown.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭")
                }
                .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 4)
                MusicPanel(player: player, onClose: close, onPalette: { paletteOpen = true })
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var appearancePage: some View {
        VStack(spacing: 0) {
            backHeader(settingsNav.category?.title ?? "外观设置") { paletteOpen = false }
            Group {
                if settingsNav.category == .downloads {
                    ScrollView {
                        CoreSlots.downloadsPage(player: player, played: { close() })
                            .padding(.horizontal, 16).padding(.bottom, 12)
                    }
                    .scrollIndicators(.hidden)
                } else if settingsNav.category == .storage {
                    StorageSettingsPage()
                } else if settingsNav.category == .notices {
                    SettingsNoticesPage()
                } else if settingsNav.category == .about {
                    SettingsAboutPage()
                } else {
                    PondPickerForm(controller: pondController, lyricFont: $lyricFont,
                                   lyricMode: $lyricMode, backing: $backing,
                                   lyricTemplate: $lyricTemplate, embedded: true, player: player)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var queuePage: some View {
        VStack(spacing: 0) {
            backHeader("待播清单") { songMenu.queueOpen = false }
            CoreSlots.queuePage(player: player, editing: $queueEditing)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func backHeader(_ title: String, back: @escaping () -> Void) -> some View {
        HStack(spacing: 0) {
            Button(action: back) {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold))
                    Text(title).font(.system(size: 17, weight: .bold))
                }
                .frame(height: 44).padding(.trailing, 24).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Spacer()
        }
        .padding(.horizontal, 20).padding(.top, 10)
    }
}
