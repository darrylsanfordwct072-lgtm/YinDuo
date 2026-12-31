import PondKit
import SwiftUI

// 包子音乐主界面：汽水音乐风格沉浸式布局（只借鉴布局，不用其商标/素材）。
// 全屏封面虚化背景 + 大封面 + 逐行歌词 + 底部控制/导航；内页仍走奶油风 MusicPanel。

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

    private var coverURL: URL? { player.cover ?? player.current?.coverURL }

    var body: some View {
        ZStack {
            backdrop
            VStack(spacing: 0) {
                topBar
                coverCard
                titleBlock
                lyricBlock
                actionRow
                progressBlock
                controls
                bottomNav
            }
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 8)
        }
        .foregroundStyle(.white)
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

    // MARK: 全屏封面虚化背景

    private var backdrop: some View {
        ZStack {
            Color.black
            if let url = coverURL {
                AsyncImage(url: url) { img in
                    img.resizable().scaledToFill()
                } placeholder: { Color.clear }
                .blur(radius: 60)
                .scaleEffect(1.4)
            } else {
                LinearGradient(colors: [Color(red: 0.16, green: 0.10, blue: 0.14),
                                        Color(red: 0.05, green: 0.05, blue: 0.08)],
                               startPoint: .top, endPoint: .bottom)
            }
            LinearGradient(colors: [.black.opacity(0.35), .black.opacity(0.55), .black.opacity(0.85)],
                           startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
        .clipped()
    }

    // MARK: 顶部：包子标识 + 搜索 / 发现

    private var topBar: some View {
        HStack(spacing: 10) {
            Image("BaoziAvatar")
                .resizable().scaledToFill()
                .frame(width: 34, height: 34)
                .clipShape(Circle())
                .overlay(Circle().stroke(.white.opacity(0.7), lineWidth: 1.5))
            Text("包子音乐").font(.system(size: 16, weight: .bold))
            Spacer()
            Button { openPanel(.search) } label: {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .semibold))
                    Text("搜歌曲、歌手").font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.75))
                }
                .padding(.horizontal, 14).frame(height: 36)
                .background(.white.opacity(0.16), in: Capsule())
            }
            .buttonStyle(.plain)
            Button { openPanel(.settings) } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 36, height: 36)
                    .background(.white.opacity(0.16), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("设置")
        }
    }

    // MARK: 大封面

    private var coverCard: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(.white.opacity(0.12))
                if let url = coverURL {
                    AsyncImage(url: url) { img in
                        img.resizable().scaledToFill()
                    } placeholder: {
                        Image("BaoziAvatar").resizable().scaledToFill().opacity(0.9)
                    }
                } else {
                    Image("BaoziAvatar").resizable().scaledToFill()
                }
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: .black.opacity(0.5), radius: 24, y: 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 380, maxHeight: 360)
        .padding(.top, 18)
    }

    // MARK: 歌名 / 歌手

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(player.current?.title ?? (player.title.isEmpty ? "包子音乐" : player.title))
                .font(.system(size: 23, weight: .bold))
                .lineLimit(1)
            Text(player.current?.artist ?? (player.artist.isEmpty ? "点下面「发现」选首歌吧" : player.artist))
                .font(.system(size: 15))
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 20)
    }

    // MARK: 逐行歌词（上一行 / 当前行 / 下一行）

    private var lyricBlock: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            let t = player.currentTime
            let idx = player.lines.lastIndex { $0.start <= t }
            VStack(alignment: .leading, spacing: 5) {
                if let status = statusText {
                    Text(status).font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(BaoziTheme.pinkSoft).lineLimit(1)
                    Text(" ").font(.system(size: 14))
                    Text(" ").font(.system(size: 14))
                } else if let i = idx {
                    Text(i > 0 ? player.lines[i - 1].text : " ")
                        .font(.system(size: 14)).foregroundStyle(.white.opacity(0.45)).lineLimit(1)
                    Text(player.lines[i].text)
                        .font(.system(size: 17, weight: .bold)).lineLimit(1)
                    Text(i + 1 < player.lines.count ? player.lines[i + 1].text : " ")
                        .font(.system(size: 14)).foregroundStyle(.white.opacity(0.45)).lineLimit(1)
                } else {
                    Text(" ").font(.system(size: 14))
                    Text(player.lines.first?.text ?? " ")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white.opacity(0.8)).lineLimit(1)
                    Text(player.lines.dropFirst().first?.text ?? " ")
                        .font(.system(size: 14)).foregroundStyle(.white.opacity(0.45)).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 74, alignment: .topLeading)
        }
        .padding(.top, 14)
    }

    private var statusText: String? {
        if let e = player.errorText { return e }
        if let l = player.loadingText { return l }
        return nil
    }

    // MARK: 收藏 / 评论 / 下载 / 播放方式

    private var actionRow: some View {
        HStack(spacing: 0) {
            action(player.liked ? "heart.fill" : "heart",
                   count: player.info?.likeCount,
                   tint: player.liked ? BaoziTheme.pink : .white) { player.toggleLike() }
            Spacer()
            action("text.bubble", count: player.info?.commentCount, tint: .white) {
                SongMenuCenter.shared.commentsOpen = true
            }
            Spacer()
            action("arrow.down.circle", count: nil, tint: .white) {
                if let song = player.current {
                    SongMenuCenter.shared.download(song.yd, player: player)
                }
            }
            Spacer()
            action(player.playMode.icon, count: nil, tint: .white) { cyclePlayMode() }
        }
        .padding(.top, 6)
    }

    private func action(_ icon: String, count: Int?, tint: Color, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 22, weight: .semibold))
                if let c = count, c > 0 {
                    Text(c >= 10000 ? String(format: "%.1fw", Double(c) / 10000) : "\(c)")
                        .font(.system(size: 13, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
            .foregroundStyle(tint)
            .frame(minWidth: 56, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func cyclePlayMode() {
        switch player.playMode {
        case .order: player.setPlayMode(.shuffle)
        case .shuffle: player.setPlayMode(.repeatOne)
        case .repeatOne: player.setPlayMode(.order)
        }
    }

    // MARK: 进度

    private var progressBlock: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            let dur = max(player.duration, 1)
            let value = scrub ?? min(player.currentTime, dur)
            VStack(spacing: 2) {
                Slider(value: Binding(get: { value }, set: { scrub = $0 }),
                       in: 0...dur) { editing in
                    if !editing, let s = scrub {
                        player.seek(s)
                        scrub = nil
                    }
                }
                .tint(.white)
                HStack {
                    Text(Scrubber.clock(value))
                    Spacer()
                    Text(Scrubber.clock(dur))
                }
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(.white.opacity(0.65))
            }
        }
        .padding(.top, 4)
    }

    // MARK: 播放控制

    private var controls: some View {
        HStack(spacing: 0) {
            Spacer()
            Button { player.previousSong() } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 32, weight: .bold))
                    .frame(width: 64, height: 64)
            }
            .accessibilityLabel("上一首")
            Spacer()
            Button { player.toggle() } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(width: 78, height: 78)
                    .background(.white, in: Circle())
                    .shadow(color: .black.opacity(0.4), radius: 14, y: 6)
            }
            .accessibilityLabel(player.isPlaying ? "暂停" : "播放")
            Spacer()
            Button { player.nextSong() } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 32, weight: .bold))
                    .frame(width: 64, height: 64)
            }
            .accessibilityLabel("下一首")
            Spacer()
        }
        .buttonStyle(.plain)
        .padding(.top, 6)
    }

    // MARK: 底部导航：发现 / 搜索 / 我的

    private var bottomNav: some View {
        HStack(spacing: 0) {
            navItem("发现", "safari.fill", .today)
            navItem("搜索", "magnifyingglass", .search)
            navItem("我的", "person.fill", .mine)
        }
        .padding(.vertical, 8)
        .background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous)
            .stroke(.white.opacity(0.14), lineWidth: 1))
        .padding(.top, 14)
    }

    private func navItem(_ title: String, _ icon: String, _ tab: PanelTab) -> some View {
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
