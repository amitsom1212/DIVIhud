-- HD2-Addon: mods/local/division_hud
-- DIVIhud 2.8.4 (P0 crash hotfix: never pass int player.unit into Stingray Unit.* C APIs + scan_root 3D scan + MITNC-1.0). build.py assembles this file and the waist renderer.
-- ==================== config.lua ====================
--[[ ============================================================
     DivisionHUD · 配置（重写版，键名与代码一一对应）
     ------------------------------------------------------------
     坐标系：screen GUI 原点在左下角、Y 向上
     颜色：stingray.Color(a,r,g,b)，第一个参数是 alpha（已实测确认）
     注意：这版引擎的矩形不支持 alpha 混合，所以"半透明"只能靠抖动/材质实现
     ============================================================ ]]

local CFG = {
    scale       = 0.744,
    draw_hz     = 10,
    debug_log   = false, -- 流式诊断（瞄准、炮台事件、性能等），默认不写盘
    probe_turrets = false,
    renderer    = 'auto',   -- 'auto' = 优先 MDL3.gui（需要图片资源），失败回退 raw；'raw' = 强制旧渲染器
    show_buffs  = false,    -- Hub 0.6 booster/effect 文本行；默认关，避免弹药卡下方出现英文名（如 Vitality）
    boosters    = {          -- 队伍强化资源图标（原生 Network 字段，不经过 Hub）
        enabled = true,
        size    = 28,        -- 图标边长（1920×1080 参考像素）
        gap     = 7,
        x       = 24,
        bottom  = 280,       -- 图标行下沿距屏幕底部的参考像素
    },
    -- 敌人血条：主卡（当前锁定目标）+ 副卡（最近受伤的另一个目标），
    -- 排版/残影/ELIMINATED 的显示逻辑参考 Enemy HP HUD+，配色与描边沿用本 HUD。
    enemy_hp    = {
        enabled = true,
        min_tier = 4,       -- 4=大型，5=巨型；血量达到 heavy_hp 才进入这一档
        heavy_hp = 1000,     -- 重型单位判据：max_health >= 1000（不再看护甲等级）
        force_on_damage = true, -- 玩家造成伤害时强制激活，绕过 min_tier
        only_my_damage = true,  -- 只有本地玩家造成的伤害才进血条池；队友 / 炮台 / SEAF 打的不出条
        mine_window = 3.0,
        struct_window = 15.0,     -- 建筑类：我打过之后保留多久（秒）；0 = 不限      -- 血条只保留"我最近 N 秒内打过"的目标；0 = 不限（只看 only_my_damage）
        anchor_frac = 0.1,        -- 普通单位：锚点在模型高度的百分比（0=脚底，0.1≈贴脚）
        anchor_frac_heavy = 0.4,  -- 重型单位（max 血量 >= heavy_hp 或重型类型）：贴身体下部
        gap = 0,                -- 卡片相对锚点的垂直偏移：0=卡片顶边落在锚点；正=上方，负=下方
        aim_below = 55,         -- 主卡（指哪打哪）再往下挪多少，落在准星横线下面，不挡躯干
        aim_only_one = true,    -- 瞄准时只显示准星最近的那一只；false = 其它被打过的也照样挂头顶条
        overhead_max = 4,       -- 同屏头顶血条上限（不含准星主卡）；觉得挤就调小
        overhead_declutter_x = 40, -- 两张卡锚点横向差小于这个值就算重叠
        overhead_declutter_y = 52, -- 纵向差小于这个值就算重叠
        hit_pct = false,     -- 百分比已合并进敌人卡，不再单独弹准星下方
        hit_pct_hold = 2.0,  -- 百分比停留时间（秒）
        hit_pct_offset = 42, -- 准星下方偏移（参考像素）
        hit_pct_size = 17,   -- 百分比主字号
        height  = 55,        -- 卡片高度（参考像素）
        width   = 240,       -- 卡片宽度（参考像素）
        gap     = 6,         -- 与 HUD 主簇的间距
        hold    = 25,        -- 候选目标最近受伤的有效时间（秒）；A+ 放宽
        range   = 0,         -- 0 = 不限制距离；仍按当前锁定/受伤事件维护目标
        max_dist = 200,      -- 血条只显示玩家周围这个半径（米）内的目标；0 = 不限
        on_screen_only = true, -- 目标不在镜头里（投影出画布）就不显示
        aim_radius_px = 36,  -- 准星判定半径（屏幕像素）：以 HUD 准星锚点为圆心
        aim_angle = 1.5,     -- 准星射线选敌的最大偏角（度）；旧算法兜底用
        aim_margin = 0.05,   -- 准星命中点距离容差比例
        smooth  = 26,        -- 卡片跟随平滑速率（1/秒，越大越跟手；26 ≈ 0.04 秒到九成）
        hp_smooth = 22,      -- 血条填充平滑速率（受击时条是滑下去的，不是直接跳）
        cards   = 1,         -- 只显示当前目标的主卡（副卡已关闭）
        offset  = 10,        -- 卡片下沿距敌人头顶的像素
        opacity = 100,       -- 0..100，整卡淡入淡出上限
        trail_hold  = 0.16,  -- 掉血残影冻结时间（秒）
        trail_decay = 0.8,   -- 残影回落速度（比例/秒）
        dead_hold   = 1.5,   -- 击杀后 ELIMINATED 停留时间（秒）
    },
    -- 网络延迟：屏幕左侧正中。主机显示所有队友 RTT；非主机显示自己到主机的 RTT。
    latency = {
        enabled = true,
        pos = 'safe',    -- 'safe' | 'top_left' | 'mid_left' | 'off'
        x = 18,          -- 1080p 参考像素，左边缘
        y = 0.5,         -- 屏幕高度比例（仅 left-mid 模式使用）
        size = 13,
        gap = 17,
    },
    -- 队友框架改成「官方血条覆盖层」：
    -- 官方左下那栏没有原生开关，只能整块盖掉；官方每行的血条位置是固定的，
    -- 所以这里量的是官方像素坐标，而不是我们自己的排版。
    -- 坐标系：1080p 参考像素，x 从左、bottom 从下往上，最后按屏幕高度缩放。
    squad       = {
        enabled   = false,   -- 默认关，设置里手动开
        ref_h     = 1080,    -- 下面所有尺寸都是这个高度下的参考像素
        ui_scale  = 1.0,     -- 游戏自身「界面缩放」不是默认时在这里补偿
        -- 官方队友栏在「屏幕左下角」：S3/P2/A1 三行，每行图标下面一条细白条。
        -- 下面数字是 2560×1440 截图逐像素量出来、再 ÷1.3333 折回 1080p 的。
        -- 锚定方式是「底部对齐」：你自己那行（P4）固定在下面，队友行按人数往上长。
        bar_x     = 44.3,    -- 血条左边缘
        bar_w     = 136,     -- 血条宽度（按官方 1080p 实测；之前 181 太宽）
        bar_h     = 4.5,     -- 血条厚度
        pitch     = 51,      -- 相邻两行血条的间距
        bottom    = 150,     -- 玩家自身那行（P4）的血条上沿距屏幕底；最低队友自动再加一行 pitch
        offset_y  = 0,       -- 队友框整体垂直细调（参考像素，正值向上）；默认 0 已按“玩家行 + pitch”对齐
        icon      = 16,      -- 强化资源图标边长（缩小，避免挡麦克风）
        icon_x    = 28,      -- 图标左边缘：贴在名字框左上角外侧
        icon_lift = 0,       -- 图标顶部微调（0 = 贴框顶）
        cover     = 2,       -- 黑底比血条外扩多少（盖官方条用）
        hp_up     = 0.58,    -- 回血速度（每秒比例，与主血条一致）
        hp_down   = 999,     -- 保留项：代码里掉血已改成瞬时跟随官方
        trail     = true,    -- 刚掉的那一截用暗红慢慢退
        trail_hold = 0.16,   -- 残影冻结时间（秒），与玩家/敌人血条同一套节奏
        bar_color = { 74, 158, 235 },   -- 全境封锁蓝（旧队友框架那支蓝）
        bar_bg    = { 14, 30, 44 },     -- 空槽深蓝底
        trail_col = { 40, 92, 150 },    -- 刚掉的那截：同色系压暗
        trail_hz  = 0.8,     -- 残影每秒回退多少（0.8 = 与敌人卡一致）
        require_health = true, -- 只画「游戏里确实有血条」的队友（没落地的官方不画）
        debug_log = false,     -- 需要同时开启 CFG.debug_log 才记录队友数据
        segs      = 0,       -- 0/1 = 一整根（官方就是一整根）
        seg_gap   = 3,
        low_at    = 0.35,
    },
    immersive = true,
    signal_loss = true,
    edge_strength = 0.65,
    cue_volume = 30,
    ui_lang = --[[default_ui_lang]] 'bi', -- 'en' | 'bi' | 'zh'
    voice_mode = 'td2',     -- 'off' | 'sfx' | 'td2'
    voice_volume = 40,
    manny_easter = true,
    manny_chatter = 'normal',   -- 'low' | 'normal' | 'high'
    radio_ext = true,
    easter_banter = true,
    easter_freq = 'low',        -- 'low' | 'medium' | 'high'
    jammer_alert = true,
    comms_subtitles = true,
    hitmarker = true,
    hitmarker_anchor = 'fixed', -- 'fixed' (screen center) | 'reticle' (follow dynamic crosshair)
    pulse_3d_strength = 4.8,
    pulse_waves = 3,
    pulse_3d_rings = true,
    holo_pillars = true,
    rangefinder = true,
    ground_compass = true,
    perf_preset = 'balanced', -- 'balanced' (default full refresh) | 'low' (High FPS: 30Hz decor, fewer scan3d fx)
    warn_badge = true,
    stim_blue_dur = 4.0,
    landmarks = true,
    landmark_range = 38,
    reduce_motion = false,
    double_time = false,
    anchor_assist = false,
    waist_motion = true,
    waist_strength = 1.0,
    follow_mode = 'world',  -- 'world' | 'screen' | 'locked'
    m3_layer    = 99,   -- 画布层级：0-99，越大越靠上。官方 HUD 在 50 之上，必须拉到顶才能盖住队友血条
    -- [0.15.27] 血条 / 战备监控 上下互换。false = 默认（血条在上、战备在下）；true = 战备在上、血条在下。
    -- 只影响主 HUD 右侧的排布，G·V 与补给行位置不动。设置页「血条/战备互换位置」开关。
    swap_health_strat = false,
    -- 载具血条（0.14.15；2.8.5 Slice E 预留规格）：
    -- [2.8.6 规划] 绝不锚在高速车体上（避免剧烈鬼畜）；后续统一固定在「屏幕中间偏左下」，
    -- 继承 DIVIhud 轻柔弹簧随动 + 2.6.3 蚀刻磨砂玻璃风格；真实 userdata 玩家绑定亦单列至 2.8.6。
    vehicle = {
        -- !! 0.14.16 默认关闭：0.14.14/15 的原生读取在落地后 3 秒把游戏打崩过
        -- （日志里一条 vehicle: 都没有，说明死在 game_object_field_batched 之类的调用上）。
        -- 重新打开前必须照 DRIVER HUD 的做法补齐：只有 seated 才采样、每帧预算 ≤4 次、
        -- 每次调用前 game_object_exists 校验、失效立即放弃绑定。
        enabled = false,   -- 0.14.47：直接读原生 GameSession 违反 skill P1#15（崩过两次），等 Data Hub 出载具字段再开
        x = 0.714,      -- DRIVER HUD 的 frv_x
        y = 0.90,       -- DRIVER HUD 的 frv_y
        w = 260,        -- FRV 血条宽（参考像素）
        h = 12,         -- FRV 血条厚
        tank_w = 300,   -- 坦克横条宽（DRIVER 的 300）
        tank_h = 16,    -- 坦克横条厚（DRIVER 的 16）
        tank_bottom = 155,  -- 坦克横条中心距屏幕底部（DRIVER 的 offset_y）
        label = true,   -- 条上方显示 VEHICLE 当前/最大
    },
    hide_outside_mission = true,  -- true = 只在任务里显示；飞船/大厅不画（见 README：在飞船里创建 GUI 会在落地切世界时崩溃）
    base_height = 1080,

    -- 锚定：整块左边缘贴准星右侧
    anchor_mode  = 'center',
    center_x     = 0.50,
    center_y_gap = 0.09,
    aim_drop     = 0,

    -- [0.15.24] 主 HUD 平移（设置页两个滑条）：单位=参考像素，0 = 当前位置。
    -- 只移动主 HUD 整块（弹药卡/血条/战备/G·V），不影响敌人卡、准星百分比、延迟面板。
    -- +x 向右，+y 向下（屏幕坐标）。滑条范围 ±400，回 0 就回到原位置。
    hud_off_x = 0,
    hud_off_y = 0,

    font          = 'content/fonts/fallback',
    font_material = 'content/fonts/runtime_font',

    -- 背景：'none' 纯透明（当前）| 'gradient' 实心渐变 | 'dither' 棋盘抖动 | 'blur_panel' 模糊材质 | 'alpha'
    bg_style         = 'none',  -- [未接线] 背景绘制链未实现（'none' 是当前唯一实际行为）
    bg_gradient      = { { 11, 15, 19 }, { 17, 22, 27 }, { 26, 31, 37 } },
    bg_panel_color   = { 24, 28, 32 },
    panel_alpha      = 110,
    alpha_first      = true,
    bg_blur_material = 'content/ui/shared/material/gui_blur',
    bg_dither_color  = { 6, 10, 14 },
    bg_dither_cell   = 4,
    bg_veil          = false,
    bg_veil_color    = { 8, 12, 16 },
    blur_strength    = 0,      -- 保持 0：给材质写标量会崩游戏
    blur_test        = false,
    blur_test_mats   = {
        'content/ui/shared/material/gui_blur',
        'content/ui/shared/material/blur_background',
        'content/ui/shared/material/gui_blur_curved',
        'content/ui/shared/material/gui_shadow_alpha',
    },
    glyph_probe = false,

    -- 描边（亮背景下保证可读性）
    text_outline = 2,          -- 文字黑描边厚度 px（0 = 不描边；0.15.23 起真正生效）
    icon_shadow  = 2,          -- 图标黑投影偏移 px
    red_shade   = 1.0,        -- 进攻色深浅（1=纯红，0=白）
    green_shade = 1.0,        -- 防御色深浅（1=纯绿，0=白）      -- 投影方向数：4=完整描边 / 2=斜向 / 0=不描边（设置页可改）

    -- 框线颜色
    ammo_border_color = { 255, 139, 16 },
    ammo_top_bar      = false,                 -- 弹药卡顶部封口横线
    tile_border_color = { 255, 255, 255 },     -- G / V / 战备格边框

    color = {
        white     = { 255, 255, 255 },
        dim       = { 200, 200, 200 },
        cyan      = {   0, 255, 255 },
        cyan_dim  = {   0,  64,  64 },
        panel     = {   0,   0,   0 },
        bracket   = {   0, 255, 255 },
        cross     = { 255, 255, 255 },
    },

    -- 血条配色预设：'名字' -> RGB。换配色只改 health.color / health.color_low，不动绘制代码。
    -- 想试新颜色直接往这里加一行即可（键名任意）。
    health_palette = {
        division_orange = { 255, 128,   0 },  -- 全境强调色
        hostile         = { 255,  48,   0 },  -- 全境负面色（血条底）
        warm_white      = { 244, 255, 255 },  -- 全境中立色（边缘/文本）
        orange_cal = { 150, 106,  53 }, -- ★实测校准：引擎会把饱和色推成纯色，(232,145,45) 画出来是纯红；
                                        --   (170,120,60) 实测为橙色，再压深 ~10% 得现在这个值
                                        --   这个输入在屏幕上显示为真正的橙色（校准时离屏幕中心最近的色块）
        orange   = { 232, 145,  45 },   -- 名义战术橙（画出来会偏红，仅作参考）
        shd      = { 255, 122,  26 },   -- 更饱和的 SHD 橙（旧版 README 里记的那个主色）
        amber    = { 240, 176,  60 },   -- 琥珀（偏黄）
        division = { 232, 232, 232 },   -- 白偏暖（全境封锁原生那种"没颜色"的实心条）
        white    = { 255, 255, 255 },   -- 纯白
        gray     = { 150, 152, 156 },   -- 冷灰（最不抢眼）
        cyan     = {   0, 255, 255 },   -- 旧默认青色
        red      = { 200,  48,  44 },   -- 正红
        danger   = { 214,  58,  40 },   -- 危险红（低血提示）
        cyan_dim = {   0,  64,  64 },   -- 空槽暗底
    },
    panel_alpha_legacy = 95,

    ammo = {
        tile_w   = 88,
        tile_h   = 100,
        big_size = 38,
        sub_size = 20,
        gap      = 8,
    },
    -- 1.0.57：弹药卡上方的「射击模式卡」开关（设置页可关）
    wm_card = true,
    -- 1.0.57：弹药卡上方的「射击模式卡」开关（设置页可关）
    wm_card = true,

    health = {
        segs        = 3,      -- 均匀分 3 格
        seg_w       = 30,
        seg_h       = 36,     -- 厚度（原版 9 的 4 倍；视觉 26.78px）
        seg_gap     = 4,
        top         = 8,      -- 血条距容器顶部的偏移（实际会自动上移避让格子）
        gap_below   = 2,      -- 血条与下方 G/V 格子的最小间距 px
        full_width  = true,   -- 血条右端与最后一个战备格右边缘齐平（health_w 自动算，忽略 seg_w）
        tick_w      = 2,
        tick_h      = 14,
        segmented   = true,    -- true = 分格（segs=3）；false = 实心一根
        show_empty  = false,   -- 空格子不画暗底（全境模式靠 0.33 敌对红底透出来）
        heal_speed  = 0.58,    -- 回血时血条每秒上涨比例
        heal_rate   = 7.0,     -- 旧参数（指数收敛），保留兼容
        damage_snap = true,

        -- 配色（键名对应上面的 health_palette）
        color       = 'orange_cal', -- 血条主体颜色（实测校准后的战术橙）
        color_low   = 'danger',    -- 达到或低于 low_at 时切换的颜色；填 '' 或 false = 不切换
        critical_at = 0.30,
        low_at      = 0.60,        -- 低血切换阈值（0~1）
        tick_color  = 'white',     -- 首尾白色刻度的颜色
        empty_color = 'cyan_dim',  -- 分段模式下空格子的暗底颜色
        outline     = 1,           -- 血条黑描边厚度 px（亮背景/雪地必备，设 0 关闭）

        -- 显示逻辑（参考 Enemy HP HUD+，美术风格不变）：
        show_text   = false,  -- 不在条上叠数字/百分比（只留动画；敌人卡仍显示数值）
        text_size   = 0.58,   -- 正文字号 = 血条厚度 × 该系数
        trail_hold  = 0.16,   -- 掉血残影冻结时间（秒）
        trail_decay = 0.8,    -- 残影回落速度（比例/秒）
        trail_color = { 120, 26, 22 },  -- 残影颜色（暗红，压在填充下面）
    },

    util = {
        size           = 50,
        gap            = 6,
        count_size     = 20,
        label_size     = 13,
        grenade_mat    = false,
        stim_mat       = false,
        show_reinforce = false,
    },

    layout = {
        cluster_fx = 0.076,
        tile_w     = 88,
        tile_h     = 120,     -- 容器高度（原 100）。4x 血条 + 2px 间距需要更多竖直空间
        gap        = 8,
    },

    strat = {
        enabled        = true,   -- 玩家战备监控总开关（设置页「战备监控」）。
                                 -- false = 不画 4 个战备格，G/V 上移占满这 4 格的位置，
                                 --         整块 HUD 仍然是矩形。
        count          = 4,      -- 每行 4 个（决定整块宽度，与血条对齐）
        loadout_only   = true,   -- true = 只画玩家自己选的 4 个；false = 旧版（获得的在前 + 装备在后）
        max            = 4,      -- 只显示玩家自己装备的 4 个（不再换行）
        include_amber  = true,    -- 是否把琥珀色（任务/补给类）战备也画进 HUD（SOS 除外）
        skip           = 0,
        size           = 54,      -- 槽位边长（1080p 基准）。54 × scale(0.744) ≈ 40px，
                                  -- 减去 pad 后图标本体 ≈ 36.8px，与官方战备格同尺寸
        frame          = false,    -- 格子边框：用分类色画 1px 外框（白图标 + 色框）
        pad            = 0.04,    -- 图标内边距（占槽位比例）。0.10→0.04 把图标放大 ~7%，且不糊
        gap            = 5,
        num_size       = 15,
        idx_size       = 10,
        icons          = false,   -- 原生图标材质会崩，禁用
        vectors        = true,
        e1_test        = false,     -- E1 试验：用中性 UI 材质 + set_texture 画第 1 格    -- 矢量扫描线图标
        native_test    = false,
        native_e1      = false,   -- E1 试验：第 1 格走 官方材质+set_texture+bitmap(句柄)
                                  -- ★ 2026-11-04 交接修正：这一支会崩游戏（docs/01 §4.1），
                                  --   0.8.15 里误留为 true，属于潜在崩溃点，务必保持 false
        e1_fade       = 0,      -- E1 图标淡化比例（E2 已把淡化烘进贴图，这里必须为 0）
        -- E2：官方材质句柄 + 补丁里的彩色贴图（贴图由 scripts/_e2_bake.py 烘焙，10% 淡化已烘入像素）
        -- e2_slots = 0 → 所有格子都用；1 → 只用第 1 格（先小范围验，稳了再改 0）
        e2             = false,   -- 0.8.19 崩溃后关闭（贴图路线暂停）
        -- E3：Gui.bitmap_uv（不建材质、不 set_texture，直接画官方材质自带的贴图）
        -- 先离屏探测一次，成功才用；e3_slots = 1 表示先只改第 1 格
        e3             = false,  -- Destiny HUD 也判定 bitmap_uv 图集不可用，暂停
        e3_slots       = 1,
        e2_slots       = 0,
        e2_path        = 'content/ui/shared/stratagem/hud2/',
        e2_material    = 'content/ui/shared/material/gui_diffuse_map.material',
        e2_fade        = 0.10,  -- 仅记录烘焙用，运行时不生效
        show_progress  = false,   -- 格子底部那条蓝色进度线
        cd_below       = false,   -- 冷却读数放在格子右下角
        cooldown_gray  = 0.33,    -- 未充能部分的灰度系数（越低越暗，代码里再封顶 120 防发白）
        cooldown_fill  = true,    -- 冷却时按进度从下往上回填颜色
        cooldown_fill_line = true, -- 回填边界画一条亮线（充能线）
        cooldown_tint  = { 208, 210, 212 },
        cooldown_alpha = 95,
        border         = false,   -- 战备槽淡边框：已关（青蓝角标也算边缘光）
        border_color   = { 0, 110, 130 },
        -- 0.15.22：G/V、战备格、补给格的左右竖线已永久移除，只保留四角点。
    },

    flash = {
        enabled   = false,
        duration  = 0.5,
        thickness = 40,
        alpha     = 120,
    },

    -- 全息特效。全部只用 Gui.rect + 时间变量：矩形不吃 alpha，
    -- 所以所有"淡 / 暗 / 闪"都是压 RGB 亮度，不是透明度。
    fx = {
        float           = false,  -- ① 悬浮呼吸：已取消，改为准星追踪（见 CFG.follow）
        float_amp       = 6,      -- 幅度 px（从 2 提到 6：2px 在 1080p 上几乎看不出来）
        float_speed     = 1.4,    -- 角速度 rad/s（约 4.5 秒一个来回，慢一点才像呼吸）
        float_quant     = 1,      -- 量化到整像素；0 = 平滑但每帧全量更新（约 25 万次/秒，慎用）

        glow            = false,  -- ② 框线假发光：已按要求全部关闭（各分项保留备用）
        glow_steps      = 2,      -- 外扩圈数（大框 2）
        glow_dim        = 0.42,   -- 每往外一圈的亮度系数
        glow_color      = { 232, 145,  45 },  -- 光晕颜色（白框压暗只是灰，必须彩色才像发光）
        -- 分段开关：老板反馈弹药卡和 G/V 外面那圈描边像红色脏边，默认关掉
        glow_ammo       = false,  -- 弹药卡光晕
        glow_util       = false,  -- G / V 格子光晕
        glow_health     = false,  -- 血条光晕（血条改用扫描线，不再套圈）
        glow_strat      = true,   -- 战备格光晕（青色调，保留）

        scan            = false,  -- ③ 战备槽竖向扫描线：已按要求关闭
        scan_speed      = 16,     -- px/s（约 33px 的格子 2 秒扫一遍）
        scan_h          = 2,      -- 线高 px
        scan_phase      = 0.37,   -- 每格错开的相位（秒），避免 4 个格子同步扫

        color_probe     = false,  -- 颜色校准探针（已取到数据，关掉；要再校准就设 true）
        hscan           = true,   -- ③' 血条横向扫描线（自左向右，只在已填充区间里扫）
        hscan_period    = 1.6,    -- 扫完一遍的秒数
        hscan_w         = 2,      -- 线宽 px

        flicker         = true,   -- ④ 战术数字抖动（电子信号不稳）
        flicker_hz      = 10,     -- 抖动频率（10Hz；超过 12 会退化成每帧频闪）
        flicker_lo      = 0.40,   -- 最低亮度系数（0.70 太轻看不见，压到 0.40 才明显）
        flicker_win_rel = 1.0,    -- 装填/备弹变化后的抖动时长（秒）
        flicker_win_cd  = 0.5,    -- 冷却读数每秒跳一次时的抖动时长（秒）
    },

    -- 准星追踪：整块 HUD 从固定位置朝准星方向偏移一点点，替代原来的悬浮呼吸。
    -- 数据源是玩家在屏幕上的投影位置（第三人称下随瞄准/转视角摆动），已按 CFG.smooth 平滑。
    follow = {
        enabled = true,
        k       = 0.20,   -- 晃动幅度：0 = 完全不动，1 = 完全贴着准星（0.20 = 老板回调值）
        max_px  = 60,     -- 最大偏移，防止 HUD 跑出画面
    },

    -- [1.0.31] 肩射准星：给原本没有第三人称准星的武器补一个。
    -- 只在第三人称（未开镜）画；开镜时游戏自己有分划，不画。
    -- 目前认三把：APW-1 反器材步枪 / R-40 视界者 / AMW-20 尖峰（按 Data Hub 弹药指纹认）。
    ret = {
        enabled  = true,
        r        = 7.7,     -- 空心圆半径（参考像素；1.0.38 在 7 基础上放大 10%）
        thick    = 2,       -- 线宽
        dot      = 0,       -- 中心点边长（0 = 不画）
        outline       = 3,  -- 描边厚度（参考像素，画在圆环两侧）
        outline_color = { 0, 0, 0 },
        outline_alpha = 150,
        color    = { 255, 128, 0 },   -- 战术橙（和血条同款）
        alpha    = 230,
        smooth   = 60,      -- 渲染插值速率：跟 60Hz 采样匹配，既不跳也不拖
        all_weapons  = false, -- 1.0.40 的对照开关，已关
        debug_screen = false, -- 1.0.40 的对照开关，已关
    },

    smooth       = 14,
    shoulder_dx  = 0,
    shoulder_dy  = 0,
    show_stamina = false,
    trace_prims  = false,   -- 诊断：每个图元单独 pcall，失败时把参数写进日志（定位 MDL3 报错用，查完关掉）
    debug_probe  = false,   -- 0.14.75：正式版关闭载具/手持物探针日志
    debug_calib  = false,
    debug_swatches = false,
    style_division = true,  -- 全境风格：黑底0.15 + [ ] 边框 + 四角点 + 单色图标
    icon_mono      = false,
    icon_outline   = 1,
    damage = {
        on       = true,      -- 伤害数字（只显示自己造成的伤害）
        layout   = 'column',  -- 2.8.0: 'column'（准星右侧 TD2 竖列）| 'world'（旧版世界投影）
        col_x    = 178,       -- column 模式：相对准星右偏移（参考像素）
        col_y    = 66,        -- column 模式：相对准星底边上抬偏移（参考像素，避开 POI 卡与威胁横幅）
        col_max  = 9,         -- column 模式：最多保留行数（8~10）
        max      = 16,        -- 同屏最多几个
        life     = 1.05,      -- 存活秒数（TD2 1.0~1.2s）
        rise     = 32,        -- 上升像素（柔和上浮）
        size     = 22,        -- 普通字号
        big_size = 27,        -- 高伤/爆头/击杀字号
        big      = 150,       -- 伤害 >= 这个值用橙色调
        merge    = 0,         -- 0 = 每次伤害独立跳数字（不合并）
        dx       = 10,        -- world 模式横向偏移
        kills    = true,      -- 击杀那一下也跳数字（用最后记住的血量推算）
        kill_fallback_max = true, -- 没记住血量时用目标最大血量顶替
        blast_window = 1.2,   -- 我们自己造成的爆炸，多少秒内的伤害算我们的
        blast_radius = 20,
        pending_life = 0.6,   -- 未归属伤害最多等这么久，等爆炸事件到达后补认
    },
    health_dividers = true,  -- 两条 1px 纯白线把血条分成三格
    health_division = false, -- 血条全境版（敌对红底/橙色前景）；关=0.8.29 观感
    auto_quality   = true,   -- [未接线] 自动降档没实现，改这里不会触发降档
    perf_target_ms = 14,     -- [未接线] 同上；目前只用于人工看 perf 日志
    icon_glow      = false,   -- 技能图标荧光层（隔行采样光晕）
    icon_glow_outer = 45,    -- 外圈光晕 alpha（扩 3px，虚）
    icon_glow_inner = 130,   -- 内圈光晕 alpha（扩 1px，亮）      -- 全境模式下的黑色描边厚度 px  -- 图标单色无渐变（提升对比度与读取速度）   -- 颜色标定 v3：正确语义 C(a,r,g,b) 的色卡（只测一次就关）  -- 诊断：颜色标定条（默认关）
    debug_color  = false,
    stamina = { segs = 6, seg_w = 30, seg_h = 5, seg_gap = 4, gap_to_health = 16 },
}

-- ============================================================
-- [未接线] 配置审计（0.15.23，按 0.15.22 源码全词匹配得出）
-- ------------------------------------------------------------
-- 下面这些键在当前 MDL3 渲染路径里**没有任何读取点**，改它们不会有效果。
-- 保留是为了记录设计意图；要动之前先接线，或直接删掉。
--   · 背景/模糊：bg_style bg_gradient bg_panel_color panel_alpha alpha_first
--                bg_blur_material bg_dither_color bg_dither_cell bg_veil bg_veil_color
--                blur_strength blur_test blur_test_mats glyph_probe
--   · 特效 fx.*：float float_amp float_speed float_quant glow glow_steps glow_dim
--                glow_color glow_ammo glow_util glow_health glow_strat
--                scan scan_speed scan_h scan_phase color_probe
--                flicker flicker_hz flicker_lo flicker_win_rel flicker_win_cd
--                （raw 渲染器 0.14.0 已删除，这些特效没有 MDL3 实现）
--   · 战备试验：e1_test native_test native_e1 e1_fade e2 e2_slots e2_path e2_material
--                e2_fade e3 e3_slots show_progress cooldown_gray cooldown_fill
--                cooldown_fill_line border_color
--   · 颜色/描边：icon_shadow red_shade green_shade ammo_top_bar tile_border_color
--                health_division icon_mono icon_outline style_division
--   · 锚点：anchor_mode center_x center_y_gap aim_drop（锚定已改到 S.anchor_x/S.anchor_y）
--   · 其他：auto_quality perf_target_ms（自动降档未实现）、squad.debug_log（代码不读）、
--            health.heal_rate、squad.hp_down、panel_alpha_legacy、damage_snap、
--            label_size、grenade_mat、stim_mat、show_reinforce、include_amber、
--            vectors、debug_calib、debug_color
-- 注：text_outline 已在 0.15.23 接线（见 gui_mdl3.lua 的 text_offsets）。
-- ============================================================

-- 本文件不 return：构建时与其它源文件拼接

-- ==================== hud_render.lua ====================
--[[ ============================================================
     DivisionHUD · 渲染后端（0.14.0 减法重构）
     ------------------------------------------------------------
     历史：这里原本是 1488 行的 raw 渲染器（stingray.Gui 图元池），
     和 gui_mdl3.lua 的 MDL3.gui 画布**各实现了一遍同一套界面**。

     为什么删掉：
       · HUD 本身是 MDL3 的 addon，MDL3 不在它根本不会加载；
         MDL3 在，MDL3.gui 就在 —— raw 这条路实际永远走不到。
       · 0.9 之后所有功能只进 M3（队友框架 squad_cover 只有 M3 有），
         所以它已经从「回退」退化成「残缺的旧界面」。
       · 两套实现 = 每次改界面改两遍 + 两边行为不一致。

     现在这里只保留一个**接口占位**：同名对象、同一组方法，
     main.lua 不需要知道没有 raw 了；真正绘制只走 RenderM3。
     ============================================================ ]]

local Render = {
    name        = 'raw(removed-0.14.0)',
    available   = function() return false end,
    s           = 1,      -- 缩放，M3 自己算，这里只占位
    gui         = nil,
    creates     = 0,
    ri          = 0,      -- 本帧矩形数（perf 探针）
    rfail       = 0,
    bi          = 0,
    strat_shown = 0,
}

function Render.begin() return nil end          -- 没有 raw 后端，调用方据此跳过
function Render.hud() end
function Render.finish() end
function Render.clear() end
function Render.reset() end

function Render.note_once(key, message)
    Render['_n_' .. tostring(key)] = message
end

-- ==================== gui_mdl3.lua ====================
-- Division HUD renderer using the MDL3.gui API.

local M3 = {
    name = 'DivisionHUD MDL3.gui',
    canvas = nil,
    failed = false,
    creates = 0,
    ri = 0,          -- 本帧矩形/线/图片数
    ti = 0,          -- 本帧文字调用数（0.15.23 起单独计数）
    pri = 0,         -- 本帧图元总数（文字按实际画的份数累加）
    rfail = 0,
    strat_shown = 0,
    sw = 1920, sh = 1080, px = 1, py = 1, s = 1,
}

local CAT_COLOR = {
    [1] = { 255, 140, 120 },   -- 进攻
    [2] = { 120, 180, 100 },   -- 防御
    [3] = { 142, 214, 231 },   -- 补给/支援
    [4] = { 255, 200, 100 },   -- 任务
}
local DIV = {
    warm = { 244, 255, 255 },
    grey = { 86, 86, 86 },
}
local WHITE = { 255, 255, 255 }
-- 0.14.75：把每帧都会用到的常量表提到模块级，避免 text() 里反复建表。
-- 0.15.23：描边偏移改为按 CFG.text_outline 动态生成（见 text_offsets），这里不再保留固定表。
local TEXT_SHADOW = {}

local function gui_api()
    local m = rawget(_G, 'MDL3')
    if type(m) == 'table' and type(m.gui) == 'table' and (tonumber(m.gui.api) or 0) >= 1 then
        return m.gui
    end
    local mdl = rawget(_G, 'MDL')
    if type(mdl) == 'table' and type(mdl.gui) == 'table' and (tonumber(mdl.gui.api) or 0) >= 1 then
        return mdl.gui
    end
    return nil
end

function M3.available()
    return gui_api() ~= nil
end

-- Layer order: waist geometry, waist labels, target geometry, combat overlays.
local canvases = { 'canvas', 'canvas_waist', 'canvas_target', 'canvas_top' }

function M3.drop()
    if M3.scan3d and type(M3.scan3d.drop) == 'function' then
        -- 2.8.10 (A-3 fix): Only destroy GPU/mesh handles when their owning world is still alive.
        local alive = false
        local sr = rawget(_G, 'stingray') or rawget(_G, 's3d')
        local st = (type(M3.scan3d.state) == 'function') and M3.scan3d.state() or nil
        if sr and type(sr.Application) == 'table' and type(sr.Application.main_world) == 'function'
            and type(st) == 'table' and st.world ~= nil then
            local okw, w = pcall(sr.Application.main_world)
            alive = okw and w ~= nil and st.world == w
        end
        pcall(M3.scan3d.drop, alive, sr)
    end
    for _, key in ipairs(canvases) do
        local cv = M3[key]
        if cv then pcall(cv.destroy, cv) end
        M3[key] = nil
    end
    M3.waist_sig = nil
    M3.static_at = nil
    M3.dirty = true
end

function M3.begin(w)
    if M3.failed then return nil end
    local gui = gui_api()
    if not gui then M3.failed = true; M3.drop(); return nil end
    if not M3.canvas then
        local top_layer = math.max(3, math.min(99, tonumber(CFG.m3_layer) or 99))
        for i, key in ipairs(canvases) do
            local ok, cv = pcall(gui.canvas, { layer = top_layer + i - #canvases, units = 'reference' })
            if not ok or not cv then M3.failed = true; M3.drop(); return nil end
            M3[key] = cv
            M3.creates = M3.creates + 1
        end
        M3.frames = 0
    end
    local ok, sc = pcall(M3.canvas.screen, M3.canvas)
    if not ok or type(sc) ~= 'table' then M3.failed = true; M3.drop(); return nil end
    local sw, sh = tonumber(sc.w), tonumber(sc.h)
    if not sw or not sh or sw <= 0 or sh <= 0 then M3.failed = true; M3.drop(); return nil end
    M3.sw, M3.sh = sw, sh
    local pw, ph = tonumber(sc.pixel_w) or sw, tonumber(sc.pixel_h) or sh
    if not (pw and ph and pw > 0 and ph > 0 and pw == pw and ph == ph) then pw, ph = sw, sh end
    M3.px, M3.py = sw / pw, sh / ph
    M3.s = tonumber(CFG.scale) or 1
    -- 画布单位是 1080p 参考系：记一次实际参考尺寸，用来换算队友覆盖层的比例。
    -- （units='reference' 时 sw/sh 不随分辨率变；若某版本改成像素单位，下面这行会如实打出来）
    if not M3.geom_logged then
        M3.geom_logged = true
        if M3.log then
            M3.log(string.format('M3: canvas ref=%sx%s pixel=%sx%s px=%.3f py=%.3f scale=%s',
                tostring(sw), tostring(sh), tostring(pw), tostring(ph),
                tonumber(M3.px) or 0, tonumber(M3.py) or 0, tostring(M3.s)))
        end
    end
    M3.ri = 0
    M3.ti = 0
    M3.pri = 0
    return sw, sh
end

function M3.finish()
    M3.frames = (M3.frames or 0) + 1
    if M3.frames ~= 3 and M3.frames % 120 ~= 0 then return end
    for _, key in ipairs(canvases) do
        local cv = M3[key]
        if cv then
            local ok, status = pcall(cv.status, cv)
            local missing = ok and type(status) == 'table' and status.missing_image
            if (type(missing) == 'table' and next(missing)) or (type(missing) == 'string' and missing ~= '') then
                if M3.log then
                    local id, value
                    if type(missing) == 'table' then id, value = next(missing) end
                    M3.log('M3: missing_image ' .. tostring(type(missing) == 'table'
                        and (type(id) == 'string' and id or value) or missing))
                end
            end
        end
    end
end

function M3.clear()
    if M3.hidden then return end
    M3.hidden=true
    for _, key in ipairs(canvases) do
        local cv = M3[key]
        if cv then pcall(cv.clear, cv) end
    end
    M3.dirty = true
    M3.effects = nil
    M3.waist_motion = nil
    M3.waist_sig = nil
end

function M3.reset()
    M3.drop()
    M3.failed, M3.creates, M3.frames = false, 0, 0
    M3.ri, M3.ti, M3.pri = 0, 0, 0
    M3.dirty, M3.static_at = true, nil
    M3.effects = nil
    M3.waist_motion, M3.waist_health, M3.ec = nil, nil, nil
    M3.waist_sig = nil
end

-- 长局里每帧几十张颜色表会把 Lua 堆顶到几百 MB；按 (r,g,b,a) 缓存，复用同一张表。
-- [1.0.63] 缓存设上限（FIFO）：透明动画会把 0..255 的 alpha 组合越攒越多。
local COL_MAX = 512
local COL_CACHE, COL_KEYS, COL_HEAD, COL_TOP = {}, {}, 1, 0
local function col(c, a)
    if a == nil then return c end
    if a >= 255 and c[4] == nil then return c end
    a = math.floor(a)
    if a < 0 then a = 0 end
    local k = ((c[1] * 256 + c[2]) * 256 + c[3]) * 256 + a
    local t = COL_CACHE[k]
    if t then return t end
    t = { c[1], c[2], c[3], a }
    COL_CACHE[k] = t
    COL_TOP = COL_TOP + 1
    COL_KEYS[COL_TOP] = k
    if COL_TOP - COL_HEAD + 1 > COL_MAX then
        COL_CACHE[COL_KEYS[COL_HEAD]] = nil
        COL_KEYS[COL_HEAD] = nil
        COL_HEAD = COL_HEAD + 1
        if COL_HEAD > COL_MAX then
            local kept, j = {}, 0
            for i = COL_HEAD, COL_TOP do
                j = j + 1
                kept[j] = COL_KEYS[i]
            end
            COL_KEYS, COL_HEAD, COL_TOP = kept, 1, j
        end
    end
    return t
end

local M3_BAD_MAX = 12000    -- 1.0.59：坐标/尺寸上限 10 万 → 1.2 万（超大连线会让引擎顶点暴涨直接崩）
local M3_bad_n = 0
local function num(v)
    if type(v) ~= 'number' then return false end
    if v ~= v or v == math.huge or v == -math.huge then
        M3_bad_n = M3_bad_n + 1
        if M3_bad_n <= 5 and M3.log then M3.log('M3: bad coord (nan/inf) ' .. tostring(v)) end
        return false
    end
    -- 0.14.3：MDL3.gui 会拒绝「是 number 但不像数字」的值（NaN/inf/超大数），
    -- 报错信息是 "x must be a number (got number)" —— 之前就是这个把整块画布打死。
    if v > M3_BAD_MAX or v < -M3_BAD_MAX then
        M3_bad_n = M3_bad_n + 1
        if M3_bad_n <= 5 and M3.log then
            M3.log(string.format('M3: bad coord (out of range) %s', tostring(v)))
        end
        return false
    end
    return true
end

local function rect(x, y, w, h, c, a)
    if not M3.canvas or not num(x) or not num(y) or not num(w) or not num(h) then return end
    if w <= 0 or h <= 0 then return end
    if a ~= nil and a ~= a then a = 255 end
    local cc = col(c, a)
    if CFG.trace_prims then
        local ok, err = pcall(M3.canvas.rect, M3.canvas, x, y, w, h, cc)
        if not ok then
            M3.log(string.format('PRIM FAIL rect x=%s y=%s w=%s h=%s c=%s,%s,%s a=%s :: %s',
                tostring(x), tostring(y), tostring(w), tostring(h),
                tostring(c and c[1]), tostring(c and c[2]), tostring(c and c[3]), tostring(a), tostring(err)))
            error(err, 0)
        end
    else
        M3.canvas:rect(x, y, w, h, cc)
    end
    M3.ri = M3.ri + 1
    M3.pri = M3.pri + 1
end

local function line(x1, y1, x2, y2, w, c, a)
    if not M3.canvas or not num(x1) or not num(y1) or not num(x2) or not num(y2) or not num(w) then return end
    M3.canvas:line(x1, y1, x2, y2, w, col(c, a))
    M3.ri = M3.ri + 1
    M3.pri = M3.pri + 1
end

function M3.triangle(x1, y1, x2, y2, x3, y3, c, a)
    if not M3.canvas or type(M3.canvas.triangle) ~= 'function' then return end
    if not (num(x1) and num(y1) and num(x2) and num(y2) and num(x3) and num(y3)) then return end
    if a ~= nil and (a ~= a or a <= 0) then return end
    M3.canvas:triangle(x1, y1, x2, y2, x3, y3, col(c, a))
    M3.ri = M3.ri + 1
    M3.pri = M3.pri + 1
end

-- [0.15.23] 描边：厚度改读 CFG.text_outline（0 = 不描边），偏移表按厚度缓存。
local TEXT_OFFS_BY_T = {}
local function text_offsets(t)
    t = math.floor(tonumber(t) or 0)
    if t <= 0 then return nil end
    local offs = TEXT_OFFS_BY_T[t]
    if not offs then
        offs = { { -t, 0 }, { t, 0 }, { 0, -t }, { 0, t } }
        TEXT_OFFS_BY_T[t] = offs
    end
    return offs
end

-- [0.15.23] opts 表缓存：画布只读不持有，按 (字号, alpha, 对齐) 复用即可。
-- [1.0.63] 三处缓存都有上限：描边样式 64、每种颜色的正文样式 32、颜色表 512。
-- 旧版 MAIN_OPTS 的缓存值直接存了颜色表本身（弱键），Lua 5.1 下这种反引用回收不掉，
-- 每出现一种新的临时颜色就永久留下一组 opts。
local SHADOW_MAX, MAIN_MAX = 64, 32
local SHADOW_CACHE, SHADOW_KEYS, SHADOW_HEAD, SHADOW_TOP = {}, {}, 1, 0
local ALIGN_ID, ALIGN_N = {}, 0
local function align_id(al)
    if al == nil or al == '' then return 0 end
    local id = ALIGN_ID[al]
    if not id then
        ALIGN_N = ALIGN_N + 1
        id = ALIGN_N
        ALIGN_ID[al] = id
    end
    return id
end
local MAIN_CACHE = setmetatable({}, { __mode = 'k' })

local function put_text(s, xx, yy, opts, size)
    if CFG.trace_prims then
        local ok, err = pcall(M3.canvas.text, M3.canvas, s, xx, yy, opts)
        if not ok then
            local cc = opts.color or {}
            M3.log(string.format('PRIM FAIL text s="%s" x=%s y=%s size=%s color=%s,%s,%s,%s :: %s',
                tostring(s), tostring(xx), tostring(yy), tostring(size),
                tostring(cc[1]), tostring(cc[2]), tostring(cc[3]), tostring(cc[4]), tostring(err)))
            error(err, 0)
        end
    else
        M3.canvas:text(s, xx, yy, opts)
    end
    M3.pri = M3.pri + 1
end

local function text(s, x, y, size, c, a, align)
    if not M3.canvas or not num(x) or not num(y) or not num(size) then return end
    a = tonumber(a)
    if not a or a ~= a then a = 255 end
    size = math.max(1, math.floor((tonumber(size) or 1) + 0.5))
    if a <= 0 or size <= 0 then return end
    local al = align or ''
    local sa = math.floor(a * 0.75)
    local aid = align_id(al)

    local skey = size * 4096 + sa * 16 + aid
    local opts_shadow = SHADOW_CACHE[skey]
    if not opts_shadow then
        local shadow = TEXT_SHADOW[sa]
        if not shadow then
            shadow = { 0, 0, 0, sa }
            TEXT_SHADOW[sa] = shadow
        end
        opts_shadow = { size = size, color = shadow }
        if align then opts_shadow.align = align end
        SHADOW_CACHE[skey] = opts_shadow
        SHADOW_TOP = SHADOW_TOP + 1
        SHADOW_KEYS[SHADOW_TOP] = skey
        if SHADOW_TOP - SHADOW_HEAD + 1 > SHADOW_MAX then
            SHADOW_CACHE[SHADOW_KEYS[SHADOW_HEAD]] = nil
            SHADOW_KEYS[SHADOW_HEAD] = nil
            SHADOW_HEAD = SHADOW_HEAD + 1
            if SHADOW_HEAD > SHADOW_MAX then
                local kept, j = {}, 0
                for i = SHADOW_HEAD, SHADOW_TOP do
                    j = j + 1
                    kept[j] = SHADOW_KEYS[i]
                end
                SHADOW_KEYS, SHADOW_HEAD, SHADOW_TOP = kept, 1, j
            end
        end
    end

    local bycolor = MAIN_CACHE[c]
    if not bycolor then
        bycolor = { n = 0 }
        MAIN_CACHE[c] = bycolor
    end
    local mkey = size * 4096 + a * 16 + aid
    local opts_main = bycolor[mkey]
    if not opts_main then
        if bycolor.n >= MAIN_MAX then
            bycolor = { n = 0 }
            MAIN_CACHE[c] = bycolor
        end
        -- 颜色存独立的一张表：旧版在这里存了颜色表本身，弱键就被值反向引用，永远回收不掉
        opts_main = { size = size, color = { c[1], c[2], c[3], a } }
        if align then opts_main.align = align end
        bycolor[mkey] = opts_main
        bycolor.n = bycolor.n + 1
    end

    -- 2.8.10 (P0 perf): Low Overhead caps text outline at 1 (2x) instead of 4-way (5x).
    local t = math.floor(tonumber(CFG.text_outline) or 0)
    if CFG.perf_preset == 'low' and t > 1 then t = 1 end
    if t == t and t > 0 then
        if t == 1 then
            put_text(s, x + 1, y + 1, opts_shadow, size)
        else
            local offs = text_offsets(t)
            if offs then
                for i = 1, 4 do
                    put_text(s, x + offs[i][1], y + offs[i][2], opts_shadow, size)
                end
            end
        end
    end
    put_text(s, x, y, opts_main, size)
    M3.ti = M3.ti + 1
end

local function measure_width(s, size)
    if M3.canvas and type(M3.canvas.measure) == 'function' then
        local ok, w = pcall(M3.canvas.measure, M3.canvas, tostring(s), size)
        if ok and tonumber(w) then return tonumber(w) end
    end
    return #tostring(s) * size * 0.58
end

-- 字号不超过内框：先按高度钳制，再按实测宽度等比缩小。
local function fit_size(s, size, maxw, maxh)
    size = tonumber(size) or 1
    if maxh and size > maxh then size = maxh end
    local w = measure_width(s, size)
    if w > maxw and w > 0 and maxw > 0 then size = size * maxw / w end
    return math.max(1, size)
end

local function panel(x, y, w, h, a)
    a = tonumber(a) or 255
    rect(x + 6, y + 10, w - 12, h - 12, { 0, 0, 0 }, math.floor(38 * (a / 255)))
end

local function frame_l(x, y, w, h, c, a)
    a = tonumber(a) or 255
    local L, t = 12, 2
    rect(x, y, L, t, c, a)
    rect(x, y, t, L, c, a)
    rect(x + w - L, y, L, t, c, a)
    rect(x + w - t, y, t, L, c, a)
    rect(x, y + h - t, L, t, c, a)
    rect(x, y + h - L, t, L, c, a)
    rect(x + w - L, y + h - t, L, t, c, a)
    rect(x + w - t, y + h - L, t, L, c, a)
end

-- @stratagem_icons
-- 2.8.2: Log each unknown stratagem icon once for easy live identification (e.g. Shield Breaker).
if type(StratagemIcons) == 'table' then
    StratagemIcons.on_unknown = function(info)
        if type(info) ~= 'table' then return end
        local msg = string.format('stratagem_unknown: code=%s name=%s internal=%s type=%s id=%s',
            tostring(info.code), tostring(info.name), tostring(info.internal_name),
            tostring(info.type), tostring(info.id))
        if M3.log then M3.log(msg, true) end
    end
end

-- @guard
-- @cue
-- @materials
-- @motion
-- @places
-- @waist
-- @hologram
-- @pulse
-- @scan3d
-- @arc

-- 伤害数字：main 给的坐标是实际屏幕像素、底边原点（TD2 竖排分级：白 / 亮橙 / 绯红）
local function damage(state)
    local list = state.damage
    if not list then return end
    for i = 1, #list do
        local e = list[i]
        local size = tonumber(e.s) or 22
        if size ~= size then size = 22 end
        local x = (tonumber(e.x) or 0) * M3.px
        local y = (tonumber(e.y) or 0) * M3.py
        local yt = M3.sh - y - size
        local c = e.c or { 248, 248, 246 }
        local a = tonumber(e.a) or 255
        if e.glyph then
            Waist.glyph(e.t, x, yt, size, c, a, 'left', nil, true)
        else
            text(e.t, x, yt, size, c, a)
        end
    end
end

local function text_clean(str, x, y, size, c, a, align)
    if not M3.canvas or not num(x) or not num(y) or not num(size) then return end
    a = tonumber(a)
    if not a or a ~= a then a = 255 end
    size = math.max(1, math.floor((tonumber(size) or 1) + 0.5))
    if a <= 0 or size <= 0 then return end
    local opts = { size = size, color = col(c, a) }
    if align then opts.align = align end
    pcall(M3.canvas.text, M3.canvas, str, x, y, opts)
end

-- 右置双语 / 纯英文 / 纯中文 SHD 联合通讯字幕栏（严格放在主腰挂正下方，避开底中原生提示）
local function comms_subtitle(state, g)
    if CFG.comms_subtitles == false then return end
    local cap = state.caption
    if not cap or not cap.alpha or cap.alpha <= 0.01 then return end
    local s = g.s
    local lang = CFG.ui_lang or 'bi'
    local w = math.max(g.total_w, 340 * s)
    local tx_off = 10 * s
    local tw = w - 16 * s
    local en_line1, en_line2 = nil, nil
    local h = 50 * s
    if lang == 'en' then
        local en_str = tostring(cap.en or '')
        if en_str ~= '' then
            local single_w = Waist.glyph_width(en_str, 13 * s)
            if single_w and single_w > tw then
                local best_sp = nil
                for pos = 1, #en_str do
                    if en_str:sub(pos, pos) == ' ' then
                        local lw = Waist.glyph_width(en_str:sub(1, pos - 1), 12.5 * s)
                        if lw and lw <= tw then best_sp = pos else break end
                    end
                end
                if not best_sp then
                    local mid = math.floor(#en_str * 0.5)
                    for d = 0, mid do
                        if en_str:sub(mid - d, mid - d) == ' ' then best_sp = mid - d; break end
                        if mid + d <= #en_str and en_str:sub(mid + d, mid + d) == ' ' then best_sp = mid + d; break end
                    end
                end
                if best_sp then
                    en_line1 = en_str:sub(1, best_sp - 1)
                    en_line2 = en_str:sub(best_sp + 1)
                else
                    en_line1 = en_str
                end
            else
                en_line1 = en_str
            end
        end
        h = en_line2 and (42 * s) or (30 * s)
    elseif lang == 'zh' then
        h = 34 * s
    end
    local lbl_sz = 12.5 * s
    local hdr_h = lbl_sz + 4 * s
    local x = math.max(M3.sw * 0.50 + 8 * s, math.min(M3.sw - w - 8 * s, g.x))
    local top_y = math.min(M3.sh - h - hdr_h - 8 * s, g.bottom + 12 * s)
    local y = top_y + hdr_h
    local a = math.floor(255 * math.max(0, math.min(1, cap.alpha)))
    local SPEAKER_META = {
        ISAC     = { tag = 'ISAC',     zh = nil,         col = { 242, 142, 23 } },
        MANNY    = { tag = 'MANNY',    zh = '/ 曼尼',     col = { 255, 198, 84 } },
        KELSO    = { tag = 'KELSO',    zh = '/ 凯尔索',   col = { 136, 212, 232 } },
        DISPATCH = { tag = 'DISPATCH', zh = '/ 调度',     col = { 154, 221, 235 } },
        PILOT    = { tag = 'PILOT',    zh = '/ 飞行员',   col = { 174, 226, 132 } },
        QUARTER  = { tag = 'QUARTER',  zh = '/ 军需官',   col = { 216, 198, 152 } },
        RHODES   = { tag = 'RHODES',   zh = '/ 罗德斯',   col = { 210, 178, 128 } },
        KEENER   = { tag = 'KEENER',   zh = '/ 基纳',     col = { 228, 72, 62 } },
        NPC      = { tag = 'NPC',      zh = '/ 路人',     col = { 196, 202, 204 } },
    }
    local meta = SPEAKER_META[cap.speaker] or SPEAKER_META.ISAC
    local accent = meta.col
    local bg = { 36, 38, 38 }
    local white = { 255, 255, 255 }
    local en_col = { 216, 224, 228 }

    -- 顶行说话人：英文标签走当前字体字形；en 模式隐藏中文后缀，波形动态紧随
    Waist.glyph(meta.tag, x + 8 * s, top_y, 13 * s, accent, a, 'left', nil, true)
    local tag_w = Waist.glyph_width(meta.tag, 13 * s) or (#meta.tag * 8 * s)
    local eq_x = x + 16 * s + tag_w
    if lang ~= 'en' and meta.zh then
        text_clean(meta.zh, x + 12 * s + tag_w, top_y, lbl_sz, accent, a)
        local cjk_n = 0
        for _ in meta.zh:gmatch('[\228-\233][\128-\191][\128-\191]') do cjk_n = cjk_n + 1 end
        eq_x = x + 22 * s + tag_w + (cjk_n + 1) * lbl_sz
    end
    local eq_base = y - 4 * s
    local t = cap.t or 0
    for i = 0, 4 do
        local hfrac = (CFG.reduce_motion or not cap.active)
            and (0.35 + (i % 2) * 0.25)
            or (0.22 + 0.78 * math.abs(math.sin(t * (9 + i * 2.1) + i * 1.37)))
        local bh = math.max(2 * s, 9 * s * hfrac)
        rect(eq_x + i * 4.5 * s, eq_base - bh, 2.5 * s, bh, i % 2 == 0 and accent or white, a)
    end

    -- 主体冷中性深炭灰蚀刻玻璃 + 右侧极淡点阵反光 + 左侧 3px 亮橙/琥珀竖条
    Materials.paint('td2_comms', x, y, w, h, white, a)
    Materials.soft('mist_array', x + w * 0.45, y, w * 0.55, h, { 154, 221, 235 }, math.floor(a * 0.14))
    rect(x, y, math.max(2, 3 * s), h, accent, a)
    rect(x, y, w, math.max(1, s * 0.8), { 228, 232, 234 }, math.floor(a * 0.58))

    local tx = x + tx_off
    if lang == 'en' then
        if en_line2 then
            Waist.glyph(en_line1, tx, y + 6 * s, 12.5 * s, en_col, math.floor(a * 0.98), 'left', tw, true)
            Waist.glyph(en_line2, tx, y + 22 * s, 12.5 * s, en_col, math.floor(a * 0.98), 'left', tw, true)
        elseif en_line1 then
            Waist.glyph(en_line1, tx, y + 8.5 * s, 13.5 * s, en_col, math.floor(a * 0.98), 'left', tw, true)
        end
    elseif lang == 'zh' then
        if cap.zh and cap.zh ~= '' then
            text_clean(cap.zh, tx, y + 9 * s, fit_size(cap.zh, 15 * s, tw, 16 * s), white, a)
        end
    else
        if cap.en and cap.en ~= '' then
            Waist.glyph(cap.en, tx, y + 6 * s, 12.5 * s, en_col, math.floor(a * 0.96), 'left', tw, true)
        end
        if cap.zh and cap.zh ~= '' then
            text_clean(cap.zh, tx, y + 25 * s, fit_size(cap.zh, 15 * s, tw, 16 * s), white, a)
        end
    end
end

-- 队伍强化资源图标（原生 Network 字段，左下角一排）
local function squad_boosters(state)
    local list = state.boosters
    if type(list) ~= 'table' or #list == 0 then return end
    local B = CFG.boosters or {}
    if B.enabled == false then return end
    local bs = (B.size or 28) * M3.s
    local gap = (B.gap or 7) * M3.s
    local x0 = (B.x or 24) * M3.s
    local y = M3.sh - (B.bottom or 280) * M3.s
    local n = math.min(#list, 4)
    local w = n * bs + (n - 1) * gap
    rect(x0 - 6 * M3.s, y - 6 * M3.s, w + 12 * M3.s, bs + 12 * M3.s, { 0, 0, 0 }, 130)
    local SLOT = { { 255, 200, 0 }, { 120, 220, 255 }, { 150, 255, 150 }, { 255, 170, 120 }, { 220, 160, 255 } }
    for i = 1, n do
        local row = list[i]
        local b = tonumber(row.booster)
        local ix = x0 + (i - 1) * (bs + gap)
        if b and b == b and b >= 1 and b <= 20 and num(ix) and num(y) and num(bs) then
            local ok = pcall(M3.canvas.image, M3.canvas,
                'mods/local/division_hud/img/b' .. tostring(b), ix, y, bs, bs)
            M3.ri = M3.ri + 1
            M3.pri = M3.pri + 1
            if not ok then
                M3.rfail = (M3.rfail or 0) + 1
                M3.failed = true
            end
            local c = SLOT[tonumber(row.seat) or i] or SLOT[1]
            if row.is_local then c = { 255, 200, 0 } end
            rect(ix, y + bs + 2 * M3.s, bs, 2 * M3.s, c, 220)
        end
    end
end

-- TD2 轻盈悬浮敌人血条（去厚重黑框卡片 + 重甲金黄双 V 分段护甲条 + 统一受击闪光/白色残影/击杀收口）
local function enemy_card(enemy, now, idx)
    idx = idx or 1
    local sx, sy = tonumber(enemy.sx), tonumber(enemy.sy)
    if not (sx and sy) then return end
    local E = CFG.enemy_hp or {}
    now = tonumber(now) or 0
    M3.ec = M3.ec or {}
    local st = M3.ec[idx]
    if not st then st = {} M3.ec[idx] = st end

    local heavy_hp = tonumber(E.heavy_hp) or 1000
    local max = math.max(0, math.floor(tonumber(enemy.max) or 0))
    local heavy = (max >= heavy_hp)
    local w = (heavy and math.min(206, tonumber(E.width) or 206) or 162) * M3.s
    local h = 34 * M3.s
    local tx, ty = sx * M3.px, sy * M3.py

    local key = tostring(enemy.key or enemy.name or '')
    local dt = now - (st.t or now)
    if dt <= 0 or dt > 0.25 then dt = 1 / 60 end
    st.t = now

    if st.key ~= key then
        st.key, st.born = key, now
        st.sx, st.sy = tx, ty
        st.shown = tonumber(enemy.frac) or 0
        st.trail = st.shown
        st.last_frac = st.shown
        st.hold_t = now
        st.hit_flash = nil
    else
        local k = 1 - math.exp(-(tonumber(E.smooth) or 26) * dt)
        local dx, dy = tx - st.sx, ty - st.sy
        if math.abs(dx) < 0.5 then st.sx = tx else st.sx = st.sx + dx * k end
        if math.abs(dy) < 0.5 then st.sy = ty else st.sy = st.sy + dy * k end
        if math.abs(tx - st.sx) > 260 or math.abs(ty - st.sy) > 200 then st.sx, st.sy = tx, ty end
    end

    local x = st.sx - w * 0.5
    local y = st.sy - (tonumber(E.gap) or 0) * M3.s
    if idx == 1 then y = y + (tonumber(E.aim_below) or 0) * M3.s end
    if x + w < 0 or x > M3.sw + w then return end
    if x < 0 then x = 0 elseif x + w > M3.sw then x = M3.sw - w end
    if y < 0 then y = 0 end
    if y + h > M3.sh then y = M3.sh - h end
    local waist = M3.LAY
    if waist and x < waist.x + (waist.total_w or (waist.ammo_w + waist.rw)) and x + w > waist.x
        and y < waist.bottom and y + h > waist.y - (waist.mode and 38 * M3.s or 0) then
        local room_below = waist.bottom + 6 * M3.s
        if room_below + h <= M3.sh then y = room_below
        else y = math.max(0, waist.y - (waist.mode and 38 * M3.s or 0) - 6 * M3.s - h) end
    end

    local op = math.max(0, math.min(100, tonumber(E.opacity) or 100)) / 100
    local dead_t = tonumber(enemy.dead_t)
    local dead_hold = tonumber(E.dead_hold) or 1.5
    local alpha
    if dead_t then
        alpha = 255 * op * math.max(0, math.min(1, (dead_hold - (now - dead_t)) / 0.45))
    else
        alpha = 255 * op * math.max(0, math.min(1, (now - (st.born or now)) / 0.12))
    end
    alpha = math.floor(alpha)
    if alpha <= 0 then return end

    local hp = math.max(0, math.floor(tonumber(enemy.hp) or 0))
    local frac = tonumber(enemy.frac) or (max > 0 and hp / max or 0)
    frac = math.max(0, math.min(1, frac))
    local pct = max > 0 and math.floor(frac * 100 + 0.5) or 0

    local kf = 1 - math.exp(-(tonumber(E.hp_smooth) or 22) * dt)
    st.shown = (st.shown or frac) + (frac - (st.shown or frac)) * kf
    if math.abs(frac - st.shown) < 0.002 then st.shown = frac end
    local shown = math.max(0, math.min(1, st.shown))

    if frac < (st.last_frac or frac) - 0.001 then
        st.hold_t = now + (tonumber(E.trail_hold) or 0.20)
        st.hit_flash = now
    end
    st.last_frac = frac
    if frac >= (st.trail or 0) then st.trail = frac
    elseif now > (st.hold_t or 0) then
        st.trail = math.max(frac, (st.trail or frac) - dt * (tonumber(E.trail_decay) or 0.72))
    end
    local flash = st.hit_flash and (now - st.hit_flash) < 0.085
    local kill_flash = dead_t and (now - dead_t) < 0.18

    local s = M3.s
    local tier_n = math.max(1, math.min(5, math.floor((tonumber(enemy.size) or 0) / 1000000)))
    if tier_n == 1 and max > 0 then
        if max >= 2500 then tier_n = 5
        elseif max >= 1000 then tier_n = 4
        elseif max >= 600 then tier_n = 3
        elseif max >= 250 then tier_n = 2 end
    end
    local is_elite = (tier_n == 3)
    local is_heavy = (tier_n >= 4) or heavy
    local bar_h = (is_heavy and 6.0 or (is_elite and 5.2 or 4.5)) * s
    local by = y + 21 * s
    local gold = { 229, 184, 66 }     -- #E5B842 heavy / boss
    local purple = { 155, 107, 232 }  -- #9B6BE8 elite / medium
    local norm_red = { 208, 69, 62 }  -- #D0453E normal enemy
    local white = { 255, 255, 255 }
    local pale_gold = { 246, 238, 206 }
    local trail_col = (is_heavy or is_elite) and { 232, 74, 64 } or { 255, 202, 186 }
    local fill_col = is_heavy and gold or (is_elite and purple or norm_red)
    local accent_col = is_heavy and gold or (is_elite and purple or white)
    local bg = { 16, 19, 24 }

    -- Narrow 6-segment weakpoint bar strictly above main HP bar (hidden when no usable zone data).
    local z_frac = tonumber(enemy.zone_frac)
    local has_zone = (z_frac ~= nil and z_frac == z_frac)
    local zbar_h = has_zone and math.max(2, 2.4 * s) or 0
    local zby = by - zbar_h - 2.5 * s
    if has_zone then
        z_frac = math.max(0, math.min(1, z_frac))
    end

    local labels = M3.canvas
    M3.canvas = M3.canvas_target
    rect(x - 2 * s, y + 1 * s, w + 4 * s, bar_h + 26 * s, bg, math.floor(alpha * 0.34))

    if kill_flash then
        local kk = 1 - (now - dead_t) / 0.18
        rect(x - 3 * s, by - 2 * s, w + 6 * s, bar_h + 4 * s, white, math.floor(alpha * 0.85 * kk))
    end

    if is_heavy then
        local cx, cy = x + 6 * s, y + 8 * s
        line(cx - 5 * s, cy + 2.5 * s, cx, cy - 2.5 * s, 1.4 * s, gold, alpha)
        line(cx, cy - 2.5 * s, cx + 5 * s, cy + 2.5 * s, 1.4 * s, gold, alpha)
        line(cx - 5 * s, cy + 6.5 * s, cx, cy + 1.5 * s, 1.4 * s, gold, alpha)
        line(cx, cy + 1.5 * s, cx + 5 * s, cy + 6.5 * s, 1.4 * s, gold, alpha)
    elseif is_elite then
        local cx, cy = x + 6 * s, y + 8.5 * s
        line(cx - 4.2 * s, cy + 2.2 * s, cx, cy - 2.2 * s, 1.4 * s, purple, alpha)
        line(cx, cy - 2.2 * s, cx + 4.2 * s, cy + 2.2 * s, 1.4 * s, purple, alpha)
    end

    -- 2.8.2 (Fig. 2): ALL enemy main HP bars are continuous solid unsegmented bars colored by tier.
    local tr = st.trail or 0
    local has_g = tr > shown + 0.002
    local has_s = shown > 0
    rect(x, by, math.max(1, w), bar_h, bg, math.floor(alpha * 0.74))
    rect(x + w * shown, by, math.max(1, w * (has_g and (tr - shown) or 0)), bar_h, trail_col,
        has_g and math.floor(alpha * 0.94) or 0)
    rect(x, by, math.max(1, w * shown), bar_h, flash and white or fill_col,
        has_s and alpha or 0)
    rect(x, by + bar_h + 1 * s, w, math.max(1, (is_heavy and 1.4 or 0.9) * s), accent_col,
        math.floor(alpha * (is_heavy and 0.95 or 0.65)))

    -- Fixed 6-rect narrow weakpoint bar above main HP bar (alpha=0 when no zone data).
    local z_segs = 6
    local z_gap = 1.6 * s
    local z_sw = (w - z_gap * (z_segs - 1)) / z_segs
    for zi = 1, z_segs do
        local zsx = x + (zi - 1) * (z_sw + z_gap)
        local zf = has_zone and math.max(0, math.min(1, z_frac * z_segs - (zi - 1))) or 0
        rect(zsx, zby, math.max(1, z_sw), math.max(1, zbar_h), bg, has_zone and math.floor(alpha * 0.68) or 0)
        rect(zsx, zby, math.max(1, z_sw * zf), math.max(1, zbar_h), pale_gold, (has_zone and zf > 0) and alpha or 0)
    end

    M3.canvas = labels
    local tx = (is_heavy or is_elite) and (x + 15 * s) or x
    local tw = w - (tx - x)
    if dead_t then
        Waist.glyph('ELIMINATED', tx, y + 3 * s, 12 * s, norm_red, alpha, 'left', tw)
    else
        local right_lbl = (max > 0) and (tostring(hp) .. ' ' .. tostring(pct) .. '%') or tostring(hp)
        local r_w = Waist.glyph_width(right_lbl, 11 * s)
        local max_nw = math.max(30 * s, tw - r_w - 6 * s)
        if CFG.ui_lang == 'en' then
            local raw_en = enemy.name_en and tostring(enemy.name_en) or nil
            local name = tostring(raw_en or enemy.name or 'HOSTILE')
            if name:find('[\128-\255]') or (M3.is_internal_code and M3.is_internal_code(name)) then
                if M3.enemy_name then
                    name = M3.enemy_name({ name = raw_en or enemy.name, semantic_id = enemy.sem or enemy.name })
                else
                    name = (raw_en and not raw_en:find('[\128-\255]') and raw_en) or 'HOSTILE'
                end
            end
            Waist.glyph(name:upper(), tx, y + 3 * s, 12 * s, white, alpha, 'left', max_nw, true)
        else
            local name = tostring(enemy.name or 'ENEMY')
            if M3.is_internal_code and (M3.is_internal_code(name) or M3.is_part_only_name(name)) and M3.enemy_name then
                name = M3.enemy_name({ name = name, semantic_id = enemy.sem or name })
            end
            text(name, tx, y + 2 * s, fit_size(name, 12 * s, max_nw, 12.5 * s), white, alpha)
        end
        Waist.glyph(right_lbl, x + w, y + 4 * s, 11 * s, is_heavy and gold or (is_elite and purple or { 222, 226, 228 }), alpha, 'right')
    end
end

-- 准星下方的当前受击目标生命百分比：只在玩家造成伤害后短时出现。
-- 数据来自 main.lua 的 ENEMY.hit，绘制不额外查询 Hub。
local function hit_pct(state)
    local H = state.hit_pct
    if type(H) ~= 'table' then return end
    local E = CFG.enemy_hp or {}
    if E.hit_pct == false then return end
    local now = tonumber(state.now) or 0
    local age = now - (tonumber(H.t0) or now)
    local hold = tonumber(E.hit_pct_hold) or 2.0
    if age < 0 or age > hold then return end
    local frac = tonumber(H.frac) or 0
    if frac ~= frac then frac = 0 end
    frac = math.max(0, math.min(1, frac))
    if H.dead == true then frac = 0 end
    local pct = math.floor(frac * 100 + 0.5)

    local ax = tonumber(state.cross_x) or tonumber(state.anchor_x)
    local ay = tonumber(state.cross_y) or tonumber(state.anchor_y)
    if not (ax and ay) then return end

    local s = M3.s
    local cx = ax * M3.px
    local cy = ay * M3.py + (tonumber(E.hit_pct_offset) or 42) * s
    local ps = (tonumber(E.hit_pct_size) or 17) * s
    local ns = math.max(8 * s, ps * 0.52)
    local name = tostring((CFG.ui_lang == 'en' and (H.name_en or H.name or 'HOSTILE')) or H.name or '敌人')
    if CFG.ui_lang == 'en' and name:find('[\128-\255]') then name = 'HOSTILE' end
    if #name > 18 then name = name:sub(1, 18) .. '…' end
    local label = string.format('%d%%', pct)
    local pw = math.max(measure_width(label, ps), measure_width(name, ns))
    local w = math.max(76 * s, pw + 20 * s)
    local h = ps + ns + 18 * s
    local x = cx - w * 0.5
    local y = cy
    if x < 4 * s then x = 4 * s elseif x + w > M3.sw - 4 * s then x = M3.sw - 4 * s - w end
    if y + h > M3.sh - 4 * s then y = M3.sh - 4 * s - h end
    if y < 4 * s then y = 4 * s end

    local a = 255
    if age < 0.08 then a = math.floor(255 * age / 0.08) end
    if age > hold - 0.35 then a = math.floor(255 * math.max(0, hold - age) / 0.35) end
    a = math.max(0, math.min(255, a))
    if a <= 0 then return end

    local low = H.dead == true or frac <= 0.25
    local accent = low and { 255, 96, 72 } or { 255, 128, 0 }
    panel(x, y, w, h, a)
    frame_l(x, y, w, h, WHITE, a)
    rect(x, y, 2 * s, h, accent, a)
    text(label, cx, y + 4 * s, ps, low and { 255, 96, 72 } or WHITE, a, 'center')
    text(name, cx, y + 5 * s + ps, ns, { 210, 210, 210 }, a, 'center')
    local bx, by = x + 8 * s, y + h - 5 * s
    local bw = w - 16 * s
    rect(bx, by, bw, 2 * s, { 0, 0, 0 }, math.floor(a * 0.7))
    if frac > 0 then rect(bx, by, bw * frac, 2 * s, accent, a) end
end

local CYR_UP = {
    'A','B','V','G','D','E','Zh','Z','I','Y','K','L','M','N','O','P',
    'R','S','T','U','F','Kh','Ts','Ch','Sh','Shch','','Y','','E','Yu','Ya',
}
local CYR_LO = {
    'a','b','v','g','d','e','zh','z','i','y','k','l','m','n','o','p',
    'r','s','t','u','f','kh','ts','ch','sh','shch','','y','','e','yu','ya',
}

-- M3 的字体没有西里尔字形，俄语 ID 会变成 ????；这里转成可读拉丁字母。
local function fix_cyr(s)
    if not s:find('[\208\209]') then return s end
    return s:gsub('[\208\209][\128-\191]', function(ch)
        local b1, b2 = string.byte(ch, 1, 2)
        if b1 == 208 then
            if b2 == 129 then return 'Yo' end
            if b2 >= 144 and b2 <= 175 then return CYR_UP[b2 - 143] end
            if b2 >= 176 and b2 <= 191 then return CYR_LO[b2 - 175] end
        elseif b1 == 209 then
            if b2 == 145 then return 'yo' end
            if b2 >= 128 and b2 <= 143 then return CYR_LO[16 + (b2 - 127)] end
        end
        return '?'
    end)
end

-- 队友血条覆盖层（0.12.5）
-- 官方那一栏没有原生开关，只能盖：先用黑底盖掉官方那一条血条，
-- 再在原位画我们的条，左边叠一个这名队友的强化资源图标。
-- 所有尺寸都是 1080p 参考像素 × osc（画布参考高度 / 1080 × 游戏界面缩放），
-- 刻意不跟 CFG.scale 走 —— 一拖 HUD 大小滑块就盖不住官方条了。
local function squad_cover(state)
    local SQ = CFG.squad or {}
    if SQ.enabled == false then return end
    -- TAB 地图 / ESC 菜单期间整块不画（自己的血条会挡住地图）
    if state.squad_hide then return end
    local list = state.players
    if type(list) ~= 'table' or #list == 0 then return end

    -- 注意：now 必须在使用它的任何代码之前声明（诊断日志就栽在这上面）
    local now = tonumber(state.now) or 0

    -- 官方那栏只列「已经落地、有血条」的队友，不含自己；顺序按座位号。
    -- 关键：没落地的人官方不画条，我们也不能画，否则整体错一格。
    local rows = {}
    for i = 1, #list do
        local p = list[i]
        if type(p) == 'table' and not p.is_local then
            local keep = true
            if SQ.require_health ~= false then
                local hp = tonumber(p.health)
                if hp == nil then hp = tonumber(p.health_frac) end
                if hp == nil then
                    -- 0.15.2：已经落地、但现在死了的队友，官方仍然占一行（空条）。
                    -- 以前把整行丢掉 → 下面所有人往上顶一格，空条就贴到别人身上了。
                    if p.life == 'dead' or p.alive == false then
                        keep = true
                        p.__dead_row = true
                    else
                        keep = false
                    end
                end
            end
            if keep then rows[#rows + 1] = p end
        end
    end

    -- 临时诊断：每 3 秒把队友字段打一行，用来确认真实行数/顺序
    if CFG.debug_log and SQ.debug_log then
        local tlog = now - (M3.sq_log_t or -99)
        if tlog > 3 then
            M3.sq_log_t = now
            local parts = {}
            for i = 1, math.min(#list, 6) do
                local q = list[i] or {}
                local tag = (type(q.name) == 'string' and q.name:sub(1, 1) ~= '' and q.name:sub(1, 1) or 'P')
                    .. tostring((tonumber(q.slot) or (i - 1)) + 1)
                parts[#parts + 1] = string.format('[%d]%s %s slot=%s peer=%s loc=%s hp=%s/%s f=%s alive=%s life=%s',
                    i, tag, tostring(q.name),
                    tostring(q.slot), tostring(q.peer), tostring(q.is_local),
                    tostring(q.health), tostring(q.health_max), tostring(q.health_frac),
                    tostring(q.alive), tostring(q.life))
            end
            if M3.log then
                M3.log(string.format('squad rows: draw=%d | %s', #rows, table.concat(parts, ' | ')))
            end
        end
    end
    if #rows == 0 then return end
    -- 0.14.2 修：官方队友栏是**降序**（最后加入的在最上面，自己在最下面）。
    -- 之前升序排 → 三行正好上下颠倒：最下面那行（D1=Dee）画成了 MmmBerr 的血。
    -- 依据：官方标签 M4/O2/D1 = 名字首字母 + 加入序号，MmmBerr 是第 4 个加入。
    table.sort(rows, function(a, b)
        return (tonumber(a.slot) or 0) > (tonumber(b.slot) or 0)
    end)

    local dt = now - (M3.sq_now or now)
    if dt < 0 or dt > 0.5 then dt = 0 end
    M3.sq_now = now

    local ref_h = tonumber(SQ.ref_h) or 1080
    local osc = (M3.sh / ref_h) * (tonumber(SQ.ui_scale) or 1)
    if not (osc > 0) then return end

    local bar_x   = (tonumber(SQ.bar_x) or 57) * osc
    local bar_w   = (tonumber(SQ.bar_w) or 112) * osc
    local bar_h   = (tonumber(SQ.bar_h) or 4.6) * osc
    local pitch   = (tonumber(SQ.pitch) or 37.1) * osc
    local bottom  = (tonumber(SQ.bottom) or 150) * osc   -- 最低队友那行（官方 P1）的上沿
    local y_off   = (tonumber(SQ.offset_y) or 0) * osc   -- 内部保留，默认 0
    bottom = bottom + y_off
    if not M3.sq_geom_logged and M3.log then
        M3.sq_geom_logged = true
        M3.log(string.format(
            'squad geom: sh=%.0f ui_scale=%.3f osc=%.3f raw_x=%.2f raw_w=%.2f raw_pitch=%.2f raw_bottom=%.2f off=%.2f | x=%.1f w=%.1f pitch=%.1f bottom=%.1f rows=%d',
            M3.sh, tonumber(SQ.ui_scale) or 1, osc,
            tonumber(SQ.bar_x) or 57, tonumber(SQ.bar_w) or 112, tonumber(SQ.pitch) or 37.1, tonumber(SQ.bottom) or 150, tonumber(SQ.offset_y) or 0,
            bar_x, bar_w, pitch, bottom, #rows))
    end
    local icon    = (tonumber(SQ.icon) or 25) * osc
    local icon_x  = (tonumber(SQ.icon_x) or 16) * osc
    local lift    = (tonumber(SQ.icon_lift) or 6) * osc
    local cover   = (tonumber(SQ.cover) or 2) * osc
    local segs    = tonumber(SQ.segs) or 0
    local seg_gap = (tonumber(SQ.seg_gap) or 3) * osc

    M3.sq = M3.sq or {}
    local c_white = { 255, 255, 255 }
    local c_cyan  = { 154, 221, 235 }
    local c_lime  = { 196, 228, 72 }
    local c_red   = { 208, 48, 38 }
    local c_bg    = { 24, 26, 26 }
    local c_orange = { 242, 142, 23 }

    for i = 1, #rows do
        local p = rows[i]
        local by = M3.sh - bottom - (#rows - i) * pitch   -- 血条上沿
        if by > -pitch and by < M3.sh then

            -- ① 黑底：整条盖掉官方血条（尺寸与对齐坐标分毫不差，严禁改动）
            rect(bar_x - cover, by - cover, bar_w + cover * 2, bar_h + cover * 2,
                 { 0, 0, 0 }, 255)

            -- ② 显示值追赶：掉血快、回血慢 + 统一受击瞬闪与白色残影
            local frac = tonumber(p.health_frac)
            if not frac then
                local hp, mx = tonumber(p.health), tonumber(p.health_max)
                frac = (hp and mx and mx > 0) and (hp / mx) or 0
            end
            frac = math.max(0, math.min(1, frac))
            if p.alive == false or (p.life and p.life ~= 'alive') then frac = 0 end

            local key = tostring(p.peer or p.slot or i)
            local st = M3.sq[key]
            if not st or st.w ~= bar_w then
                st = { shown = frac, trail = frac, w = bar_w }
                M3.sq[key] = st
            end
            if st.shown > frac then
                st.shown = frac
            elseif st.shown < frac then
                st.shown = math.min(frac, st.shown + (tonumber(SQ.hp_up) or 0.58) * dt)
            end
            local now_sq = tonumber(state.now) or 0
            if frac < (st.last or frac) - 0.001 then
                st.hold = now_sq + (tonumber(SQ.trail_hold) or 0.16)
                st.hit_flash = now_sq
            end
            st.last = frac
            if frac >= (st.trail or 0) then
                st.trail = frac
            elseif now_sq > (st.hold or 0) then
                st.trail = math.max(st.shown, (st.trail or frac) - (tonumber(SQ.trail_hz) or 0.8) * dt)
            end
            local dead_or_low = (frac <= 0.30) or (p.alive == false) or (p.life and p.life ~= 'alive')
            local flash = st.hit_flash and (now_sq - st.hit_flash) < 0.085

            -- ③ TD2 视觉：左侧黄绿竖双线状态轨 + 10 格白块（掉血泛暗红）+ 底部青白细线
            local rail_col = dead_or_low and c_red or c_lime
            rect(bar_x - cover - 4 * osc, by - cover, math.max(1, 1.6 * osc), bar_h + cover * 2, rail_col, 240)
            rect(bar_x - cover - 1.8 * osc, by - cover, math.max(1, 1.2 * osc), bar_h + cover * 2, rail_col, 165)

            local seg_n = 10
            local sgap = math.max(1, 1.6 * osc)
            local ggap = sgap * 2.1
            local sw2 = (bar_w - 8 * sgap - ggap) / seg_n
            for k = 1, seg_n do
                local sx2 = bar_x + (k - 1) * (sw2 + sgap) + (k > 5 and (ggap - sgap) or 0)
                local sf = math.max(0, math.min(1, st.shown * seg_n - (k - 1)))
                local gf = math.max(0, math.min(1, (st.trail or st.shown) * seg_n - (k - 1)))
                local lost = (gf > sf) or dead_or_low
                rect(sx2, by, sw2, bar_h, lost and c_red or c_bg, lost and 155 or 210)
                if SQ.trail ~= false and gf > sf + 0.01 then
                    rect(sx2 + sw2 * sf, by, sw2 * (gf - sf), bar_h, c_white, 235)
                end
                if sf > 0 then
                    rect(sx2, by, sw2 * sf, bar_h, flash and c_red or (dead_or_low and c_red or c_white), 250)
                end
            end
            rect(bar_x, by + bar_h + 0.5 * osc, bar_w, math.max(1, 1.3 * osc), dead_or_low and c_red or c_cyan, 235)

            -- ④ 左侧 1px 细竖分隔线 + 强化资源图标（低血/阵亡泛微橙底框提示）
            local b, bsrc = nil, nil
            local slot = tonumber(p.slot)
            local peer = p.peer ~= nil and tostring(p.peer) or nil
            if type(state.boosters) == 'table' then
                if peer then
                    for _, r in ipairs(state.boosters) do
                        if r.peer ~= nil and tostring(r.peer) == peer then
                            b, bsrc = tonumber(r.booster), 'peer'
                            break
                        end
                    end
                end
                if not b and slot then
                    for _, r in ipairs(state.boosters) do
                        if tonumber(r.seat) == slot + 1 then b, bsrc = tonumber(r.booster), 'seat+1' break end
                    end
                end
                if not b and slot then
                    for _, r in ipairs(state.boosters) do
                        if tonumber(r.seat) == slot then b, bsrc = tonumber(r.booster), 'seat' break end
                    end
                end
            end
            if not b then b, bsrc = tonumber(p.booster), 'player' end
            if not M3.sqb then M3.sqb = {} end
            local sqb = M3.sqb
            if sqb[key] ~= tostring(b) .. '/' .. tostring(bsrc) then
                sqb[key] = tostring(b) .. '/' .. tostring(bsrc)
                if M3.log then
                    M3.log(string.format('squad booster: %s slot=%s peer=%s -> b=%s src=%s',
                        tostring(p.name), tostring(slot), tostring(peer), tostring(b), tostring(bsrc)))
                end
            end
            local ix = icon_x
            local iy = by - pitch + bar_h - lift
            if b and b >= 1 and b <= 20 and num(ix) and num(iy) then
                if dead_or_low then
                    rect(ix - 1 * osc, iy - 1 * osc, icon + 2 * osc, icon + 2 * osc, c_orange, 125)
                end
                rect(ix + icon + 2 * osc, iy, math.max(1, 1 * osc), icon, c_white, 130)
                local ok = pcall(M3.canvas.image, M3.canvas,
                    'mods/local/division_hud/img/b' .. tostring(b), ix, iy, icon, icon)
                M3.ri = M3.ri + 1
                M3.pri = M3.pri + 1
                if not ok then M3.rfail = (M3.rfail or 0) + 1 end
            end
        end
    end
end

-- 网络延迟：左侧正中，和主 HUD 同一套字体/描边/黑底。
-- 主机：列出所有队友 RTT；非主机：只显示自己到主机的 RTT。
-- 数据来自 Stingray：Network.peer_id / GameSession.peers / game_session_host / Network.ping（秒）。
-- Read the current topology once per sample and share it across team features.
local TeamNet = {}
do
    local function invoke(api, method, ...)
        local fn = api[method]
        if type(fn) == 'function' then return fn(...) end
    end

    function TeamNet.call(api, method, ...)
        if type(api) ~= 'table' then return nil end
        local ok, value = pcall(invoke, api, method, ...)
        if ok then return value end
    end

    function TeamNet.peer_key(peer)
        if type(peer) == 'string' and peer ~= '' then return peer end
        if type(peer) == 'userdata' then
            local ok, key = pcall(tostring, peer)
            if ok and key ~= '' then return key end
        end
    end

    function TeamNet.capture()
        local sr = rawget(_G, 'stingray') or rawget(_G, 's3d')
        local n = type(sr) == 'table' and sr.Network
        local gs = type(sr) == 'table' and sr.GameSession
        if type(n) ~= 'table' or type(gs) ~= 'table' then return nil, false end
        local session = TeamNet.call(n, 'game_session')
        local session_type = type(session)
        if session_type ~= 'userdata' and session_type ~= 'number' and session_type ~= 'string' then
            return nil, true
        end
        if session == '' or (session_type == 'number' and not (session > 0 and session < math.huge)) then
            return nil, true
        end
        if TeamNet.call(gs, 'in_session', session) ~= true then return nil, true end
        local mine = TeamNet.peer_key(TeamNet.call(n, 'peer_id'))
        local host = TeamNet.peer_key(TeamNet.call(gs, 'game_session_host', session))
        local peers = TeamNet.call(gs, 'peers', session)
        if not mine or not host or type(peers) ~= 'table' then return nil, true end
        local by_key, order = {}, {}
        for _, peer in ipairs(peers) do
            local key = TeamNet.peer_key(peer)
            if not key then return nil, true end
            if not by_key[key] then
                by_key[key] = peer
                order[#order + 1] = key
            end
        end
        -- During a join the host can arrive before the peer list.
        if host ~= mine and not by_key[host] then return nil, true end
        return { network = n, gs = gs, session = session, mine = mine, host = host,
            peers = by_key, order = order }, true
    end

    function TeamNet.same(a, b)
        if not a or not b or a.session ~= b.session or a.network ~= b.network or a.gs ~= b.gs
            or a.mine ~= b.mine or a.host ~= b.host or #a.order ~= #b.order then return false end
        for _, key in ipairs(b.order) do
            if not a.peers[key] then return false end
        end
        return true
    end
end

local function lat_first_char(s)
    s = tostring(s or '')
    local b = s:byte(1)
    if not b then return '' end
    local n = 1
    if b >= 240 then n = 4 elseif b >= 224 then n = 3 elseif b >= 192 then n = 2 end
    return s:sub(1, n)
end

-- 用官方那套「名字首字 + 编号」标签，并按官方行序（slot 降序）排。
local function lat_player_tag(p, fallback)
    local initial = type(p) == 'table' and lat_first_char(p.name) or ''
    if initial == '' or initial == '?' then initial = 'P' end
    local slot = type(p) == 'table' and tonumber(p.slot) or nil
    return initial .. tostring(slot and (slot + 1) or (fallback or 1))
end

local function team_latency(scope, players)
    local local_host = scope.host == scope.mine
    local meta, rows = {}, {}
    for _, p in ipairs(players or {}) do
        local key = type(p) == 'table' and TeamNet.peer_key(p.peer)
        if key then meta[key] = p end
    end
    for _, key in ipairs(scope.order) do
        if key ~= scope.mine and (local_host or key == scope.host) then
            local p = meta[key]
            local sec = TeamNet.call(scope.network, 'ping', key)
            local ms = type(sec) == 'number' and sec > 0 and sec < 60 and math.floor(sec * 1000 + 0.5)
            rows[#rows + 1] = { label = lat_player_tag(p, #rows + 1),
                slot = p and tonumber(p.slot) or -1, ms = ms or nil }
        end
    end
    table.sort(rows, function(a, b)
        if a.slot == b.slot then return a.label < b.label end
        return a.slot > b.slot
    end)
    return { local_host = local_host, rows = rows }
end

local function latency_panel(state)
    local C = CFG.latency or {}
    local pos = C.pos or 'safe'
    local latency = state.latency
    if C.enabled == false or pos == 'off' or not latency then return end

    local s = M3.s
    local size = (tonumber(C.size) or 13) * s
    local gap = math.max((tonumber(C.gap) or 17) * s, size * 1.35)
    local x = (tonumber(C.x) or 18) * s
    local lines = {}
    if latency.local_host then
        if #latency.rows == 0 then
            lines[#lines + 1] = { text = 'NO SQUAD', color = { 170, 180, 190 } }
        else
            for _, row in ipairs(latency.rows) do
                local ms = row.ms
                local col = { 220, 228, 236 }
                if ms ~= nil then
                    if ms <= 90 then col = { 112, 226, 145 }
                    elseif ms <= 180 then col = { 250, 207, 96 }
                    else col = { 255, 112, 105 } end
                end
                lines[#lines + 1] = {
                    text = string.format('%s   %s', row.label, ms and (tostring(ms) .. ' ms') or '--'),
                    color = col,
                }
            end
        end
    else
        local row = latency.rows[1]
        local ms = row and row.ms or nil
        local col = { 220, 228, 236 }
        if ms ~= nil then
            if ms <= 90 then col = { 112, 226, 145 }
            elseif ms <= 180 then col = { 250, 207, 96 }
            else col = { 255, 112, 105 } end
        end
        lines[#lines + 1] = { text = (ms and (tostring(ms) .. ' ms') or '--'), color = col }
    end
    local h = (#lines - 1) * gap + size + 12 * s
    local y0
    if pos == 'top_left' then
        y0 = 18 * s
    elseif pos == 'mid_left' then
        y0 = M3.sh * (tonumber(C.y) or 0.5) - h * 0.5
    else
        -- Default safe slot: cleanly between mid-left Objective Tracker list and bottom-left squad/boosters.
        y0 = math.max(18 * s, M3.sh * 0.68 - h)
    end
    for i, line in ipairs(lines) do
        text(line.text, x, y0 + (i - 1) * gap, size, line.color, 245)
    end
end

-- 载具血条：正在开哪辆就只画哪辆。
-- 车型由 main.lua 判（车体 batched 的 f[15] ≈ 8000 = FRV，否则坦克）。
-- 位置照 DRIVER HUD：FRV 锚点 0.714 / 0.90；坦克水平居中、离底 155 px。
-- 配色 / 描边 / 白帽用我们自己的（橙色系 + 黑框 + 两端刻度）。
local function vehicle_bar(state)
    local V = CFG.vehicle or {}
    if V.enabled == false then return end
    local v = state.vehicle
    if type(v) ~= 'table' or not v.active then return end
    local hp, mx = tonumber(v.hp), tonumber(v.max)
    if not hp or not mx or mx <= 0 then return end
    local s = M3.s
    local tank = (v.kind == 'TANK')
    local vw, vh, cx, cy
    if tank then
        vw, vh = (V.tank_w or 300) * s, (V.tank_h or 16) * s
        cx = M3.sw * 0.5
        cy = M3.sh - (V.tank_bottom or 155) * s
    else
        vw, vh = (V.w or 260) * s, (V.h or 12) * s
        cx = M3.sw * (V.x or 0.714)
        cy = M3.sh * (V.y or 0.90)
    end
    local vx, vy = cx - vw * 0.5, cy - vh * 0.5
    if vx + vw < 0 or vx > M3.sw or vy + vh < 0 or vy > M3.sh then return end

    local frac = hp / mx
    if frac < 0 then frac = 0 elseif frac > 1 then frac = 1 end
    local col = { 240, 244, 239 }
    if frac <= 0.5 then
        col = { 255, 96, 83 }
    elseif frac <= 0.75 then
        col = { 255, 205, 83 }
    end

    rect(vx - 2 * s, vy - 2 * s, vw + 4 * s, vh + 4 * s, { 0, 0, 0 }, 240)
    rect(vx, vy, vw, vh, { 20, 26, 32 }, 230)
    if frac > 0 then rect(vx, vy, vw * frac, vh, col, 245) end
    rect(vx + vw - 2 * s, vy, 2 * s, vh, { 244, 255, 255 }, 235)
    local th = math.max(3, vh * 0.55)
    rect(vx - 4 * s, vy + vh * 0.5 - th * 0.5, 2 * s, th, { 244, 255, 255 }, 220)
    rect(vx + vw + 2 * s, vy + vh * 0.5 - th * 0.5, 2 * s, th, { 244, 255, 255 }, 220)
    if V.label ~= false then
        text(string.format('%s %d / %d', tank and 'TANK' or 'VEHICLE',
            math.floor(hp + 0.5), math.floor(mx + 0.5)),
            vx, vy - 14 * s, 11 * s, { 235, 240, 250 }, 240)
    end
end

-- [1.0.38] 肩射准星：空心圆 + 3px 描边（中心点和左右短横线已按用户要求去掉）
local function ring(x, y, r, th, c, a)
    local seg = 24
    local px, py = x + r, y
    for i = 1, seg do
        local ang = (i / seg) * math.pi * 2
        local nx, ny = x + math.cos(ang) * r, y + math.sin(ang) * r
        line(px, py, nx, ny, th, c, a)
        px, py = nx, ny
    end
end

local function reticle(state)
    local R = CFG.ret
    if not R or R.enabled == false then return end
    if not state.ret_on then return end
    local ax = tonumber(state.ret_x) or tonumber(state.cross_x)
    local ay = tonumber(state.ret_y) or tonumber(state.cross_y)
    if not (ax and ay) then return end
    local s  = M3.s
    local x, y = ax * M3.px, ay * M3.py
    local r  = (tonumber(R.r) or 7.7) * s
    local th = math.max(1, (tonumber(R.thick) or 2) * s)
    local c  = R.color or { 255, 128, 0 }
    local a  = tonumber(R.alpha) or 230
    -- 描边：先在底下画一圈更粗的暗色环，橘色环压在上面，两侧各露出 3px
    local ow = (tonumber(R.outline) or 3) * s
    if ow > 0 then
        ring(x, y, r, th + ow * 2, R.outline_color or { 0, 0, 0 }, tonumber(R.outline_alpha) or 150)
    end
    ring(x, y, r, th, c, a)
    local d = (tonumber(R.dot) or 0) * s
    if d >= 1 then
        rect(x - d * 0.5, y - d * 0.5, d, d, c, a)
    end
    -- 1.0.40 临时对照：在 aim().screen 的位置画一个细白圈，用来判断两个候选点的偏差
    if R.debug_screen and state.cross_x and state.cross_y then
        ring(tonumber(state.cross_x) * M3.px, tonumber(state.cross_y) * M3.py, 3 * s, math.max(1, 1 * s),
            { 255, 255, 255 }, 220)
    end
end

-- [1.0.69] 画布拆两层：
--   慢层（主画布，layer = m3_layer - 2）：血条、战备图标、G/V、补给格、载具条。
--     数据变了立刻画，最多 30Hz；HUD 整块跟着准星移动时也立刻重画，避免和快层错位。
local function draw_waist_geometry(state, layout)
    Waist.geometry(state, layout)
    vehicle_bar(state)
end

local function draw_waist_labels(state, G)
    Waist.labels(state, G)
    -- Hub 0.6 buff / booster（底部一行，最多 4 条）
    local b = state.buffs
    if type(b) == 'table' then
        local parts = {}
        if b.booster and b.booster ~= '' then parts[#parts + 1] = b.booster end
        for i = 1, math.min(#(b.effects or {}), 4) do
            local e = b.effects[i]
            local s2 = tostring(e.label or '')
            if e.left and e.left > 0 then s2 = s2 .. string.format(' %.0fs', e.left) end
            parts[#parts + 1] = s2
        end
        if #parts > 0 then
            text(table.concat(parts, '  ·  '), G.x, G.bottom + 5 * G.s, 12 * G.s, { 200, 220, 255 })
        end
    end

end

local function hitmarker(state)
    if CFG.hitmarker == false then return end
    local hm = state.hitm
    if type(hm) ~= 'table' or not hm.t0 then return end
    local now = tonumber(state.now) or 0
    local kind = hm.kind or 'hit'
    -- 2.8.7 (v2 TD2 5-level hitmarker with punchier kill/weakspot/head impact): kill > head > weakspot > armor > hit
    local dur = kind == 'kill' and 0.40
        or (kind == 'head' and 0.26
        or (kind == 'weakspot' and 0.36
        or (kind == 'armor' and 0.20 or 0.18)))
    local age = now - hm.t0
    if age < 0 or age >= dur then return end

    -- 2.8.5: Dual-mode hitmarker anchor: 'fixed' (true screen center, default) | 'reticle' (dynamic crosshair).
    local cx, cy
    if (CFG.hitmarker_anchor or 'fixed') == 'reticle' then
        local ax = tonumber(state.ret_x) or tonumber(state.cross_x) or (M3.sw * 0.5 / M3.px)
        local ay = tonumber(state.ret_y) or tonumber(state.cross_y) or (M3.sh * 0.5 / M3.py)
        cx, cy = ax * M3.px, ay * M3.py
    else
        cx, cy = M3.sw * 0.5, M3.sh * 0.5
    end
    local s = M3.s
    local k = age / dur
    local ease = 1 - (1 - k) ^ 3
    local alpha = math.floor(255 * (1 - k * k))
    if alpha <= 0 then return end
    local dark = { 8, 10, 14 }
    local oa = math.floor(alpha * 0.36) -- Minimalist hairline backing for crisp white-screen contrast

    -- 4-way outer hairline reticle flash (0.12s on hit/kill/head)
    if age < 0.12 and (kind == 'hit' or kind == 'kill' or kind == 'head') then
        local fc = kind == 'kill' and { 195, 56, 72 } or (kind == 'head' and { 255, 255, 255 } or { 185, 60, 76 })
        local fa = math.floor(215 * (1 - age / 0.12))
        local r0, rl = 16 * s, 4.8 * s
        for _, dir in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
            local ox1, oy1 = cx + dir[1] * r0, cy + dir[2] * r0
            local ox2, oy2 = cx + dir[1] * (r0 + rl), cy + dir[2] * (r0 + rl)
            line(ox1, oy1, ox2, oy2, math.max(1.2, 1.8 * s), dark, math.floor(fa * 0.35))
            line(ox1, oy1, ox2, oy2, math.max(1, 1.15 * s), fc, fa)
        end
    end

    if kind == 'weakspot' then
        -- 2.8.7 punchier minimalist tapered diamond yellow X #E6BE52 (crisp snap pop, airy center)
        local ycol = { 230, 190, 82 }
        local pop = k < 0.16 and (1.28 - 0.28 * (k / 0.16)) or math.max(0.58, 1 - 0.42 * ((k - 0.16) / 0.84))
        local r_in = 3.2 * s * pop
        local r_mid = 8.0 * s * pop
        local r_out = 13.6 * s * pop
        local half_w = 1.65 * s * pop
        local tip_w = 0.26 * s * pop
        local d = 0.70710678
        for _, sx in ipairs({ -1, 1 }) do
            for _, sy in ipairs({ -1, 1 }) do
                local ux, uy = sx * d, sy * d
                local px, py = -uy, ux
                -- Whisper-thin low-alpha shadow backing
                local ol_m = half_w + 0.50 * s
                M3.triangle(cx + ux * (r_in - 0.35 * s), cy + uy * (r_in - 0.35 * s),
                    cx + ux * r_mid + px * ol_m, cy + uy * r_mid + py * ol_m,
                    cx + ux * (r_out + 0.45 * s), cy + uy * (r_out + 0.45 * s), dark, oa)
                M3.triangle(cx + ux * (r_in - 0.35 * s), cy + uy * (r_in - 0.35 * s),
                    cx + ux * r_mid - px * ol_m, cy + uy * r_mid - py * ol_m,
                    cx + ux * (r_out + 0.45 * s), cy + uy * (r_out + 0.45 * s), dark, oa)
                local tx1, ty1 = cx + ux * r_in, cy + uy * r_in
                local mx1, my1 = cx + ux * r_mid + px * half_w, cy + uy * r_mid + py * half_w
                local mx2, my2 = cx + ux * r_mid - px * half_w, cy + uy * r_mid - py * half_w
                local ox1, oy1 = cx + ux * r_out + px * tip_w, cy + uy * r_out + py * tip_w
                local ox2, oy2 = cx + ux * r_out - px * tip_w, cy + uy * r_out - py * tip_w
                M3.triangle(tx1, ty1, mx1, my1, ox1, oy1, ycol, alpha)
                M3.triangle(tx1, ty1, mx2, my2, ox2, oy2, ycol, alpha)
            end
        end
        return
    end

    local inner, len, th, c
    local kill_pop = (kind == 'kill') and (k < 0.22 and (1.38 - 0.38 * (k / 0.22)) or 1.0) or 1.0
    if kind == 'kill' then
        inner = (5.0 + 4.8 * ease) * s * kill_pop
        len = 12.2 * s * kill_pop
        th = math.max(2.0, 2.9 * s * (0.9 + 0.1 * kill_pop))
        c = { 216, 52, 64 } -- #D83440 punchier TD2 kill crimson
    elseif kind == 'head' then
        local hpop = k < 0.18 and (1.22 - 0.22 * (k / 0.18)) or 1.0
        inner = (4.6 + 3.2 * ease) * s * hpop
        len = 10.8 * s * hpop
        th = math.max(1.5, 2.2 * s)
        c = { 223, 67, 61 } -- #DF433D
    elseif kind == 'armor' then
        inner = (4.6 + 2.5 * ease) * s
        len = 7.0 * s
        th = math.max(1.1, 1.5 * s)
        c = { 115, 175, 173 } -- #73AFAD
    else
        inner = (4.2 + 2.2 * ease) * s
        len = 7.8 * s
        th = math.max(1.0, 1.5 * s)
        c = { 185, 60, 76 } -- #B93C4C
    end

    local d = 0.70710678
    for _, sx in ipairs({ -1, 1 }) do
        for _, sy in ipairs({ -1, 1 }) do
            local x1 = cx + sx * inner * d
            local y1 = cy + sy * inner * d
            local x2 = cx + sx * (inner + len) * d
            local y2 = cy + sy * (inner + len) * d
            -- Ultra-thin low-alpha shadow backing prevents washout without chunky dark borders
            line(x1, y1, x2, y2, th + 1.0 * s, dark, oa)
            line(x1, y1, x2, y2, th, c, alpha)
            -- 2.8.7: Crisp 0.06s pure-white inner flash core on headshot
            if kind == 'head' and age < 0.06 then
                local ha = math.floor(255 * (1 - age / 0.06))
                line(x1, y1, x2, y2, math.max(1.0, 1.15 * s), { 255, 255, 255 }, ha)
            end
        end
    end

    if kind == 'kill' then
        -- 2 crisp inner burst ticks (pure white first 0.10s, then tactical amber-orange #E98231)
        local tcol = age < 0.10 and { 255, 248, 232 } or { 233, 130, 49 }
        local ta = math.floor(alpha * (age < 0.10 and 1.0 or 0.92))
        local ty = cy
        for _, sx in ipairs({ -1, 1 }) do
            line(cx + sx * 4.0 * s * kill_pop, ty, cx + sx * 8.4 * s * kill_pop, ty,
                math.max(1.1, 1.45 * s), tcol, ta)
        end
        -- Restrained 0.18s radial shock ring (alpha <= 160)
        if age < 0.18 then
            local rk = age / 0.18
            local re = 1 - (1 - rk) ^ 2
            local rr = (14.5 + 17.5 * re) * s
            local ra = math.floor(160 * (1 - rk * rk))
            if ra > 0 then
                local segs = 16
                local px, py
                for step = 0, segs do
                    local ang = (step / segs) * 2 * math.pi
                    local nx = cx + math.cos(ang) * rr
                    local ny = cy + math.sin(ang) * rr
                    if px then
                        line(px, py, nx, ny, math.max(1.0, 1.3 * s), { 255, 230, 200 }, ra)
                    end
                    px, py = nx, ny
                end
            end
        end
    end

    if kind == 'armor' or (kind == 'kill' and hm.armor) then
        local r = (18 + 3 * ease) * s
        local px, py
        local ac = kind == 'kill' and { 226, 138, 43 } or { 115, 175, 173 }
        for step = 0, 5 do
            local ang = 0.25 + step * 0.20
            local nx = cx + math.cos(ang) * r
            local ny = cy + math.sin(ang) * r
            if px then
                line(px, py, nx, ny, math.max(1.5, 2.8 * s), dark, oa)
                line(px, py, nx, ny, math.max(1, 1.8 * s), ac, alpha)
            end
            px, py = nx, ny
        end
    end
end

local function draw_combat(state)
    squad_cover(state)
    latency_panel(state)
    damage(state)

    if CFG.enemy_hp and CFG.enemy_hp.enabled ~= false then
        local list = state.enemies or (state.enemy and { state.enemy })
        if list then
            for i = 1, math.min(2, #list) do
                if list[i] then enemy_card(list[i], state.now, i) end
            end
        end
        hit_pct(state)
    end

    if state.overhead then
        for i = 1, #state.overhead do
            local o = state.overhead[i]
            if o then enemy_card(o, state.now, 4 + i) end
        end
    end

    reticle(state)
    hitmarker(state)
    -- 2.8.8: Unified display typeface (Waist.glyph -> Borda / Rajdhani OFL) + backpack-rail clearance
    if CFG.rangefinder ~= false and not state.ui_open then
        local ar = state.aim_raw
        if type(ar) == 'table' and ar.camera_hit == true then
            local pt = ar.impact or ar.camera_point
            local ori = state.position or ar.camera
            if type(pt) == 'table' and type(ori) == 'table' then
                local px, py, pz = tonumber(pt.x), tonumber(pt.y), tonumber(pt.z)
                local ox, oy, oz = tonumber(ori.x), tonumber(ori.y), tonumber(ori.z)
                if px and py and pz and ox and oy and oz then
                    local dx, dy, dz = px - ox, py - oy, pz - oz
                    local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                    if d > 0.5 and d < 500 then
                        local s = M3.s or 1
                        local lbl = string.format('%.1fM', d)
                        local sz = 10.5 * s
                        local est_w = (Waist and type(Waist.glyph_width) == 'function') and Waist.glyph_width(lbl, sz) or (sz * 3.4)
                        local rx = M3.sw * 0.5 + 32 * s
                        local ry = M3.sh * 0.5 + 14 * s
                        local align = 'left'
                        local lay = M3.LAY
                        if lay and lay.x and lay.y then
                            local rail_top = lay.y - (lay.top_pad or 26 * s) - 8 * s
                            local rail_bot = lay.bottom or (lay.y + 80 * s)
                            if (rx + est_w + 8 * s) > lay.x and ry + sz > rail_top and ry < rail_bot then
                                rx = M3.sw * 0.5 - 32 * s
                                align = 'right'
                            end
                        end
                        Waist.glyph(lbl, rx, ry, sz, { 232, 238, 242 }, 215, align, nil, true)
                    end
                end
            end
        end
    end
end

function M3.waist_label_same(state, g)
    if M3.dirty then return false end
    local Guard = M3.guard
    local fx = M3.effects
    local slot = M3.waist_sig
    if not slot then slot = Guard.pixel_slot(); M3.waist_sig = slot end
    local near_sig = ''
    local np = state.nearest_places
    if type(np) == 'table' then
        for i = 1, 3 do
            local p = np[i]
            if p then
                near_sig = near_sig .. tostring(math.floor((tonumber(p.dist) or -1) + 0.5)) .. ':' .. tostring(p.tag or '') .. '|'
            end
        end
    end
    local strat_sig = tostring(g.shown or 0)
    local sl = state.stratagems
    local now = tonumber(state.now) or 0
    if type(sl) == 'table' then
        for i = 1, math.min(#sl, g.shown or 0) do
            local info = sl[i]
            if info then
                local sfx = fx and fx.slots and fx.slots[i]
                local eta = sfx and sfx.eta
                local cd = tonumber(info.cooldown_left) or 0
                local et = eta and math.floor(math.max(0.1, eta - now) * 10 + 0.5) or 0
                strat_sig = strat_sig .. '|' .. tostring(info.ready) .. ',' .. math.ceil(cd) .. ',' .. et .. ',' .. tostring(info.uses) .. ',' .. tostring(info.icon)
            end
        end
    end
    local buff_sig = ''
    local b = state.buffs
    if type(b) == 'table' then
        buff_sig = tostring(b.booster or '')
        local eff = b.effects
        if type(eff) == 'table' then
            for i = 1, math.min(#eff, 4) do
                local e = eff[i]
                if e then buff_sig = buff_sig .. '|' .. tostring(e.label or '') .. ':' .. math.floor((tonumber(e.left) or 0) + 0.5) end
            end
        end
    end
    local hf = (state.ammo_type == 'heat' and type(state.heat) == 'table')
        and (math.floor((tonumber(state.heat.frac) or 0) * 100 + 0.5) .. (state.heat.locked and 'L' or '') .. tostring(state.heat.sinks or ''))
        or ''
    local kick = fx and fx.shot_kick or 0
    local stim_a = fx and fx.stim_alpha or 0
    local wm_sig = g.mode and (tostring(state.wm_mode or '') .. '|' .. tostring(state.wm_ammo or '') .. '|' .. tostring(state.wm_zero or '')) or ''
    return Guard.same_pixels(slot, 15,
        g.x, g.y, g.s * 100,
        tonumber(state.rounds) or -1, tonumber(state.mags) or -1, tonumber(state.backpack_ammo) or -1,
        tonumber(state.grenades) or -1, tonumber(state.stims) or -1,
        kick * 100, stim_a * 100,
        tostring(CFG.ui_lang or 'bi'), wm_sig, hf, near_sig, strat_sig .. '#' .. buff_sig)
end

function M3.arc_draw(state, g)
    if CFG.throw_arc == false or state.settled == false or not M3.arc then return end
    local Arc = M3.arc
    local strikes = state.strikes
    local has_strikes = (type(strikes) == 'table' and next(strikes) ~= nil)
    local arc_data = state.throw_arc
    -- 2.8.2 (P0 fix): Decouple throw_arc detection from strikes table!
    -- In Lua, `not {}` is false, so checking `not strikes` killed throw arc whenever no strike was active.
    if not arc_data and state.in_mission and not state.ui_open then
        local sr = rawget(_G, 'stingray') or rawget(_G, 's3d')
        local av = state.avatar_unit
        -- 2.8.4 (P0 crash fix): Only invoke Unit animation queries on a real Stingray userdata unit.
        if sr and type(av) == 'userdata' and state.position and state.forward then
            local kind = Arc.detect_throw_kind(sr, av)
            if kind ~= M3.last_throw_kind then
                M3.last_throw_kind = kind
                if M3.log then M3.log('arc: throw_kind=' .. tostring(kind), true) end
            end
            if kind then
                local boost = Arc.armor_boost(state.armor_id, state.throw_boost)
                local lp = Arc.launch_params(kind, state.position, state.forward, state.velocity, boost)
                if lp then
                    local ar = state.aim_raw
                    local ah = (type(ar) == 'table' and ar.camera_hit == true) and (ar.impact or ar.camera_point) or nil
                    arc_data = Arc.sample_arc(lp.origin, lp.velocity, kind, ah, state.position.z, 110)
                end
            end
        end
    end
    local do_compass = (CFG.ground_compass ~= false and state.in_mission and not state.ui_open and type(state.position) == 'table')
    if not has_strikes and not arc_data and not do_compass then return end

    local s = g and g.s or M3.s or 1
    local proj = state.project_fn or M3.project_fn
    if not proj then
        if not M3._noop_proj then M3._noop_proj = function() return nil end end
        proj = M3._noop_proj
    end
    local obs = M3._arc_obs
    if not obs then obs = { { x = 0, y = 0, w = 0, h = 0 }, { x = 0, y = 0, w = 0, h = 0 } }; M3._arc_obs = obs end
    local on = 0
    if g then
        local top_y = g.mode and (g.y - 38 * s) or g.y
        on = 1
        local o1 = obs[1]; if not o1 then o1 = {}; obs[1] = o1 end
        o1.x, o1.y, o1.w, o1.h = g.x, top_y, g.total_w, g.bottom - top_y
        if state.caption and state.caption.alpha and state.caption.alpha > 0.01 then
            local cw = math.max(g.total_w, 340 * s)
            on = 2
            local o2 = obs[2]; if not o2 then o2 = {}; obs[2] = o2 end
            o2.x, o2.y, o2.w, o2.h = g.x + g.total_w - cw, g.bottom + 4 * s, cw, 58 * s
        end
    end
    for i = #obs, on + 1, -1 do obs[i] = nil end

    if not M3._arc_label_fn then
        M3._arc_label_fn = function(str, lx, ly, sz, c, a, align, mw)
            text(str, lx, ly, mw and fit_size(str, sz, mw, sz) or sz, c, a, align)
        end
        M3._arc_caution_fn = function(cx, cy, cw, ch, c, a)
            Materials.paint('td2_caution', cx, cy, cw, ch, c, a)
        end
    end
    local ctx = M3._arc_ctx
    if not ctx then
        ctx = {
            line = line,
            rect = rect,
            glyph = Waist.glyph,
            label = M3._arc_label_fn,
            caution_img = M3._arc_caution_fn,
        }
        M3._arc_ctx = ctx
    end
    ctx.line = line
    ctx.rect = rect
    ctx.glyph = Waist.glyph
    ctx.project = proj
    ctx.scan3d_strikes_live = (M3.scan3d and type(M3.scan3d.strikes_live) == 'function' and M3.scan3d.strikes_live() == true) or false
    ctx.s = s
    ctx.lang = CFG.ui_lang or 'bi'
    if not state.cam_sig and not state.project_fn and M3.get_camera then
        pcall(M3.get_camera)
    end
    ctx.cam_sig = state.cam_sig or M3.cam_sig
    ctx.perf_low = (CFG.perf_preset == 'low')
    ctx.now = tonumber(state.now) or 0
    ctx.me_pos = state.me_pos or state.position
    if has_strikes then
        M3.guard.run('arc_strikes', Arc.draw_strikes, ctx, strikes, obs)
    end
    if arc_data then
        M3.guard.run('arc_throw', Arc.draw_throw, ctx, arc_data, obs)
    end
    if do_compass and type(Arc.draw_compass) == 'function' then
        M3.guard.run('arc_compass', Arc.draw_compass, ctx, state.position, obs, CFG.ui_lang or 'bi')
    end
end

function M3._safe_sub(now, tag, fn, a, b, c)
    local ok, err = pcall(fn, a, b, c)
    if not ok then
        M3.sub_err_t = M3.sub_err_t or {}
        if (M3.sub_err_t[tag] or -99) <= now - 5 then
            M3.sub_err_t[tag] = now
            if M3.log then M3.log('M3: sub-error [' .. tag .. ']: ' .. tostring(err), true) end
        end
    end
end

function M3.hud(state)
    if not M3.canvas or M3.failed then return end
    local perf_on = (CFG.debug_log == true)
    local pt0 = (perf_on and os.clock) and os.clock() or nil
    M3.cam_seq = (M3.cam_seq or 0) + 1 -- 2.8.7: per-render-frame camera cache key (never stalls at 10Hz tick)
    local base = M3.canvas
    M3.hidden = false
    local now = tonumber(state.now) or 0

    M3._safe_sub(now, 'motion', Motion.update, state)
    local ok_g, g = pcall(Waist.layout, state)
    if not ok_g or type(g) ~= 'table' then
        if M3.log then M3.log('M3: layout error: ' .. tostring(g), true) end
        return
    end
    local updated = M3.dirty or M3.slow_x ~= g.x or M3.slow_y ~= g.y
        or M3.slow_s ~= g.s or M3.slow_h ~= g.h or M3.slow_strat_y ~= g.strat_y
        or M3.slow_mode ~= g.mode or M3.slow_pack ~= g.pack or M3.slow_count ~= g.shown
        or (base.commits or 0) == 0
        or now - (M3.static_at or -math.huge) >= 1 / 30
    local waist, target, top = M3.canvas_waist, M3.canvas_target, M3.canvas_top
    local labels_same = not updated and (waist and (waist.commits or 0) > 0) and M3.waist_label_same(state, g)

    -- 2.8.1 (Bug #1 fix): Every canvas & sub-module is isolated with guaranteed finish().
    -- A single failing sub-module NEVER triggers M3.failed=true or M3.drop()!
    if updated then
        local okb = pcall(base.begin, base)
        if okb then
            M3.canvas = base
            M3._safe_sub(now, 'rim', Materials.rim, M3.effects)
            M3._safe_sub(now, 'waist_geom', draw_waist_geometry, state, g)
            pcall(base.finish, base)
            M3.static_at, M3.dirty = now, false
            M3.slow_x, M3.slow_y, M3.slow_s, M3.slow_h = g.x, g.y, g.s, g.h
            M3.slow_mode, M3.slow_pack, M3.slow_count, M3.slow_strat_y = g.mode, g.pack, g.shown, g.strat_y
            M3.waist_label_same(state, g)
        else
            M3.failed = true
            M3.drop()
            return
        end
    end
    if waist and not labels_same then
        local okw = pcall(waist.begin, waist)
        if okw then
            M3.canvas = waist
            M3._safe_sub(now, 'waist_labels', draw_waist_labels, state, g)
            pcall(waist.finish, waist)
        end
    end
    if target and top then
        local okt = pcall(target.begin, target)
        local okp = pcall(top.begin, top)
        if okt and okp then
            M3.canvas = top
            M3._safe_sub(now, 'hologram', Hologram.draw, state, g)
            M3._safe_sub(now, 'warn', Hologram.draw_warning, state, g)
            if M3.scan3d and M3.scan3d.step then
                local want_s3 = (CFG.pulse_3d ~= false) or (CFG.pulse_3d_rings ~= false) or (CFG.holo_pillars ~= false)
                if want_s3 or not M3._scan3d_idle then
                    if not want_s3 then M3._scan3d_idle = true else M3._scan3d_idle = false end
                    M3._safe_sub(now, 'scan3d', M3.scan3d.step, state)
                end
            end
            if M3.pulse and M3.pulse.draw and CFG.pulse_scan ~= false then
                local pfn = state.project_fn or M3.project_fn
                if not pfn then
                    if not M3._noop_proj then M3._noop_proj = function() return nil end end
                    pfn = M3._noop_proj
                end
                M3._safe_sub(now, 'pulse', M3.pulse.draw, state, g, pfn)
            end
            if M3.arc_draw then
                M3._safe_sub(now, 'arc', M3.arc_draw, state, g)
            end
            M3._safe_sub(now, 'comms', comms_subtitle, state, g)
            M3._safe_sub(now, 'combat', draw_combat, state)
        end
        if okt then pcall(target.finish, target) end
        if okp then pcall(top.finish, top) end
    end
    M3.canvas = base
    if perf_on and pt0 then
        local pt1 = os.clock()
        local dt_ms = (pt1 - pt0) * 1000
        local pf = M3._perf
        if not pf then pf = { t = now, frames = 0, sum_ms = 0, max_ms = 0, kb0 = nil }; M3._perf = pf end
        if not pf.kb0 and type(collectgarbage) == 'function' then
            local okk, kb = pcall(collectgarbage, 'count')
            if okk and type(kb) == 'number' then pf.kb0 = kb end
        end
        pf.frames = pf.frames + 1
        pf.sum_ms = pf.sum_ms + dt_ms
        if dt_ms > pf.max_ms then pf.max_ms = dt_ms end
        if now - pf.t >= 10.0 and M3.log then
            local s3_up, s3_bb = 0, 0
            if M3.scan3d and type(M3.scan3d.stats) == 'function' then
                local okst, up, bb = pcall(M3.scan3d.stats, true)
                if okst then s3_up, s3_bb = tonumber(up) or 0, tonumber(bb) or 0 end
            end
            local kb_s = -1
            if pf.kb0 and type(collectgarbage) == 'function' then
                local okk, kb1 = pcall(collectgarbage, 'count')
                if okk and type(kb1) == 'number' then kb_s = (kb1 - pf.kb0) / math.max(0.1, now - pf.t) end
                pf.kb0 = kb1
            end
            local w2s_n = tonumber(M3._stat_w2s) or 0
            local cam_rs = tonumber(M3._stat_cam_rescans) or 0
            M3._stat_w2s, M3._stat_cam_rescans = 0, 0
            M3.log(string.format('perf: preset=%s f=%d avg=%.2fms max=%.2fms w2s=%d rescans=%d s3_up=%d s3_bb=%d gc_kb_s=%.1f',
                tostring(CFG.perf_preset or 'balanced'), pf.frames,
                pf.sum_ms / math.max(1, pf.frames), pf.max_ms,
                w2s_n, cam_rs, s3_up, s3_bb, kb_s), true)
            pf.t, pf.frames, pf.sum_ms, pf.max_ms = now, 0, 0, 0
        end
    end
end

-- 供 main.lua 选择后端使用
local RenderM3 = M3

-- 本文件不 return：构建时与其它源文件拼接，main.lua 直接使用上面的 M3

-- ==================== enemy_names.lua ====================
-- 建筑/设施名字：数据来自游戏本地化（BFV 1.25 的 type->en/zh_hans 表），按 semantic_id 全路径匹配，另存一份末段名做兜底。
-- 名字依据 wiki 核对：Fabricator=构筑者、Bulk Fabricator=巨型构筑者（殖民地任务的重型构筑者）、
-- Shrieker Nest=尖啸虫巢、Spore Spewer=孢子喷涌虫、Automaton Warp Ship 对应光能运输载具。
ENEMY_STRUCT_SEM = {
    ['enemy/v1/automatons/ammunition_stockpile'] = '库存弹药',
    ['ammunition_stockpile'] = '库存弹药',
    ['enemy/v1/automatons/chemicals_backpack'] = '装有化学武器的背包',
    ['chemicals_backpack'] = '装有化学武器的背包',
    ['enemy/v1/automatons/colony_spawner_base'] = '巨型构筑者',
    ['colony_spawner_base'] = '巨型构筑者',
    ['enemy/v1/automatons/command_bunker'] = '指挥碉堡',
    ['command_bunker'] = '指挥碉堡',
    ['enemy/v1/automatons/command_bunker_side'] = '指挥碉堡 防护墙',
    ['command_bunker_side'] = '指挥碉堡 防护墙',
    ['enemy/v1/automatons/command_bunker_top'] = '指挥碉堡',
    ['command_bunker_top'] = '指挥碉堡',
    ['enemy/v1/automatons/emplacement_hmg'] = '机器人 营地重机枪',
    ['emplacement_hmg'] = '机器人 营地重机枪',
    ['enemy/v1/automatons/emplacement_mg'] = '机器人 营地机枪',
    ['emplacement_mg'] = '机器人 营地机枪',
    ['enemy/v1/automatons/grinder'] = '生物处理器',
    ['grinder'] = '生物处理器',
    ['enemy/v1/automatons/landed_dropship'] = '停机运输舰',
    ['landed_dropship'] = '停机运输舰',
    ['enemy/v1/automatons/spawner_factory_conscript_airborne'] = '构筑者',
    ['spawner_factory_conscript_airborne'] = '构筑者',
    ['enemy/v1/automatons/spawner_factory_conscript_assault'] = '构筑者',
    ['spawner_factory_conscript_assault'] = '构筑者',
    ['enemy/v1/automatons/spawner_factory_conscript_base'] = '构筑者',
    ['spawner_factory_conscript_base'] = '构筑者',
    ['enemy/v1/automatons/spawner_factory_conscript_phalanx'] = '构筑者',
    ['spawner_factory_conscript_phalanx'] = '构筑者',
    ['enemy/v1/automatons/spawner_factory_conscript_standard'] = '构筑者',
    ['spawner_factory_conscript_standard'] = '构筑者',
    ['enemy/v1/illuminate/canister'] = '光能族爆炸筒',
    ['canister'] = '光能族爆炸筒',
    ['enemy/v1/illuminate/harvester'] = '猎杀器',
    ['harvester'] = '猎杀器',
    ['enemy/v1/illuminate/illuminate_dropship'] = '光能运输舰',
    ['illuminate_dropship'] = '光能运输舰',
    ['enemy/v1/illuminate/mothership'] = '统御舰',
    ['mothership'] = '统御舰',
    ['enemy/v1/illuminate/turret_01'] = '光能炮塔',
    ['turret_01'] = '光能炮塔',
    ['enemy/v1/illuminate/turret_tactical_obj'] = '光能炮塔',
    ['turret_tactical_obj'] = '光能炮塔',
    ['enemy/v1/neutral/power_generator'] = '发电机',
    ['power_generator'] = '发电机',
    ['enemy/v1/terminids/bug_fog_generator'] = '孢子喷涌虫',
    ['bug_fog_generator'] = '孢子喷涌虫',
    ['enemy/v1/terminids/bug_fog_generator_large'] = '孢子喷涌虫',
    ['bug_fog_generator_large'] = '孢子喷涌虫',
    ['enemy/v1/terminids/bug_fog_generator_tcs'] = '孢子喷涌虫TCS',
    ['bug_fog_generator_tcs'] = '孢子喷涌虫TCS',
    ['enemy/v1/terminids/bug_larva_container_backpack'] = '幼虫储存器',
    ['bug_larva_container_backpack'] = '幼虫储存器',
    ['enemy/v1/terminids/bug_spawner_shrieker'] = '尖啸虫巢',
    ['bug_spawner_shrieker'] = '尖啸虫巢',
    ['enemy/v1/terminids/central_core_drill_01'] = '“虫窝破裂者”钻机',
    ['central_core_drill_01'] = '“虫窝破裂者”钻机',
    ['enemy/v1/terminids/spore_lung'] = '孢肺',
    ['spore_lung'] = '孢肺',
    -- 2026-11-16 按 wiki 补：玩家常规武器能打出伤害的建筑（短名匹配，猜不中无副作用）
    ['embryo_01'] = '虫卵',
    ['blocking_chunk'] = '岩块',
    ['bug_spawner_stalker'] = '追猎虫巢',
    ['stalker_lair'] = '追猎虫巢',
    ['infested_tower'] = '虫巢高塔',
    ['mutated_egg'] = '变异卵',
    ['mutated_eggs'] = '变异卵',
    ['gunship_facility'] = '炮艇工厂',
    ['mortar_emplacement'] = '迫击炮营地',
    ['anti_air_emplacement'] = '防空炮',
    ['emplacement_aa'] = '防空炮',
    ['monolith'] = '巨石',
    ['lightning_spire'] = '闪电尖塔',
    ['gazer_spire'] = '凝视者尖塔',
    ['grounded_warp_ship'] = '登陆战舰',
    ['warp_gateway'] = '传送门',
    ['cannon_turret'] = '加农炮塔',
    ['bunker_turret'] = '碉堡炮塔',
    ['automaton_turret'] = '机器人炮塔',
}

ENEMY_TAG_ZH = {
    ['Shrieker Nest'] = '尖啸虫巢',
    ['Spore Spewer'] = '孢子喷涌虫',
    ['Bug Nest'] = '虫巢',
    ['Fabricator'] = '机器人构筑者',
    ['Mega Fabricator'] = '巨型构筑者',
    ['Gunship Fabricator'] = '炮艇构筑者',
    ['Cannon Turret'] = '加农炮台',
    ['Anti-Air Turret'] = '防空炮台',
    ['Bio-Processor'] = '生物处理器',
    ['Illuminate Shuttle'] = '光能穿梭机',
    ['Stratagem Jammer'] = '感知干扰器',
    ['Detector Tower'] = '探测塔',
    ['Monolith'] = '巨石',
    ['Tesla Tower'] = '光能特斯拉塔',
    ['Laser Turret'] = '光能激光炮台',
    ['Command Bunker'] = '指挥地堡',
}
-- 敌人类型中文名：取自 BFV Kill Feedback 的 zh_hans 表（与 Enemy HP HUD 同源）
-- 键 = Data Hub entity.type（16 位十六进制），值 = 简体中文名
local ENEMY_ZH = {
    ['0002BA767DF856F3'] = '劫掠者',
    ['08E6FFC2474287BD'] = '监视者',
    ['09FE0BE51A23396C'] = '惑乱者',
    ['0AB7B92B131C228C'] = '钻地强袭虫',
    ['0ADC9F9173AD8E1D'] = '无票者',
    ['10081ACEF6163EF6'] = '腐蚀武斗虫',
    ['137988CEA16458F7'] = '巨型碾压者',
    ['16023E554FEE830E'] = '坦克车体·机枪',
    ['1897BDD32105D2DC'] = '巨型炙焰者',
    ['19E18B46EC55D94A'] = '刺魟',
    ['1A7FCDFF98C664B0'] = '强袭虫',
    ['1E66EE1F6F7FD00E'] = '巨型抹煞者',
    ['1F0A91729C0004E0'] = '孢子追猎虫',
    ['20B9C7734DAEAD65'] = '证真者',
    ['215CE160A17BE4CD'] = '喷气机械统帅',
    ['257D805CAA7E10C0'] = '霰弹枪步兵',
    ['282EB766C1FFA6A1'] = '炮舰',
    ['2C1A7790C435FD67'] = '机枪阵地',
    ['2CF3488C4845F8BD'] = '重型加农炮塔',
    ['30CF04B2EC8C9BD4'] = '侦察奇袭者',
    ['30F2DEE2333F227A'] = '移动工厂',
    ['31BAE74D2F064D8D'] = '湮灭坦克',
    ['32541FC4EC7C9CDC'] = '武斗虫',
    ['33B3E0CE8D179EEC'] = '喷气背包',
    ['36AA99CCE5E60146'] = '腐蚀喷涌虫',
    ['3AFF5FD7D5450B99'] = '巨兽级强袭虫',
    ['3D0E03E2D574E1CA'] = '追猎虫',
    ['3E0537D606438FEA'] = '巨型炙焰者',
    ['4019623142351CB6'] = '装甲兵',
    ['426B3DF007BE9F18'] = '机枪步兵',
    ['44458A2C52B002FB'] = '无票者',
    ['453FE22C634EB30F'] = '御门者',
    ['49674794A165EDA8'] = '坦克自动炮塔',
    ['4E342031A9D5C4F9'] = '光能者加农炮塔',
    ['4E97FB073BDC7A4B'] = '武斗虫',
    ['51EEA86BF6997E4E'] = '食腐虫',
    ['53D8919D7B8ABD67'] = '湮灭坦克',
    ['54E107DACF6929CB'] = '狂暴者',
    ['57EED0EAC346CD9D'] = '燃烧蹂躏者',
    ['58B2B86C11369241'] = '燃烧机枪蹂躏者',
    ['5CA832447445C0BA'] = '追猎虫',
    ['5D142C3A73EBC634'] = '坦克火箭炮塔',
    ['6021E22338333D88'] = '抚育喷涌虫',
    ['604A794EC45BB820'] = '崇高监视者',
    ['63DF3D07B7424588'] = '铁幕坦克',
    ['64090088502435DD'] = '尖啸虫',
    ['64BA5F030B114EC1'] = '奇袭者',
    ['672F7DA17F3BA34A'] = '穿刺虫触手',
    ['67DC32DCA4F02D33'] = '肉瘤体',
    ['6B202392F4AB605E'] = '腐蚀强袭虫',
    ['6DAB2EADF5D8B692'] = '巨型烈焰轰炸者',
    ['728421351D440EBC'] = '孢子武斗虫',
    ['72A83E49CED6DB3D'] = '腐蚀吐沫虫',
    ['746A7F3BEDA32699'] = '激进先锋',
    ['74E2285C01DA4F71'] = '增援穿梭舰',
    ['78E1497571012C47'] = '无票者',
    ['7ACB4BD753B71DE0'] = '加农炮头·右',
    ['7B48CACDBACB3881'] = '装甲兵',
    ['7ECE5304F868F6B3'] = '装甲兵',
    ['82A87AD8D595B2BA'] = '炙焰装甲兵',
    ['843D18D4B5512B63'] = '步行机炮塔',
    ['856E9710E45E760F'] = '特攻奇袭者',
    ['883401AF2A98A5F6'] = '掠食追猎虫',
    ['8FB47DD28B398CF7'] = '坦克重炮塔',
    ['8FC2784308E9BA99'] = '旗手军官',
    ['8FF0A839830A7692'] = '食腐虫',
    ['905809A4C28D8A45'] = '粉碎者',
    ['960B48A421A3FAAA'] = '蟑龙',
    ['9647B00CC3A9D36F'] = '火箭蹂躏者',
    ['965EAE5A51ACDD4A'] = '猎杀器',
    ['96BA14C9EBB49CE1'] = '巨型者',
    ['9A8A3AAE287B230C'] = '食腐虫',
    ['9D8827FED763650E'] = '惑乱者',
    ['9E2E17F2CCCCAFDD'] = '吐酸泰坦',
    ['9F57782F00E6ED20'] = '燃烧装甲兵',
    ['A05BD1EC67B3AC4C'] = '巨兽级强袭虫',
    ['A1F37BF2A40FBDE4'] = '虫巢守卫',
    ['A35207C6F2150806'] = '钻地武斗虫',
    ['A381A11C07D3EB94'] = '钻地喷涌虫',
    ['A6A68D8AF177F3A1'] = '狂暴者',
    ['A71AAFD82C6EBC92'] = '机械统帅',
    ['A98F8B559C7993D8'] = '重机枪阵地',
    ['AAB438596F5E8FD9'] = '猛扑虫',
    ['ABDB2E2A0479D8CA'] = '炮塔基座',
    ['AC60E78435098C9D'] = '守望者',
    ['AE63E525853D7044'] = '蹂躏者',
    ['AEAEF7A1851E6C9D'] = '自动炮塔',
    ['AF0F9B3A163787A5'] = '喷气装甲兵',
    ['AF8529D541954E88'] = '战争机器炸弹球',
    ['B2A6FA1E4284C7E6'] = '狂暴武斗虫',
    ['B5DBC0C240C921AD'] = '燃烧狂暴者',
    ['B8580CAC32214FC0'] = '坦克炮塔基座',
    ['B92435FBF60F0748'] = '重型蹂躏者',
    ['B940C889D77F8219'] = '喷气军官',
    ['BC242702FB46B7E7'] = '噪轰引擎',
    ['BE39E313A1E46BB9'] = '武斗虫',
    ['BE743B2FAA3A6E26'] = '喷气蹂躏者',
    ['C0DF2A134BD15AD5'] = '力场护盾',
    ['C2B9EB21B06F8378'] = '象牙军团旗手',
    ['C626D2BB495A202D'] = '蹂躏者',
    ['C6449FFD9EA3779C'] = '碎裂坦克',
    ['C9BCCCB0A54A82A4'] = '燃烧火箭蹂躏者',
    ['CBB1BA3366009C3A'] = '激进先锋',
    ['CC188F0C80505C6C'] = '悲怜体',
    ['CC7022FDD172089B'] = '抚育喷涌虫',
    ['CCAE5264ACD591B7'] = '腐蚀喷涌虫',
    ['CD28A27A79BE53D5'] = '地堡重机枪',
    ['D37E8D120D2836E3'] = '移动工厂',
    ['D465D9C7F77A07CB'] = '霸王虫',
    ['D522FD4748D443A5'] = '虫族指挥官',
    ['D5792F6856B06BA4'] = '喷气狂暴者',
    ['D63FCBFF0851B7AF'] = '猎杀器',
    ['D8CBC4A807A6D035'] = '乱斗者',
    ['D9511E9F6BD62E3F'] = '追猎虫',
    ['DA40BB347C7447F2'] = '监视者',
    ['DAC7D53FE0749F5F'] = '六边形护盾',
    ['DB90077E76FAA025'] = '增援运输船',
    ['DB964631BE1CF501'] = '孢子食腐虫',
    ['DCF8E74212FBEE3B'] = '穿刺虫',
    ['DFBACBD977A948DC'] = '食腐虫',
    ['E0353177F1329573'] = '烈火蹂躏者',
    ['E2E62FDD39407FE3'] = '喷气步兵',
    ['E683D2CA5618D74A'] = '燃烧奇袭者',
    ['E8F19A0AA958E46D'] = '新月监视者',
    ['EACEE39FA017B495'] = '武斗虫',
    ['EF04CB84D097A497'] = '孢子泰坦',
    ['EF570293245A17C2'] = '战争纵步者',
    ['F0B26FA9258128D3'] = '幽暗尖啸虫',
    ['F1610AC48CDC5240'] = '光能者信徒',
    ['F196069E7E14C497'] = '加农炮头·左',
    ['F22D027B37BEF107'] = '利维坦',
    ['F540CA9D9D4A422E'] = '追踪虫',
    ['F66D0BAD8693779A'] = '火箭蹂躏者',
    ['F79CD8BB654397DF'] = '阿尔法指挥官',
    ['F8131632AA867107'] = '侦察纵步者',
    ['F8B5A81A86D5D4EB'] = '重型蹂躏者',
    ['F96257FCAE258CAA'] = '持盾士兵',
    ['FB9937035D652C43'] = '装甲兵',
    ['FEB484EE972469F7'] = '象牙军团持盾兵',
    ['FF5CC825B9571052'] = '迫击炮塔',
}


-- 0.15.17：ENEMY_ARMOR（最高护甲等级）已废弃。
-- 大型/重型单位只按 max_health 判定，见 main.lua 的 enemy_tier / enemy_heavy_hp。

-- 重型判定（来自 BFV 1.25 的 TYPE_KIND_BY_RUNTIME=heavy）：
-- 血量读不到时，靠类型 id 也能把这些大家伙算作重型，卡片不再闪没。
local ENEMY_HEAVY_TYPE = {
    ['1A7FCDFF98C664B0'] = true, -- 强袭虫
    ['6B202392F4AB605E'] = true, -- 孢子强袭虫
    ['3AFF5FD7D5450B99'] = true, -- 巨兽级强袭虫
    ['A05BD1EC67B3AC4C'] = true, -- 巨兽级强袭虫 MK2
    ['DCF8E74212FBEE3B'] = true, -- 穿刺虫
    ['9E2E17F2CCCCAFDD'] = true, -- 吐酸泰坦
    ['D465D9C7F77A07CB'] = true, -- 霸王虫
    ['0AB7B92B131C228C'] = true, -- 钻地强袭虫
    ['EF04CB84D097A497'] = true, -- 孢子泰坦
    ['EF570293245A17C2'] = true, -- 战争纵步者
    ['1E66EE1F6F7FD00E'] = true, -- 巨型抹煞者
    ['3E0537D606438FEA'] = true, -- 巨型炙焰者
    ['96BA14C9EBB49CE1'] = true, -- 巨型者
    ['53D8919D7B8ABD67'] = true, -- 湮灭坦克
    ['31BAE74D2F064D8D'] = true, -- 湮灭坦克 MK2
    ['C6449FFD9EA3779C'] = true, -- 碎裂坦克
    ['63DF3D07B7424588'] = true, -- 铁幕坦克
    ['D37E8D120D2836E3'] = true, -- 移动工厂
    ['30F2DEE2333F227A'] = true, -- 移动工厂 带干扰塔
    ['1897BDD32105D2DC'] = true, -- 巨型炙焰者 MK2（炽灼部队）
    ['6DAB2EADF5D8B692'] = true, -- 巨型烈焰轰炸者
    ['E44EC9F9B3FE1D2A'] = true, -- 喷气巨型炙焰者
    ['32CDEADA234FB8DF'] = true, -- 喷气巨型碾压者
    ['965EAE5A51ACDD4A'] = true, -- 猎杀器
    ['D63FCBFF0851B7AF'] = true, -- 猎杀器 MK2
    ['20B9C7734DAEAD65'] = true, -- 证真者
    ['453FE22C634EB30F'] = true, -- 御门者
    ['FD5247653C897724'] = true, -- 巨兽级强袭虫（897803）
    ['137988CEA16458F7'] = true, -- 巨型碾压者
    ['137988CEA16458E2'] = true, -- 巨型碾压者 MK2
    ['BC242702FB46B7E7'] = true, -- 噪轰引擎
    ['BC242702FB46BD78'] = true, -- 噪轰引擎 MK2
}

-- 名称补全（同样来自 BFV 1.25，键 = entity.type 十六进制）
local ENEMY_ZH_EXTRA = {
    ['8AB62629DB3D6AC8'] = '毒瘴食腐虫',
    ['662A7907531B45E5'] = '毒瘴喷涌虫',
    ['D1E990BAF22D5A52'] = '掠食追踪虫',
    ['AE57FCDB49F74E98'] = '装甲兵 MK2（机枪奇袭者，无背包）',
    ['2A12104F2853AE16'] = '火箭奇袭者',
    ['B4ED319B39F5457B'] = '机枪奇袭者',
    ['FC8DEC78BE8AB47D'] = '蹂躏者 MK2 移动工厂生产',
    ['91EBD77931110AFC'] = '重型蹂躏者 MK3',
    ['9076EEED17FCEE35'] = '强化侦察纵步者',
    ['98152772A72F7838'] = '运输船',
    ['09DFB04B2E578BC3'] = '激光装甲兵',
    ['089833D2880D9E06'] = '机枪奇袭者（炽灼部队）',
    ['1B5B9AC4F96B36E5'] = '机械统帅（炽灼部队）',
    ['A4552F97033392F4'] = '喷气机枪奇袭者',
    ['E44EC9F9B3FE1D2A'] = '喷气巨型炙焰者',
    ['32CDEADA234FB8DF'] = '喷气巨型碾压者',
    ['34DFD23365472E9E'] = '突入者',
    ['F0B26FA925812D00'] = '尖啸虫（gloom）',
    ['FD5247653C897724'] = '巨兽级强袭虫（897803）',
    ['B056F8FC74AB9D94'] = '火箭筒奇袭者',
    ['282EB766C1FFA600'] = '炮艇 MK2',
    ['137988CEA16458E2'] = '巨型碾压者 MK2',
    ['257D805CAA7E0FC4'] = '霰弹枪步兵',
    ['F22D027B37BEEBAA'] = '利维坦 MK2',
    ['34DFD23365472DD8'] = '突入者 MK2',
    ['19E18B46EC55D988'] = '刺魟 MK2',
    ['AC60E784350990BE'] = '守望者 MK2',
    ['74E2285C01DA58AC'] = '穿梭舰 MK2',
    ['DB90077E76FA48AC'] = '运输船 MK2',
    ['746A7F3BEDA32B98'] = '激进先锋（男） MK2',
    ['CBB1BA336600A118'] = '激进先锋（女） MK2',
    ['09FE0BE51A2339F8'] = '惑乱者（女） MK2',
    ['9D8827FED7636904'] = '惑乱者（男） MK2',
    ['BC242702FB46BD78'] = '噪轰引擎 MK2',
}

-- 语义路径 → 中文名（BFV 1.25 的 sem→type→zh_hans 链，含 charger_tier2 / strider=吐酸泰坦）
local ENEMY_SEM_ZH = {
    ['enemy/v1/automatons/assault_walker'] = '战争纵步者',
    ['enemy/v1/automatons/berserker'] = '狂暴者',
    ['enemy/v1/automatons/berserker_iron_fleet'] = '狂暴者',
    ['enemy/v1/automatons/berserker_ivory_legion'] = '狂暴者',
    ['enemy/v1/automatons/berserker_jumppack'] = '喷气狂暴者',
    ['enemy/v1/automatons/cha_soldier_cha_soldier_jumppack'] = '喷气旅蹂躏者',
    ['enemy/v1/automatons/conscript_base'] = '装甲兵',
    ['enemy/v1/automatons/conscript_commander'] = '机械统帅',
    ['enemy/v1/automatons/conscript_commander_jump'] = '喷气旅机械统帅',
    ['enemy/v1/automatons/conscript_elite'] = '装甲兵',
    ['enemy/v1/automatons/conscript_flamer'] = '炙焰装甲兵',
    ['enemy/v1/automatons/conscript_ivory_legion'] = '装甲兵',
    ['enemy/v1/automatons/conscript_ivory_legion_tier_2'] = '奇袭者',
    ['enemy/v1/automatons/conscript_jump'] = '喷气旅装甲兵',
    ['enemy/v1/automatons/conscript_jump_melee'] = '特攻奇袭者',
    ['enemy/v1/automatons/conscript_melee'] = '乱斗者',
    ['enemy/v1/automatons/conscript_scout'] = '侦查奇袭者',
    ['enemy/v1/automatons/conscript_scout_walker_rider'] = '装甲兵',
    ['enemy/v1/automatons/conscript_tier_1'] = '装甲兵',
    ['enemy/v1/automatons/conscript_tier_2'] = '奇袭者',
    ['enemy/v1/automatons/conscript_tier_3'] = '劫掠者',
    ['enemy/v1/automatons/cyborg_elite'] = '惑乱者',
    ['enemy/v1/automatons/cyborg_elite_female'] = '惑乱者',
    ['enemy/v1/automatons/cyborg_elite_rusher'] = '激进先锋',
    ['enemy/v1/automatons/cyborg_elite_rusher_female'] = '激进先锋',
    ['enemy/v1/automatons/gunship'] = '炮舰',
    ['enemy/v1/automatons/lieutenant_artillery'] = '巨型抹煞者',
    ['enemy/v1/automatons/lieutenant_assault'] = '巨型炙炎者',
    ['enemy/v1/automatons/lieutenant_base'] = '巨型者',
    ['enemy/v1/automatons/lieutenant_ivory_legion'] = '巨型烈焰轰炸者',
    ['enemy/v1/automatons/lieutenant_ivory_legion_assault'] = '巨型炙炎者',
    ['enemy/v1/automatons/lieutenant_suppressor'] = '巨型碾压者',
    ['enemy/v1/automatons/siege_engine'] = '噪轰引擎',
    ['enemy/v1/automatons/soldier'] = '蹂躏者',
    ['enemy/v1/automatons/soldier_iron_fleet'] = '蹂躏者',
    ['enemy/v1/automatons/soldier_ivory_legion'] = '蹂躏者',
    ['enemy/v1/automatons/soldier_mg'] = '重型蹂躏者',
    ['enemy/v1/automatons/soldier_mg_assassinate'] = '重型蹂躏者',
    ['enemy/v1/automatons/soldier_mg_ivory_legion'] = '燃烧机枪蹂躏者',
    ['enemy/v1/automatons/soldier_rpg'] = '火箭蹂躏者',
    ['enemy/v1/automatons/soldier_rpg_assassinate'] = '火箭蹂躏者',
    ['enemy/v1/automatons/soldier_rpg_ivory_legion'] = '火箭蹂躏者',
    ['enemy/v1/automatons/soldier_shotgun_ivory_legion'] = '烈火蹂躏者',
    ['enemy/v1/automatons/spawner'] = '移动工厂',
    ['enemy/v1/automatons/spawner_jammer'] = '移动工厂 带干扰塔',
    ['enemy/v1/automatons/tank_autocannons'] = '碎裂坦克',
    ['enemy/v1/automatons/tank_base'] = '湮灭坦克',
    ['enemy/v1/automatons/tank_heavycannon'] = '湮灭坦克',
    ['enemy/v1/automatons/tank_rocketlauncher'] = '铁幕坦克',
    ['enemy/v1/automatons/walker_scout'] = '侦察纵步者',
    ['enemy/v1/illuminate/beamer_champion'] = '新月监视者',
    ['enemy/v1/illuminate/bodyhorror_bladed'] = '悲怜体',
    ['enemy/v1/illuminate/bodyhorror_helmetguy'] = '粉碎者',
    ['enemy/v1/illuminate/corrupted'] = '无票者',
    ['enemy/v1/illuminate/corrupted_v2'] = '无票者',
    ['enemy/v1/illuminate/corrupted_v3'] = '无票者',
    ['enemy/v1/illuminate/exomech_melee'] = '证真者',
    ['enemy/v1/illuminate/exomech_ranged'] = '御门者',
    ['enemy/v1/illuminate/illuminate_attack_ship'] = '刺魟',
    ['enemy/v1/illuminate/illuminate_dropship'] = '光能运输舰',
    ['enemy/v1/illuminate/illuminate_guy_staff'] = '监视者',
    ['enemy/v1/illuminate/illuminate_guy_staff_tier_2'] = '监视者',
    ['enemy/v1/illuminate/illuminate_war_machine'] = '利维坦',
    ['enemy/v1/illuminate/jet_champion'] = '崇高监视者',
    ['enemy/v1/illuminate/meatglue'] = '肉瘤体',
    ['enemy/v1/illuminate/observer'] = '守望者',
    ['enemy/v1/illuminate/tripod'] = '猎杀器',
    ['enemy/v1/illuminate/tripod_tier_2'] = '猎杀器',
    ['enemy/v1/terminids/boomer'] = '腐蚀喷涌虫',
    ['enemy/v1/terminids/boomer_burrower'] = '爆裂喷涌虫',
    ['enemy/v1/terminids/boomer_nurser'] = '抚育喷涌虫',
    ['enemy/v1/terminids/boomer_nurser_mission'] = '抚育喷涌虫',
    ['enemy/v1/terminids/boomer_tier_2'] = '腐蚀喷涌虫',
    ['enemy/v1/terminids/charger'] = '强袭虫',
    ['enemy/v1/terminids/charger_acid'] = '腐蚀强袭虫',
    ['enemy/v1/terminids/charger_bull'] = '巨兽级强袭虫',
    ['enemy/v1/terminids/charger_burrower'] = '爆裂强袭虫',
    ['enemy/v1/terminids/charger_tier2'] = '巨兽级强袭虫',
    ['enemy/v1/terminids/dragon'] = '蟑龙',
    ['enemy/v1/terminids/hive_lord'] = '霸王虫',
    ['enemy/v1/terminids/hunter_base'] = '追猎虫',
    ['enemy/v1/terminids/hunter_gloom'] = '孢裂追猎虫',
    ['enemy/v1/terminids/hunter_tier_1'] = '追猎虫',
    ['enemy/v1/terminids/hunter_tier_2'] = '追猎虫',
    ['enemy/v1/terminids/hunter_tier_3'] = '掠食追猎虫',
    ['enemy/v1/terminids/impaler'] = '穿刺虫',
    ['enemy/v1/terminids/scavenger_base'] = '食腐虫',
    ['enemy/v1/terminids/scavenger_gloom'] = '孢裂食腐虫',
    ['enemy/v1/terminids/scavenger_predator'] = '猛扑虫',
    ['enemy/v1/terminids/scavenger_spitter'] = '腐蚀吐沫虫',
    ['enemy/v1/terminids/scavenger_tier_1'] = '食腐虫',
    ['enemy/v1/terminids/scavenger_tier_1_captive'] = '食腐虫',
    ['enemy/v1/terminids/scavenger_tier_2'] = '食腐虫',
    ['enemy/v1/terminids/shrieker'] = '尖啸虫',
    ['enemy/v1/terminids/stalker'] = '追踪虫',
    ['enemy/v1/terminids/strider'] = '吐酸泰坦',
    ['enemy/v1/terminids/strider_gloom'] = '孢裂吐酸泰坦',
    ['enemy/v1/terminids/warrior_acid'] = '腐蚀武斗虫',
    ['enemy/v1/terminids/warrior_base'] = '武斗虫',
    ['enemy/v1/terminids/warrior_big'] = '虫族指挥官',
    ['enemy/v1/terminids/warrior_big_tier2'] = '阿尔法指挥官',
    ['enemy/v1/terminids/warrior_burrower'] = '爆裂武斗虫',
    ['enemy/v1/terminids/warrior_gloom'] = '孢裂武斗虫',
    ['enemy/v1/terminids/warrior_plus'] = '虫窝护卫',
    ['enemy/v1/terminids/warrior_tier_1'] = '武斗虫',
    ['enemy/v1/terminids/warrior_tier_1_captive'] = '武斗虫',
    ['enemy/v1/terminids/warrior_tier_2'] = '武斗虫',
    ['enemy/v1/terminids/warrior_tier_2_guard'] = '阿尔法武斗虫',
}
-- 2.8.5: Auto-build tail -> zh_name lookup table (e.g. 'charger_tier2' -> '巨兽级强袭虫')
-- so events missing full semantic paths never expose raw internal codenames.
M3.ENEMY_SEM_TAIL_ZH = {}
for k, v in pairs(ENEMY_SEM_ZH) do
    local tail = k:match('([^/]+)$')
    if tail and tail ~= '' and not M3.ENEMY_SEM_TAIL_ZH[tail:lower()] then
        M3.ENEMY_SEM_TAIL_ZH[tail:lower()] = v
    end
end
function M3.is_internal_code(s)
    if type(s) ~= 'string' or s == '' then return false end
    if s:find('[\128-\255]') then return false end
    local low = s:lower()
    if low:match('_tier_?%d+') then return true end
    if low:find('_', 1, true) and low:match('^[a-z0-9_]+$') then return true end
    if M3.ENEMY_SEM_TAIL_ZH[low] then return true end
    return false
end
-- ==================== main.lua ====================
--[[ ============================================================
     DivisionHUD · 主逻辑（全境封锁风格）
     ------------------------------------------------------------
     数据只有一个来源：HD2Data（只读）。
     不使用 ffi、不读写进程内存、不读取任何敌人数据。
     ============================================================ ]]

local M = { name = 'DIVIhud', version = '2.8.10', author = 'local' }

-- 0.14.13：UI 探针总开关。0.14.4~0.14.12 为了找「地图开着」的信号加了一堆 dump，
-- 结论是拿不到（键盘 / 光标 / aim / MDL3 绑定 全部试过）。正式版关掉，不再往日志里灌东西；
-- 以后要再查，把这个改成 true 就行。
local UI_PROBE = false

-- 调试日志
-- 0.14.95：MDL3 dev.52 起把组件、设置、日志搬到 C:\ProgramData\MDL；
-- 旧版（dev.43 及以前）仍在 %LOCALAPPDATA%\MDL。两个位置都试，
-- 选第一个能写进去的；都写不了就静默关日志（HUD 行为不受影响）。
local LOG
local function log(message, critical)
    if not CFG.debug_log and not critical then return end
    pcall(function()
        local file
        if LOG then file = io.open(LOG, 'a') end
        if not file then
            for _, env in ipairs({ 'PROGRAMDATA', 'LOCALAPPDATA' }) do
                local root = os.getenv and os.getenv(env)
                if root and root ~= '' then
                    local path = root .. '\\MDL\\Helldivers2\\Logs\\division_hud.log'
                    file = io.open(path, 'a')
                    if file then LOG = path; break end
                end
            end
        end
        if file then
            file:write(os.date('%H:%M:%S ') .. tostring(message) .. '\n')
            file:close()
        end
    end)
end

-- 诊断：加载器有没有给第三方 MOD 留"选项/按键"接口。
-- 只读 rawget，不调用任何东西；MDL3 的选项页若能注册，这里会打印出 API 名。
do
    local names = { 'ModOptionsMenu', 'MDL', 'MDL3', 'MODL', 'MDL2', 'BingusSharedLoader', 'BSL' }
    local out = {}
    for i = 1, #names do
        local v = rawget(_G, names[i])
        if v ~= nil then
            local t = type(v)
            local keys = ''
            if t == 'table' then
                local acc = {}
                for k in pairs(v) do
                    if #acc < 24 then acc[#acc + 1] = tostring(k) end
                end
                keys = table.concat(acc, ',')
            end
            out[#out + 1] = names[i] .. '=' .. t .. '[' .. keys .. ']'
        end
    end
    log('api probe: ' .. (#out > 0 and table.concat(out, ' | ') or 'none'))
end

-- ============================================================
-- 设置页（ESC → MDL Settings → Division HUD）
-- MDL3 提供了 ModOptionsMenu 兼容接口（实机探测：register_option / get / set / on_change）。
-- 拿不到接口时全部沿用 config.lua 的默认值，HUD 行为不受影响。
-- ============================================================

local OPT = {
    registered = false,
    values = {},
    last_try   = -99,
    ids = {
        ui_lang = 'division_hud.ui_lang',
        scale   = 'division_hud.scale',
        official_scale = 'division_hud.official_scale',
        squad_native_scale = 'division_hud.squad_native_scale',
        follow  = 'division_hud.follow',
        immersive = 'division_hud.immersive',
        signal_loss = 'division_hud.signal_loss',
        edge_strength = 'division_hud.edge_strength',
        cue_volume = 'division_hud.cue_volume',
        voice_mode = 'division_hud.voice_mode',
        voice_volume = 'division_hud.voice_volume',
        manny_easter = 'division_hud.manny_easter',
        manny_chatter = 'division_hud.manny_chatter',
        radio_ext = 'division_hud.radio_ext',
        easter_banter = 'division_hud.easter_banter',
        easter_freq = 'division_hud.easter_freq',
        jammer_alert = 'division_hud.jammer_alert',
        comms_subtitles = 'division_hud.comms_subtitles',
        hitmarker = 'division_hud.hitmarker',
        hitmarker_anchor = 'division_hud.hitmarker_anchor',
        warn_badge = 'division_hud.warn_badge',
        pulse_scan = 'division_hud.pulse_scan',
        pulse_3d = 'division_hud.pulse_3d',
        pulse_3d_strength = 'division_hud.pulse_3d_strength',
        pulse_waves = 'division_hud.pulse_waves',
        pulse_3d_rings = 'division_hud.pulse_3d_rings',
        holo_pillars = 'division_hud.holo_pillars',
        pulse_test = 'division_hud.pulse_test',
        pulse_alpha = 'division_hud.pulse_alpha',
        throw_arc = 'division_hud.throw_arc',
        rangefinder = 'division_hud.rangefinder',
        ground_compass = 'division_hud.ground_compass',
        perf_preset = 'division_hud.perf_preset',
        landmarks = 'division_hud.landmarks',
        landmark_range = 'division_hud.landmark_range',
        reduce_motion = 'division_hud.reduce_motion',
        double_time = 'division_hud.double_time',
        anchor_assist = 'division_hud.anchor_assist',
        waist_motion = 'division_hud.waist_motion',
        waist_strength = 'division_hud.waist_strength',
        follow_mode = 'division_hud.follow_mode',
        offset_x = 'division_hud.offset_x',
        offset_y = 'division_hud.offset_y',
        damage  = 'division_hud.damage',
        boosters = 'division_hud.boosters',
        ammo_size = 'division_hud.ammo_size',
        reserve_size = 'division_hud.reserve_size',
        enemy_hp = 'division_hud.enemy_hp',
        squad = 'division_hud.squad',
        latency = 'division_hud.latency',
        latency_pos = 'division_hud.latency_pos',
        latency_size = 'division_hud.latency_size',
        strat_hud = 'division_hud.strat_hud',
        swap = 'division_hud.swap_health_strat',
        ret = 'division_hud.ret',
        wm_card = 'division_hud.wm_card',
        text_outline = 'division_hud.text_outline',
    },
}

-- ============================================================
-- 设置持久化：MDL3 的选项宿主不落盘（实测重开游戏全部回默认），
-- 自己写到游戏用户目录（与社区 mod 的惯例一致）。
-- ============================================================
local CFG_FILE = nil
do
    local ad = os.getenv and os.getenv('APPDATA')
    if ad then CFG_FILE = ad .. '\\Arrowhead\\Helldivers2\\DivisionHUD_settings.txt' end
end

local function settings_load()
    local t = {}
    if not CFG_FILE then return t end
    pcall(function()
        local f = io.open(CFG_FILE, 'r')
        if not f then return end
        for line in f:lines() do
            local k, v = line:match('^([%w_]+)=(.*)$')
            if k then t[k] = v end
        end
        f:close()
    end)
    return t
end

local saved_cfg = settings_load()

local function settings_save()
    if not CFG_FILE then return end
    pcall(function()
        local f = io.open(CFG_FILE, 'w')
        if not f then return end
        f:write('version=1\n')
        local keys = {}
        for k in pairs(OPT.values) do keys[#keys + 1] = k end
        table.sort(keys)
        for _, k in ipairs(keys) do
            f:write(k .. '=' .. tostring(OPT.values[k]) .. '\n')
        end
        f:close()
    end)
end
-- [0.15.27] 「战备排布」选项：1 / '血条在上' → false；2 / '战备在上' → true；其他 → nil（保持原值）
local function swap_on(v)
    local n = tonumber(v)
    if not n then
        local t = type(v) == 'string' and v:upper() or nil
        if t == '2' or t == 'ON' or t == '战备在上' or t == 'STRATAGEMS TOP' then n = 2
        elseif t == '1' or t == 'OFF' or t == '血条在上' or t == 'HEALTH TOP' then n = 1 end
    end
    if n == 1 then return false end
    if n == 2 then return true end
    return nil
end

-- 敌人血条的状态清除函数（定义在 S 之后；设置回调需要提前拿到这个 local）
local enemy_clear
local project_player

-- 菜单选项解析：数字 / 'ON' / 'OFF' / 布尔都认；认不出就保持原值，绝不默认成"开"
local function choice_on(v, current)
    local n = tonumber(v)
    if not n and type(v) == 'string' then
        local t = v:upper()
        if t == 'ON' or t == 'TRUE' or t == '开' then n = 1
        elseif t == 'OFF' or t == 'FALSE' or t == '关' then n = 2 end
    end
    if not n and type(v) == 'boolean' then n = v and 1 or 2 end
    if n == 1 then return true end
    if n == 2 then return false end
    return current
end

-- [1.0.67] 文字描边设置：0 关 / 1 单阴影 / 2 标准四向（原来的样子）。
-- 设置页给的是选项序号 1..3，这里换算成实际模式。
local function outline_choice(v)
    local n = tonumber(v)
    if n then
        n = math.floor(n)
        if n >= 1 and n <= 3 then return n - 1 end
        return nil
    end
    local s = type(v) == 'string' and v or ''
    local sl = s:lower()
    if s == '关' or sl == 'off' then return 0 end
    if s == '单阴影' or sl == 'shadow' then return 1 end
    if s == '标准' or sl == 'on' or sl == 'full' then return 2 end
    return nil
end

local function register_settings()
    if OPT.registered then return true end
    local mom = rawget(_G, 'ModOptionsMenu')
    if type(mom) ~= 'table' or type(mom.register_option) ~= 'function' then return false end

    local MOD, MID = 'DIVIhud', 'local.division_hud'
    local EN_MENU = --[[en_menu]] false
    local res = {}
    local function reg(key, spec)
        -- [1.0.68] 防呆：OPT.ids 里没登记的 key 直接拦下并写日志，
        -- 否则 register_option 收到 nil，设置页里静默少一项。
        if OPT.ids[key] == nil then
            res[key] = 'no-id'
            log('settings: 缺少 id 定义 ' .. tostring(key))
            return false
        end
        local ok, r, why = pcall(mom.register_option, OPT.ids[key], spec)
        res[key] = ok and (r == true and 'ok' or tostring(r) .. '/' .. tostring(why)) or ('err' .. tostring(r))
        return ok and r == true
    end

    -- 用户改值 → 记下来并落盘；同时回写宿主，让设置页重开时显示保存过的值
    local function watch(key, fn)
        pcall(mom.on_change, OPT.ids[key], function(v)
            pcall(fn, v)
            OPT.values[key] = v
            settings_save()
        end)
        local sv = saved_cfg[key]
        if sv ~= nil then
            OPT.values[key] = sv
            pcall(mom.set, OPT.ids[key], tonumber(sv) or sv)
        end
    end

    -- 默认跟随官方比例：我们 = 官方 HUD 大小 × 0.75
    -- [0.15.25] 设置项按「对 HUD 的影响」从大到小排列 —— 注册顺序就是设置页的显示顺序。
    --   ① 整块几何：主 HUD 大小 / 水平位置 / 垂直位置（一动就整块变）
    --   ② 整块结构：战备监控（右边 4 格在不在，G·V 怎么摆）
    --   ③ 整块子系统：队友框架 / 敌人血条 / 伤害数字 / 延迟 / 强化图标（整层出现或消失）
    --   ④ 动态与画质：准星跟随幅度 / 战备图标清晰度（改观感与帧耗）
    --   ⑤ 局部文字：队友条比例、弹药/备弹/延迟字号（只动一小块）

    reg('ui_lang', {
        type = 'choice', mod = MOD, mod_id = MID,
        label = EN_MENU and 'HUD / Subtitle Language' or '语言 / Language',
        choices = EN_MENU and { 'English', 'Bilingual (EN+ZH)', 'Chinese' } or { '纯英文 (English)', '双语 (EN+ZH)', '仅中文' },
        default = (CFG.ui_lang == 'en') and 1 or ((CFG.ui_lang == 'zh') and 3 or 2),
        description = EN_MENU
            and 'Switch all HUD labels, subtitles, warnings, POI cards, and enemy names between English, Bilingual (EN+ZH), and Chinese.'
            or '切换全部 HUD 文案、通讯字幕、警告角标、兴趣点与敌人名称：纯英文 / 双语 / 仅中文。',
    })
    reg('official_scale', {
        type = 'slider', label = EN_MENU and 'Main HUD Scale' or '主 HUD 大小', mod = MOD, mod_id = MID,
        min = 0.50, max = 1.50, step = 0.01, default = 0.75,
        description = EN_MENU
            and 'Scales the main waist HUD cluster only. Does not affect squad bars.'
            or '只改我们主 HUD 的大小，不跟随游戏原生 HUD，也不影响队友血条。默认 0.75；要更大就往上调。',
    })
    reg('offset_x', {
        type = 'slider', label = EN_MENU and 'HUD Horizontal Offset' or 'HUD 水平位置', mod = MOD, mod_id = MID,
        min = -400, max = 400, step = 1, default = 0,
        description = EN_MENU
            and 'Shifts the main waist HUD horizontally (reference pixels, positive = right).'
            or '主 HUD 整块左右平移（参考像素）。0 = 当前位置，正数向右。只影响弹药卡/血条/战备/G·V 这一块，不影响敌人卡和延迟面板。',
    })
    reg('offset_y', {
        type = 'slider', label = EN_MENU and 'HUD Vertical Offset' or 'HUD 垂直位置', mod = MOD, mod_id = MID,
        min = -400, max = 400, step = 1, default = 0,
        description = EN_MENU
            and 'Shifts the main waist HUD vertically (reference pixels, positive = down).'
            or '主 HUD 整块上下平移（参考像素）。0 = 当前位置，正数向下。只影响弹药卡/血条/战备/G·V 这一块。',
    })
    reg('strat_hud', {
        type = 'choice', label = EN_MENU and 'Stratagem Monitor' or '战备监控', mod = MOD, mod_id = MID,
        choices = { 'ON', 'OFF' }, default = (CFG.strat and CFG.strat.enabled ~= false) and 1 or 2,
        description = EN_MENU
            and 'Show the 4 stratagem tiles and cooldown/ETA readouts below the waist panel.'
            or 'ON = 显示玩家携带的 4 个战备格与冷却。OFF = 不画这 4 格，G / V 两个格子往上占满这 4 格的位置，整块 HUD 保持矩形。切换后立即生效。',
    })
    reg('swap', {
        type = 'choice', label = EN_MENU and 'Stratagem Row Position' or '战备排布（战备监控的子设置）', mod = MOD, mod_id = MID,
        choices = EN_MENU and { 'Health Top', 'Stratagems Top' } or { '血条在上', '战备在上' }, default = 1,
        description = EN_MENU
            and 'Swap health bar and stratagem row vertically when Stratagem Monitor is ON.'
            or '只有在「战备监控」开启时才生效：血条在上 = 原布局（血条一排、战备一排在下）；战备在上 = 4 个战备格挪到上排、血条下移。战备监控关闭时本项自动忽略。',
    })
    reg('squad', {
        type = 'choice', label = EN_MENU and 'Squad Overlay' or '队友框架', mod = MOD, mod_id = MID,
        choices = { 'ON', 'OFF' }, default = (CFG.squad and CFG.squad.enabled ~= false) and 1 or 2,
        description = EN_MENU
            and 'Overlay TD2-styled 5|5 squad health bars and booster icons over the vanilla bottom-left squad bars.'
            or 'ON = 盖在官方队友框上的血条层：只画队友血条和他们的强化资源图标，不画名字/针剂/战备；掉血回血节奏跟官方一致。OFF = 完全隐藏（官方框照旧显示）。',
    })
    reg('enemy_hp', {
        type = 'choice', label = EN_MENU and 'Enemy Health Bar' or '敌人血条', mod = MOD, mod_id = MID,
        choices = { 'ON', 'OFF' }, default = (CFG.enemy_hp and CFG.enemy_hp.enabled ~= false) and 1 or 2,
        description = EN_MENU
            and 'Show the locked/damaged enemy health and heavy armor card.'
            or 'ON = 在目标头顶显示当前锁定敌人的血量卡：只显示大型/巨型单位（小/中型不显示），只显示一只，目标不死不换；同时有多只受伤时按体型从大到小优先。OFF = 隐藏。',
    })
    reg('damage', {
        type = 'choice', label = EN_MENU and 'Damage Numbers' or '伤害数字（每次伤害）', mod = MOD, mod_id = MID,
        choices = { 'ON', 'OFF' }, default = (CFG.damage and CFG.damage.on ~= false) and 1 or 2,
        description = EN_MENU
            and 'Show stacked floating damage numbers per hit.'
            or 'ON = 造成伤害时在目标头上跳数字；OFF = 关闭。切换后立即生效。',
    })
    reg('latency', {
        type = 'choice', label = EN_MENU and 'Show Latency' or '显示延迟', mod = MOD, mod_id = MID,
        choices = { 'ON', 'OFF' }, default = 1,
        description = EN_MENU
            and 'Show peer RTT when hosting or host RTT when playing as client.'
            or 'ON = 屏幕左侧正中显示网络延迟：你是主机时显示所有队友的 RTT，非主机时显示你到主机的 RTT。OFF = 隐藏。',
    })
    reg('boosters', {
        type = 'choice', label = EN_MENU and 'Squad Booster Icons' or '队伍强化资源图标', mod = MOD, mod_id = MID,
        choices = { 'ON', 'OFF' }, default = (CFG.boosters and CFG.boosters.enabled ~= false) and 1 or 2,
        description = EN_MENU
            and 'Show squad booster icons in the bottom-left area (native Network read).'
            or 'ON = 在屏幕左下显示队友的 booster 图标（原生 Network 字段读取，不经过 Data Hub）；OFF = 隐藏。切换后立即生效。',
    })
    reg('follow', {
        type = 'slider', label = EN_MENU and 'Reticle Follow Factor' or '准星跟随幅度', mod = MOD, mod_id = MID,
        min = 0.00, max = 0.60, step = 0.01, default = (CFG.follow and CFG.follow.k) or 0.20,
        description = EN_MENU
            and 'Ratio by which the HUD drifts with aim reticle offset (0 = locked).'
            or 'HUD 随准星偏移的比例。0 = 完全不动，0.20 = 默认，0.60 = 明显跟手。',
    })
    reg('immersive', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Immersive Terminal' or '沉浸式终端',
        description=EN_MENU and 'Enable TD2 dynamic feedback and low-HP signal interference.' or '启用 TD2 动态反馈与低血量故障效果（DIVIhud 2.6.0 为纯 TD2 视觉风格）。' })
    reg('comms_subtitles', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Comms Subtitles' or '通讯字幕',
        description=EN_MENU and 'Display the right-aligned radio comms subtitle box directly below the waist panel.' or '在右侧腰挂正下方显示 ISAC / 曼尼双语字幕与音频波形（避开底部原生提示）。' })
    reg('hitmarker', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Crosshair Hitmarker' or '准星命中反馈',
        description=EN_MENU and 'Show white hit ticks, orange armor-break arc, and red kill X.' or '命中白色短叉、破甲/弱点橙弧、击杀红色外弹叉。' })
    reg('hitmarker_anchor', { type='choice',
        choices=EN_MENU and {'Fixed Screen Center','Follow Reticle'} or {'固定屏幕中心','跟随动态准星'},
        default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Hitmarker Anchor' or '击杀/命中叉位置',
        description=EN_MENU and 'Fixed keeps hitmarkers dead-center (classic TD2 feel); Follow Reticle tracks dynamic weapon aim.' or '固定屏幕中心完全静止（经典 TD2 手感）；跟随动态准星随枪口瞄点移动。' })
    reg('warn_badge', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Warning Badge' or '警告角标',
        description=EN_MENU and 'Show TD2 dark-red warning badge for jammer, cognitive disruptor, denied calls, and critical HP.' or '在干扰塔/认知干扰器/访问被拒/濒危时显示 TD2 暗红白叉警告角标。' })
    reg('pulse_scan', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Pulse Scan & Threat Banner' or '脉冲扫描与威胁横幅',
        description=EN_MENU and 'Show dual-wave amber pulse, Fig.2 4-corner enemy lock markers (max 8) with stems, and frosted crimson threat banner.' or '显示双波前暖橙脉冲扫掠、图2式 4 角方标+1px 引线敌方锁定（上限8）及磨砂绯红威胁横幅。' })
    reg('pulse_3d', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and '3D Holo Scan Wave' or '3D 全息扫描波',
        description=EN_MENU and 'Use the authorized HolographicHUD scan_root 3D world-space shader wave when available (falls back automatically to pure 2D).' or '可用时启用已获授权的 HolographicHUD scan_root 3D 贴地/贴墙扫描波（不可用时自动无缝回退纯 2D）。' })
    reg('pulse_3d_strength', { type='slider', min=1.0, max=6.5, step=0.2, default=4.8, mod=MOD, mod_id=MID,
        label=EN_MENU and '3D Scan Wave Intensity' or '3D 扫描波强度',
        description=EN_MENU and 'Adjust brightness of the world-space 3D scan wave (default 4.8 for bright daylight impact).' or '调节 3D 贴地/贴墙扫描波亮度（默认 4.8，兼顾白天室外冲击力）。' })
    reg('pulse_waves', { type='choice', choices=EN_MENU and {'1 Wave','2 Waves','3 Waves','4 Waves','5 Waves'} or {'1 轮','2 轮','3 轮','4 轮','5 轮'},
        default=3, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Pulse Repeat Waves' or '脉冲连扫轮数',
        description=EN_MENU and 'Number of consecutive scan waves emitted per pulse trigger (default 3, descending intensity).' or '每次触发脉冲后连续发射的扫描波轮数（默认 3 轮，逐轮衰减收尾）。' })
    reg('pulse_3d_rings', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and '3D Enemy Lock Rings' or '3D 敌方脚环',
        description=EN_MENU and 'Project tier-colored 3D ground rings (mode 0.01) under up to 8 scanned enemies using scan_root.' or '复用 scan_root 隐藏模式 0.01，在最多 8 个被扫敌人脚下投射红/紫/金 3D 贴地锁定环。' })
    reg('holo_pillars', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and '3D Holo Beacons' or '3D 全息光柱',
        description=EN_MENU and 'Project subtle amber/cool-white 3D vertical pillars (mode -20) on jammers, extraction, and marks.' or '复用 scan_root 隐藏模式 -20，在干扰塔中心、撤离点与标点打出克制琥珀/冷白 3D 全息光柱。' })
    reg('pulse_test', { type='choice', choices=EN_MENU and {'Idle','Trigger Now'} or {'待命','立即扫描一次'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Manual Pulse Test' or '手动触发脉冲测试',
        description=EN_MENU and 'Switch to Trigger Now to fire a pulse scan wave immediately in mission (auto-resets to Idle).' or '切到「立即扫描一次」可在任务内立刻发射一次 3D/2D 脉冲波（自动归位待命）。' })
    reg('pulse_alpha', { type='slider', min=0, max=1, step=0.05, default=1.0, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Pulse Opacity' or '脉冲透明度',
        description=EN_MENU and 'Adjust opacity multiplier for pulse wave, markers, and threat banner (0 = hidden).' or '调节脉冲波、角标和威胁横幅透明度（0=隐藏）。' })
    reg('throw_arc', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Throw Arc & Strikes (Est.)' or '投掷抛物线与打击预测（估算）',
        description=EN_MENU and 'Basic non-bounce throw arc estimate (for reference only) and D.strikes() landing markers.' or '基础无弹跳投掷抛物线估算（仅供参考）与 D.strikes() 落点/飞鹰航线预测。' })
    reg('rangefinder', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Crosshair Rangefinder' or '准星测距',
        description=EN_MENU and 'Show compact aim-point distance (e.g. 39.5m) next to the reticle using HD2Data aim.' or '在准星右下方显示指向点精确距离（如 39.5 米），无命中点时自动隐藏。' })
    reg('ground_compass', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Ground Compass Ring' or '脚底罗盘环',
        description=EN_MENU and 'Project a subtle ground compass tick ring (N/E/S/W) around the player feet.' or '在角色脚下投射极细低饱和琥珀/冷白方位刻度环（北/东/南/西）。' })
    reg('perf_preset', { type='choice',
        choices=EN_MENU and {'Balanced (Default)','Low Overhead (High FPS)'} or {'平衡（默认）','低开销（High FPS）'},
        default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Performance Preset' or '性能预设',
        description=EN_MENU and 'Low Overhead caps decorative fx/compass updates to 30Hz and trims secondary 3D scan rings while keeping HP/ammo/stratagems accurate.' or '低开销档将装饰动效与脚底罗盘降频至 30Hz 并精简次要 3D 脚环/光柱上限，不降血量/弹药/战备准确度。' })
    reg('voice_mode', { type='choice', choices=EN_MENU and {'Off','SFX Only','TD2 ISAC'} or {'关闭','仅提示音','全境2 ISAC'}, default=3, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Voice Mode' or '语音模式',
        description=EN_MENU and 'Select muted, SFX only, or full TD2 ISAC tactical voice playback (requires MDL3.audio).' or '选择关闭、仅播放短提示音，或启用全境封锁2原声 ISAC 场景语音。' })
    reg('voice_volume', { type='slider', min=0, max=100, step=5, default=40, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Voice Volume' or '语音音量',
        description=EN_MENU and 'Volume for ISAC and joint radio dialogue (0 = muted, requires MDL3.audio).' or '控制 ISAC 与曼尼台词音量（0 为静音），需要 MDL3.audio。' })
    reg('cue_volume', {type='slider', min=0, max=100, step=5, default=30, mod=MOD, mod_id=MID,
        label=EN_MENU and 'SFX Volume' or '提示音音量',
        description=EN_MENU and 'Volume for comms beeps, scan chimes, glitch, and jammer-off SFX (0 = muted).' or '0 为静音。控制通讯起止、扫描、故障与关闭等瞬态提示音音量，需要 MDL3.audio。' })
    reg('manny_easter', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Manny Radio' or '曼尼无线电',
        description=EN_MENU and 'Enable the Manny Ortega tactical radio namespace (15 lines + 3 quips).' or '开启独立曼尼命名空间（15 条无线电 + 3 条吐槽）：干扰塔、重型击杀、Q 标与核心据点接话。' })
    reg('manny_chatter', { type='choice', choices=EN_MENU and {'Low','Normal','High'} or {'精简','标准','话痨'}, default=2, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Manny Chatter' or '曼尼话痨度',
        description=EN_MENU and 'Scale Manny reply chance: Low 0.45x, Normal 1.0x, High 1.85x (cap 85%).' or '控制曼尼无线电接话概率：精简≈0.45×，标准=1.0×，话痨≈1.85×（上限85%）。' })
    reg('radio_ext', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Joint Radio Channel' or '联合电台频道',
        description=EN_MENU and 'Enable radio_ext namespace (34 Manny, Kelso, Dispatch, and Pilot lines).' or '开启 radio_ext 命名空间（34 条曼尼新无线电/凯尔索/前哨调度/飞行员）。' })
    reg('easter_banter', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Idle & Banter Easter Eggs' or '挂机与吐槽彩蛋',
        description=EN_MENU and 'Enable easter namespace (32 tiered idle & banter lines).' or '开启 easter 命名空间（32 条军需官/罗德斯/基纳/凯尔索阶梯挂机与低频吐槽）。' })
    reg('easter_freq', { type='choice', choices=EN_MENU and {'Low','Medium','High'} or {'低','中','高'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Easter Egg Frequency' or '彩蛋频率',
        description=EN_MENU and 'Scale banter probability only (Low/Medium/High); P0/P1 alerts unaffected.' or '仅缩放吐槽/彩蛋触发概率（低=1.0×，中=1.5×，高=2.2×），不影响 P0/P1 警报。' })
    reg('jammer_alert', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Jammer 150m Alert' or '干扰塔 150m 警报',
        description=EN_MENU and 'Trigger alert VO on entering/exiting 150m/165m jammer or 60m disruptor zones.' or '进入/离开战备干扰塔 150m/165m 范围及认知干扰器 60m 时播放警报语音。' })
    reg('edge_strength', {type='slider', min=0, max=1, step=0.05, default=0.65, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Low-HP Edge Vignette' or '低血量边缘强度',
        description=EN_MENU and 'Opacity of the outer low-HP red border veins (0 = off).' or '调到 0 关闭屏幕周边的警示色。独立于腰侧错行。' })
    reg('signal_loss', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Low-HP Signal Glitch' or '低血量信号干扰',
        description=EN_MENU and 'Subtle interference at <=60% HP, intensified at <=30% HP.' or '生命值降至 60% 时轻微错行，30% 及以下加重。' })
    reg('landmarks', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=1, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Nearby POI Alerts' or '附近设施全息提示',
        description=EN_MENU and 'Flash a brief discovery card when approaching objectives, outposts, or nests.' or '靠近任务点、据点、巢穴或任务物品时短暂提示，同一地点不重复播报。' })
    reg('landmark_range', { type='slider', min=15, max=60, step=1, default=38, mod=MOD, mod_id=MID,
        label=EN_MENU and 'POI Detection Range (m)' or '设施感应距离（米）',
        description=EN_MENU and 'Trigger radius in meters after briefly dwelling inside range.' or '在范围内停留片刻后提示。' })
    reg('reduce_motion', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=2, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Reduce Motion' or '减少动态',
        description=EN_MENU and 'Disable inertia sway, glitch jitter, shimmers, and pulses.' or '停用惯性位移、故障、扫光和脉冲，保留静态状态。' })
    reg('double_time', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=2, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Dual Stratagem Timers' or '战备双时间读数',
        description=EN_MENU and 'Show both call-in ETA and cooldown seconds; OFF prioritizes call-in ETA.' or '同时显示呼叫预估与冷却秒数。关闭后优先显示呼叫预估。' })
    reg('anchor_assist', { type='choice', choices=EN_MENU and {'ON','OFF'} or {'开','关'}, default=2, mod=MOD, mod_id=MID,
        label=EN_MENU and 'Body Projection Assist (Exp.)' or '角色投影辅助（试验）',
        description=EN_MENU and 'Subtly shifts waist panel when the player model drifts off-center.' or '角色在画面中偏移时略微修正腰侧位置。默认关闭。' })
    reg('waist_motion', {
        type = 'choice', label = EN_MENU and 'Waist Inertia Sway' or '腰侧惯性晃动', mod = MOD, mod_id = MID,
        choices = { 'ON', 'OFF' }, default = 1,
        description = EN_MENU and 'Gentle sway on camera turn, movement, and recoil.' or '转镜头、走动和开火时，腰侧面板轻微移动后回到原位。',
    })
    reg('follow_mode', {
        type = 'choice', label = EN_MENU and 'HUD Follow Mode' or 'HUD 随动模式', mod = MOD, mod_id = MID,
        choices = EN_MENU and { 'World Anchor', 'Screen Elastic', 'Locked' } or { '世界锚点随动', '屏幕弹性随动', '静态锁定' },
        default = 1,
        description = EN_MENU
            and 'World Anchor tracks player spine/backpack bone with damped parallax; falls back to Screen Elastic if unavailable.'
            or '世界锚点随动会跟踪角色背部骨骼并做阻尼视差（无骨骼时自动回退到屏幕弹性随动）；静态锁定完全静止。',
    })
    reg('waist_strength', {
        type = 'slider', label = EN_MENU and 'Waist Sway Strength' or '腰侧晃动幅度', mod = MOD, mod_id = MID,
        min = 0, max = 1.5, step = 0.05, default = 1.0,
        description = EN_MENU and 'Inertia sway & parallax multiplier (0 = locked, default 1.0).' or '0 为静止；默认 1.0。同时控制随动与前景视差幅度。',
    })
    reg('ret', {
        type = 'choice', label = EN_MENU and 'Reticle Ring' or '准星环', mod = MOD, mod_id = MID,
        choices = EN_MENU and { 'ON', 'OFF' } or { '开', '关' }, default = (CFG.ret and CFG.ret.enabled ~= false) and 1 or 2,
        description = EN_MENU
            and 'Optional orange ring for weapons without a third-person reticle (hidden while ADS).'
            or '给没有第三人称准星的武器（APW-1 / R-40 / AMW-20）补的那个橙色空心圆。关 = 这个圈不画，其它 HUD 全部照常；开镜时本来就不画。切换后立即生效。',
    })
    reg('squad_native_scale', {
        type = 'slider', label = EN_MENU and 'Squad Bar Scale' or '队友血条大小', mod = MOD, mod_id = MID,
        min = 0.75, max = 1.50, step = 0.01, default = 0.75,
        description = EN_MENU
            and 'Match your in-game HUD Scale setting so squad overlay bars stay aligned (0.75 = 1:1).'
            or '填游戏设置里的「HUD 大小」；队友血条按这个值贴官方条，0.75 = 1:1。只影响队友血条，不跟上面的主 HUD 大小联动。',
    })
    reg('ammo_size', {
        type = 'slider', label = EN_MENU and 'Ammo Digit Size' or '弹药数字大小', mod = MOD, mod_id = MID,
        min = 16, max = 56, step = 1, default = (CFG.ammo and CFG.ammo.big_size) or 38,
        description = EN_MENU and 'Reference font size for primary ammo digits.' or '当前装填数字的字号（参考像素）。超过弹药卡内框宽度时会自动缩小，保持水平居中。',
    })
    reg('reserve_size', {
        type = 'slider', label = EN_MENU and 'Reserve Digit Size' or '备弹数字大小', mod = MOD, mod_id = MID,
        min = 8, max = 32, step = 1, default = (CFG.ammo and CFG.ammo.sub_size) or 20,
        description = EN_MENU and 'Reference font size for reserve ammo/mag digits.' or '备弹/备用弹匣数字的字号（参考像素）。超过内框宽度时会自动缩小，保持水平居中。',
    })
    reg('latency_pos', {
        type = 'choice', label = EN_MENU and 'Latency Position' or '延迟显示位置', mod = MOD, mod_id = MID,
        choices = EN_MENU and { 'Safe Default', 'Top Left', 'Mid Left', 'Off' } or { '默认安全位', '左上', '左中', '关闭' }, default = 1,
        description = EN_MENU
            and 'Choose latency placement to avoid overlapping Objective Tracker rows.'
            or '避开左侧 Objective Tracker 第 7–8 行重叠：默认安全位位于左中下方空白区。',
    })
    reg('latency_size', {
        type = 'slider', label = EN_MENU and 'Latency Text Size' or '延迟文字大小', mod = MOD, mod_id = MID,
        min = 8, max = 32, step = 1, default = (CFG.latency and CFG.latency.size) or 13,
        description = EN_MENU and 'Reference font size for RTT latency readout.' or 'RTT 文字的字号（参考像素）；只影响延迟文字，不影响主 HUD。',
    })


    OPT.registered = true
    -- 注意：这里不能直接拼 res.xxx（某个选项改名/注册失败时会 nil 拼接抛错，整个注册流程就此中断）
    do
        local keys = {}
        for k, v in pairs(res) do keys[#keys + 1] = k .. '=' .. tostring(v) end
        table.sort(keys)
        log('settings: register ' .. table.concat(keys, ' '))
    end

    local function getv(key, dflt)
        local sv = saved_cfg[key]
        if sv ~= nil then return sv end
        local ok, v = pcall(mom.get, OPT.ids[key])
        if ok and v ~= nil then return v end
        return dflt
    end
    local sc = getv('official_scale', 0.75)
    local sn = getv('squad_native_scale', 0.75)
    local fk = getv('follow', CFG.follow and CFG.follow.k or 0.2)
    -- 主 HUD 只按自己的滑块缩放；队友条只按“队友血条大小”换算成 0.75 参考。
    local off = tonumber(sc) or 0.75
    if off < 0.50 then off = 0.50 end
    CFG.scale = off * 0.992
    local native = tonumber(sn) or 0.75
    if native < 0.75 then native = 0.75 end
    if CFG.squad then CFG.squad.ui_scale = native / 0.75 end
    if CFG.follow then CFG.follow.k = tonumber(fk) or CFG.follow.k end
    CFG.waist_motion = choice_on(getv('waist_motion', nil), CFG.waist_motion)
    CFG.waist_strength = tonumber(getv('waist_strength', nil)) or CFG.waist_strength
    do
        local fm = getv('follow_mode', nil)
        if fm == 1 or fm == 'world' or fm == 'World Anchor' or fm == '世界锚点随动' then CFG.follow_mode = 'world'
        elseif fm == 2 or fm == 'screen' or fm == 'Screen Elastic' or fm == '屏幕弹性随动' then CFG.follow_mode = 'screen'
        elseif fm == 3 or fm == 'locked' or fm == 'Locked' or fm == '静态锁定' then CFG.follow_mode = 'locked' end
    end
    if CFG.ret then CFG.ret.enabled = choice_on(getv('ret', nil), CFG.ret.enabled ~= false) end
    do
        local wm = getv('wm_card', nil)
        if wm ~= nil then CFG.wm_card = choice_on(wm, CFG.wm_card ~= false) end
    end
    -- [0.15.24] 主 HUD 平移（两个滑条，0 = 当前位置）
    CFG.hud_off_x = tonumber(getv('offset_x', 0)) or 0
    CFG.hud_off_y = tonumber(getv('offset_y', 0)) or 0
    if CFG.damage then CFG.damage.on = choice_on(getv('damage', nil), CFG.damage.on) end
    if CFG.boosters then CFG.boosters.enabled = choice_on(getv('boosters', nil), CFG.boosters.enabled) end
    local av = tonumber(getv('ammo_size', (CFG.ammo and CFG.ammo.big_size) or 38)) or 38
    local rv = tonumber(getv('reserve_size', (CFG.ammo and CFG.ammo.sub_size) or 20)) or 20
    if CFG.ammo then CFG.ammo.big_size = av; CFG.ammo.sub_size = rv end
    if CFG.enemy_hp then CFG.enemy_hp.enabled = choice_on(getv('enemy_hp', nil), CFG.enemy_hp.enabled) end
    if CFG.squad then CFG.squad.enabled = choice_on(getv('squad', nil), CFG.squad.enabled) end
    if CFG.latency then
        CFG.latency.enabled = choice_on(getv('latency', nil), CFG.latency.enabled)
        CFG.latency.size = tonumber(getv('latency_size', CFG.latency.size or 13)) or 13
    end
    if CFG.strat then CFG.strat.enabled = choice_on(getv('strat_hud', nil), CFG.strat.enabled) end
    -- [0.15.27] 战备排布（战备监控的子设置）：战备监控关闭时一律按「血条在上」处理
    local sv = swap_on(getv('swap', nil))
    if sv ~= nil then CFG.swap_health_strat = sv end
    if CFG.swap_health_strat and CFG.strat and CFG.strat.enabled == false then
        log('settings: 战备排布=战备在上，但战备监控关闭 → 忽略（血条保持在上）')
    end
    log('settings: damage=' .. tostring(CFG.damage and CFG.damage.on))
    log('settings: boosters=' .. tostring(CFG.boosters and CFG.boosters.enabled))
    log('settings: ammo_size=' .. tostring(av) .. ' reserve_size=' .. tostring(rv))
    log('settings: applied scale=' .. tostring(CFG.scale) .. ' follow=' .. tostring(CFG.follow and CFG.follow.k))

    watch('official_scale', function(v)
        local off = tonumber(v) or 0.75
        if off < 0.50 then off = 0.50 end
        CFG.scale = off * 0.992
        log(string.format('settings: main_hud=%.2f -> ours=%.3f', off, CFG.scale))
    end)
    watch('squad_native_scale', function(v)
        local n = tonumber(v) or 0.75
        if n < 0.75 then n = 0.75 end
        if CFG.squad then CFG.squad.ui_scale = n / 0.75 end
        log('settings: squad_native=' .. tostring(n) .. ' -> ui_scale=' .. tostring(CFG.squad and CFG.squad.ui_scale or 0))
    end)
    watch('follow', function(v)
        if CFG.follow then CFG.follow.k = tonumber(v) or CFG.follow.k end
    end)
    local function voice_mode_choice(v, current)
        local n = tonumber(v)
        if n then
            n = math.floor(n)
            if n == 1 then return 'off' end
            if n == 2 then return 'sfx' end
            if n == 3 then return 'td2' end
        end
        if type(v) == 'string' then
            local low = v:lower()
            if low == 'off' or v == '关闭' then return 'off' end
            if low == 'sfx' or low == 'sfx only' or v == '仅提示音' then return 'sfx' end
            if low == 'td2' or low:find('isac', 1, true) then return 'td2' end
        end
        return current
    end
    local function manny_chatter_choice(v, current)
        local n = tonumber(v)
        if n then
            n = math.floor(n)
            if n == 1 then return 'low' end
            if n == 2 then return 'normal' end
            if n == 3 then return 'high' end
        end
        if type(v) == 'string' then
            local low = v:lower()
            if low == 'low' or v == '精简' then return 'low' end
            if low == 'normal' or v == '标准' then return 'normal' end
            if low == 'high' or v == '话痨' then return 'high' end
        end
        return current
    end
    local function easter_freq_choice(v, current)
        local n = tonumber(v)
        if n then
            n = math.floor(n)
            if n == 1 then return 'low' end
            if n == 2 then return 'medium' end
            if n == 3 then return 'high' end
        end
        if type(v) == 'string' then
            local low = v:lower()
            if low == 'low' or v == '低' then return 'low' end
            if low == 'medium' or low == 'normal' or v == '中' then return 'medium' end
            if low == 'high' or v == '高' then return 'high' end
        end
        return current
    end
    local function latency_pos_choice(v, current)
        local n = tonumber(v)
        if n then
            n = math.floor(n)
            if n == 1 then return 'safe' end
            if n == 2 then return 'top_left' end
            if n == 3 then return 'mid_left' end
            if n == 4 then return 'off' end
        end
        if type(v) == 'string' then
            local low = v:lower()
            if low == 'safe' or low == 'safe default' or v == '默认安全位' then return 'safe' end
            if low == 'top_left' or low == 'top left' or v == '左上' then return 'top_left' end
            if low == 'mid_left' or low == 'mid left' or v == '左中' then return 'mid_left' end
            if low == 'off' or v == '关闭' then return 'off' end
        end
        return current
    end
    local function ui_lang_choice(v, current)
        local n = tonumber(v)
        if n then
            n = math.floor(n)
            if n == 1 then return 'en' end
            if n == 2 then return 'bi' end
            if n == 3 then return 'zh' end
        end
        if type(v) == 'string' then
            local low = v:lower()
            if low == 'en' or low:find('english', 1, true) then return 'en' end
            if low == 'bi' or low:find('bilingual', 1, true) or v:find('双语', 1, true) then return 'bi' end
            if low == 'zh' or low:find('chinese', 1, true) or v:find('中文', 1, true) then return 'zh' end
        end
        return current
    end
    if CFG.latency then
        CFG.latency.pos = latency_pos_choice(getv('latency_pos', nil), CFG.latency.pos or 'safe')
    end
    local function bind_terminal(key)
        local function apply(v)
            if key=='cue_volume' or key=='voice_volume' then
                local def=(key=='cue_volume') and 30 or 40
                CFG[key]=math.max(0,math.min(100,tonumber(v) or def))
            elseif key=='ui_lang' then
                CFG.ui_lang=ui_lang_choice(v,CFG.ui_lang or 'bi')
            elseif key=='voice_mode' then
                CFG.voice_mode=voice_mode_choice(v,CFG.voice_mode or 'td2')
            elseif key=='manny_chatter' then
                CFG.manny_chatter=manny_chatter_choice(v,CFG.manny_chatter or 'normal')
            elseif key=='easter_freq' then
                CFG.easter_freq=easter_freq_choice(v,CFG.easter_freq or 'low')
            elseif key=='edge_strength' then
                CFG[key]=math.max(0,math.min(1,tonumber(v) or 0.65))
            elseif key=='pulse_alpha' then
                CFG[key]=math.max(0,math.min(1,tonumber(v) or 1.0))
            elseif key=='landmark_range' then
                CFG[key]=math.max(15,math.min(60,tonumber(v) or 38))
            else
                CFG[key]=choice_on(v,CFG[key])
            end
            M3.dirty,M3.effects=true,nil
            if key=='immersive' or key=='reduce_motion' then
                M3.waist_motion,M3.waist_health=nil,nil
            end
            local need_zones=(CFG.voice_mode~='off')
                and (((tonumber(CFG.voice_volume) or 0)>0) or ((tonumber(CFG.cue_volume) or 0)>0))
                and (CFG.jammer_alert~=false)
            if (not CFG.immersive or not CFG.landmarks) and not need_zones then Places.pause() end
            Cue.sync_config()
        end
        apply(getv(key,nil))
        watch(key,apply)
    end
    for _,key in ipairs({'ui_lang','immersive','edge_strength','voice_mode','voice_volume','cue_volume',
        'manny_easter','manny_chatter','radio_ext','easter_banter','easter_freq',
        'jammer_alert','comms_subtitles','hitmarker','warn_badge','pulse_scan','pulse_3d','pulse_3d_rings','holo_pillars','pulse_alpha','throw_arc','rangefinder','ground_compass',
        'signal_loss','landmarks','landmark_range','reduce_motion','double_time','anchor_assist'}) do bind_terminal(key) end
    watch('latency_pos', function(v)
        if CFG.latency then CFG.latency.pos = latency_pos_choice(v, CFG.latency.pos or 'safe') end
        log('settings: latency_pos=' .. tostring(CFG.latency and CFG.latency.pos))
    end)
    watch('waist_motion', function(v)
        CFG.waist_motion = choice_on(v, CFG.waist_motion)
    end)
    watch('waist_strength', function(v)
        CFG.waist_strength = tonumber(v) or CFG.waist_strength
    end)
    watch('follow_mode', function(v)
        if v == 1 or v == 'world' or v == 'World Anchor' or v == '世界锚点随动' then CFG.follow_mode = 'world'
        elseif v == 2 or v == 'screen' or v == 'Screen Elastic' or v == '屏幕弹性随动' then CFG.follow_mode = 'screen'
        elseif v == 3 or v == 'locked' or v == 'Locked' or v == '静态锁定' then CFG.follow_mode = 'locked' end
        M3.waist_motion = nil
        log('settings: follow_mode=' .. tostring(CFG.follow_mode))
    end)
    do
        local function apply_hm_anchor(v)
            if v == 2 or v == 'reticle' or v == 'Follow Reticle' or v == '跟随动态准星' then
                CFG.hitmarker_anchor = 'reticle'
            else
                CFG.hitmarker_anchor = 'fixed'
            end
        end
        apply_hm_anchor(getv('hitmarker_anchor', nil))
        watch('hitmarker_anchor', function(v)
            apply_hm_anchor(v)
            log('settings: hitmarker_anchor=' .. tostring(CFG.hitmarker_anchor))
        end)
    end
    do
        local function apply_perf_preset(v)
            if v == 2 or v == 'low' or v == 'Low Overhead (High FPS)' or v == '低开销（High FPS）' then
                CFG.perf_preset = 'low'
            else
                CFG.perf_preset = 'balanced'
            end
        end
        apply_perf_preset(getv('perf_preset', nil))
        watch('perf_preset', function(v)
            apply_perf_preset(v)
            log('settings: perf_preset=' .. tostring(CFG.perf_preset))
        end)
    end
    do
        local p3s = tonumber(getv('pulse_3d_strength', nil))
        if p3s then CFG.pulse_3d_strength = math.max(1.0, math.min(6.5, p3s)) end
        watch('pulse_3d_strength', function(v)
            local n = tonumber(v)
            if n then CFG.pulse_3d_strength = math.max(1.0, math.min(6.5, n)) end
        end)
    end
    do
        local function apply_pw(v)
            local n = tonumber(v)
            if not n and type(v) == 'string' then n = tonumber(v:match('^(%d+)')) end
            if n then CFG.pulse_waves = math.max(1, math.min(5, math.floor(n + 0.5))) end
        end
        apply_pw(getv('pulse_waves', nil))
        watch('pulse_waves', apply_pw)
    end
    watch('pulse_test', function(v)
        if v == 2 or v == 'Trigger Now' or v == '立即扫描一次' then
            if M3.pulse and M3.pulse.manual_trigger then
                local stp = M3.pulse.state and M3.pulse.state()
                if stp and not stp.me_pos and S.player and S.player.position then
                    stp.me_pos = { S.player.position.x, S.player.position.y, S.player.position.z }
                elseif stp and not stp.me_pos and S.aim_cam then
                    stp.me_pos = { S.aim_cam.x, S.aim_cam.y, S.aim_cam.z }
                end
                M3.pulse.manual_trigger(S.now or 0, stp and stp.ent_n or 0, false)
                log('pulse: manual test triggered', true)
            end
            pcall(mom.set, OPT.ids.pulse_test, 1)
        end
    end)
    watch('ret', function(v)
        if CFG.ret then CFG.ret.enabled = choice_on(v, CFG.ret.enabled ~= false) end
        log('settings: ret=' .. tostring(CFG.ret and CFG.ret.enabled))
    end)
    -- [0.15.24] 位置滑条：拖动即时生效，不用重开游戏
    watch('offset_x', function(v)
        CFG.hud_off_x = tonumber(v) or 0
        log('settings: hud_off_x=' .. tostring(CFG.hud_off_x))
    end)
    watch('offset_y', function(v)
        CFG.hud_off_y = tonumber(v) or 0
        log('settings: hud_off_y=' .. tostring(CFG.hud_off_y))
    end)
    watch('damage', function(v)
        if CFG.damage then CFG.damage.on = choice_on(v, CFG.damage.on) end
        log('settings: damage toggled ' .. tostring(CFG.damage and CFG.damage.on))
    end)
    watch('boosters', function(v)
        if CFG.boosters then CFG.boosters.enabled = choice_on(v, CFG.boosters.enabled) end
        log('settings: boosters toggled ' .. tostring(CFG.boosters and CFG.boosters.enabled))
    end)
    watch('ammo_size', function(v)
        if CFG.ammo then CFG.ammo.big_size = tonumber(v) or CFG.ammo.big_size end
        log('settings: ammo_size=' .. tostring(CFG.ammo and CFG.ammo.big_size))
    end)
    watch('reserve_size', function(v)
        if CFG.ammo then CFG.ammo.sub_size = tonumber(v) or CFG.ammo.sub_size end
        log('settings: reserve_size=' .. tostring(CFG.ammo and CFG.ammo.sub_size))
    end)
    watch('enemy_hp', function(v)
        if CFG.enemy_hp then CFG.enemy_hp.enabled = choice_on(v, CFG.enemy_hp.enabled) end
        if CFG.enemy_hp and CFG.enemy_hp.enabled == false then enemy_clear() end
        log('settings: enemy_hp=' .. tostring(CFG.enemy_hp and CFG.enemy_hp.enabled))
    end)
    watch('squad', function(v)
        if CFG.squad then CFG.squad.enabled = choice_on(v, CFG.squad.enabled) end
        log('settings: squad=' .. tostring(CFG.squad and CFG.squad.enabled))
    end)
    watch('latency', function(v)
        if CFG.latency then CFG.latency.enabled = choice_on(v, CFG.latency.enabled) end
        log('settings: latency=' .. tostring(CFG.latency and CFG.latency.enabled))
    end)
    watch('latency_size', function(v)
        local n = tonumber(v)
        if not n then return end
        if CFG.latency then CFG.latency.size = n end
        log('settings: latency_size=' .. tostring(n))
    end)
    watch('strat_hud', function(v)
        if CFG.strat then CFG.strat.enabled = choice_on(v, CFG.strat.enabled) end
        log('settings: strat_hud=' .. tostring(CFG.strat and CFG.strat.enabled))
    end)
    -- [0.15.27] 战备排布：立即重排；战备监控关着时只记日志、不生效
    watch('swap', function(v)
        local s = swap_on(v)
        if s == nil then return end
        CFG.swap_health_strat = s
        log(string.format('settings: 战备排布=%s（战备监控=%s）',
            s and '战备在上' or '血条在上', tostring(CFG.strat and CFG.strat.enabled)))
    end)

    -- 1.0.67：文字描边粗细（关 / 细 / 标准），用来在游戏里对比性能与观感
    local to_ok = reg('text_outline', {
        type = 'choice', label = EN_MENU and 'Text Outline' or '文字描边', mod = MOD, mod_id = MID,
        choices = EN_MENU and { 'OFF', 'Shadow', 'Full' } or { '关', '单阴影', '标准' }, default = (tonumber(CFG.text_outline) or 2) + 1,
        description = EN_MENU
            and 'Outline mode for native HUD text (Full / Shadow / OFF).'
            or 'HUD 文字的黑色描边：标准 = 每条字画 5 次（4 向描边 + 正文）；单阴影 = 2 次，省性能；关 = 1 次，最省但字会变糊。改完立刻生效。',
    })
    log('settings: register text_outline=' .. tostring(res.text_outline))
    watch('text_outline', function(v)
        local n = outline_choice(v)
        if n == nil then return end
        CFG.text_outline = n
        log('settings: text_outline=' .. tostring(n))
    end)
    do
        local sv = getv('text_outline', nil)
        local n = sv ~= nil and outline_choice(sv) or nil
        if n then CFG.text_outline = n end
    end

    -- 1.0.57：弹药卡上方的「射击模式卡」总开关
    local wm_ok = reg('wm_card', {
        type = 'choice', label = EN_MENU and 'Weapon Mode Card' or '射击模式卡', mod = MOD, mod_id = MID,
        choices = EN_MENU and { 'ON', 'OFF' } or { '开', '关' }, default = (CFG.wm_card ~= false) and 1 or 2,
        description = EN_MENU
            and 'Show the compact fire-mode / ammo-type / zeroing strip above the ammo tile.'
            or '弹药卡上方那张卡：显示当前开火模式（自动 / 半自动 / 三连发 / 安全 / 不安全）和弹种（穿甲 / 高射 / 飞镖 / 眩晕…）。关 = 整张卡不显示，其余 HUD 不受影响。',
    })
    log('settings: register wm_card=' .. tostring(wm_ok))
    watch('wm_card', function(v)
        CFG.wm_card = choice_on(v, CFG.wm_card ~= false)
        if not CFG.wm_card then
            S.wm_text, S.wm_mode, S.wm_ammo, S.wm_zero = nil, nil, nil, nil
        end
        log('settings: wm_card=' .. tostring(CFG.wm_card))
    end)
    return true
end

-- Forward-declare S so maybe_register() never references a nil global when MDL3.settings loads late.
local S

-- MDL3 可能比本 MOD 晚加载 / 选项页尚未就绪：最多每 1.5 秒重试一次
local function maybe_register()
    if OPT.registered then return end
    local now = (type(S) == 'table' and tonumber(S.now)) or 0
    if (now - (OPT.last_try or -99)) <= 1.5 then return end
    OPT.last_try = now
    pcall(register_settings)
end

Render.log = log   -- 让 hud_render 里的 E1 试验也能写日志
if RenderM3 then RenderM3.log = log end

S = {
    enabled        = false,
    on_update_seen = false,
    now            = 0,
    errors         = 0,
    ui_open        = false,

    player         = nil,
    players        = nil,
    health         = 1,
    stamina        = 1,

    rounds         = nil,
    capacity       = nil,
    mags           = nil,
    reserve        = nil,
    ammo_mode      = nil,
    weapon_name    = nil,
    grenades       = nil,
    stims          = nil,
    aiming         = false,
    anchor_x       = nil,
    anchor_y       = nil,
    target_x       = nil,
    target_y       = nil,
    stratagems     = nil,
    incoming       = {},
    boosters       = nil,
    booster_next   = 0,

    flash_until    = 0,
    next_refresh   = 0,
    sub            = nil,

    -- 0.14.94：事件合流 + 断流检测
    sub_died       = nil,
    sub_blast      = nil,
    sub_enemy      = nil,
    sub_enemy_died = nil,
    q              = nil,
    q_idx          = nil,
    q_next         = 0,
    q_err          = 0,
    hub_gen        = 0,
    hub_backoff    = 0.5,
    hub_retry_at   = 0,
    mt_last        = nil,
    mt_same        = 0,
    flow_bad       = false,
}

-- ============================================================
-- 数据层（全部只读）
-- ============================================================

-- [HD2Data] 本地玩家
function M.refresh_player()
    local d = rawget(_G, 'HD2Data')
    if type(d) ~= 'table' or type(d.player) ~= 'function' then return nil end
    local ok, p = pcall(d.player)
    if ok and type(p) == 'table' then
        S.player = p
        -- 诊断：机甲/载具会换化身实体，这里记下 entity/unit/hp_max 的变化，用来做载具识别
        if p.entity ~= S.last_avatar then
            S.last_avatar = p.entity
            log(string.format('avatar: entity=%s unit=%s hp=%s/%s', tostring(p.entity),
                tostring(p.unit), tostring(p.health), tostring(p.health_max)))
        end
        return p
    end
    S.player = nil
    return nil
end

-- [HD2Data] 武器与弹药；player_ammo() 只有一个返回值，比 player() 贵，降频调用
-- 弹药模式（弹匣武器 / 逐发装填）不写死任何武器表：每 0.1 秒观察一次
--   "开火后备弹怎么变"，用证据投票自动判定，换枪后继续学习。
--   弹药武器：一次装满 → 备弹 -1，弹匣数 +满
--   逐发装填：每压一发 → 备弹 -1，弹匣数 +1（一枪一枪地变）
local AMMO = { rec = {}, names = {} }

function M.ammo_rec(id)
    local r = AMMO.rec[id]
    if not r then
        r = { ev_mag = 0, ev_shell = 0 }
        AMMO.rec[id] = r
    end
    return r
end

-- 用观察到的证据决定显示方式；证据不足时返回 nil（显示原始备弹数，不猜）
local function ammo_mode(r)
    if r.ev_shell - r.ev_mag >= 2 then return 'shell' end
    if r.ev_mag - r.ev_shell >= 2 then return 'mag' end
    return nil
end

function M.ammo_observe(r, id, rounds, cap, mags)
    -- 同一把武器、上一次采样有效，才做差分
    if r.id == id and r.rounds and r.mags and rounds and mags then
        local dR = rounds - r.rounds
        local dM = mags - r.mags
        -- 把膛内那一发也算进 rounds（4 容量的霰弹枪能读到 4，16 容量的枪能读到 17）
        local full = cap and (rounds + 0.5 >= cap)

        -- 装填"回合"统计：从开始补弹到装满，累计"补了多少发"和"掉了多少备弹"
        -- 霰弹/逐发：补几发就掉几发（比值≈1）
        -- 弹匣：掉 1 个匣、补一大截（比值≈容量）
        if dR > 0 or dM < 0 then
            if not r.ep then r.ep = { gained = 0, lost = 0, idle = 0 } end
            if dR > 0 then r.ep.gained = r.ep.gained + dR end
            if dM < 0 then r.ep.lost = r.ep.lost - dM end
            r.ep.idle = 0
        elseif r.ep then
            r.ep.idle = r.ep.idle + 1
        end

        local settle = false
        if r.ep then
            if full and dR <= 0 and dM >= 0 then settle = true
            elseif r.ep.idle >= 30 then settle = true end       -- 3 秒没动静也结算
        end
        if settle then
            local g, l = r.ep.gained, r.ep.lost
            if l >= 2 and g > 0 and (g / l) <= 1.5 then
                r.ev_shell = r.ev_shell + 1                      -- 补几发掉几发 → 逐发装填
            elseif l == 1 and g >= 3 then
                r.ev_mag = r.ev_mag + 1                          -- 掉一个匣补一大截 → 弹匣武器
            end
            r.ep = nil
        end
    end
    r.id, r.rounds, r.cap, r.mags = id, rounds, cap, mags
end

local function has_ammo(t)
    return type(t) == 'table' and tonumber(t.rounds) ~= nil
end

-- 手里拿着手雷/针剂时，手持物没有弹药字段 → 回退到主武器，避免 HUD 变成 '--'
function M.held_weapon(p)
    local w = p.weapon
    if has_ammo(w) then return w, 'held' end
    -- 炮手位（机甲/坦克/榴弹墙/重机枪支架）：Data Hub 若上报了一个"没有弹药字段"的手持物，
    -- 不要再回退到随身武器 —— 否则 HUD 会显示步枪的 4/24，误导性比显示 '--' 更强。
    -- 注意排除 held_item（手里拿着手雷/针剂），那种情况本来就该回退到主武器。
    if type(w) == 'table' and w.slot ~= nil and w.slot ~= 'held_item'
        and w.category ~= nil and w.category ~= 5 and (CFG.strat_no_fallback ~= false) then
        if S.mounted_id ~= w.entity then
            S.mounted_id = w.entity
            log('ammo: no-ammo weapon slot=' .. tostring(w.slot) .. ' cat=' .. tostring(w.category) .. ' -> show --')
        end
        return w, 'mounted'
    end
    local lo = p.loadout
    if type(lo) == 'table' then
        for _, k in ipairs({ 'primary', 'support', 'secondary' }) do
            local t = lo[k]
            if has_ammo(t) then return t, k end
        end
    end
    return w, 'held'
end

-- 诊断探针（CFG.debug_probe）：把 Data Hub 在"载具/固定武器"状态下的原始读数记下来。
-- 目的：确认机甲、坦克、榴弹墙、部署重机枪这几种情况，weapon / avatar / loadout 到底哪个字段变了。
function M.probe_vehicle(p)
    local w = p.weapon
    local lo = p.loadout or {}
    local we, cat, slot = w and w.entity, w and w.category, w and w.slot
    local key = table.concat({
        tostring(p.entity), tostring(we), tostring(cat),
        tostring(lo.primary and lo.primary.entity), tostring(lo.support and lo.support.entity),
    }, '|')
    local changed = key ~= S.probe_key
    local due = (S.now - (S.probe_t or -99)) >= 5
    if not changed and not due then return end
    S.probe_key, S.probe_t = key, S.now
    -- 第一次打印 player 和 weapon 的全部字段名，看有没有 vehicle / seat 这类字段
    if not S.probe_keys then
        S.probe_keys = true
        local function keys(t)
            local ks = {}
            if type(t) == 'table' then for k in pairs(t) do ks[#ks + 1] = tostring(k) end end
            table.sort(ks)
            return table.concat(ks, ',')
        end
        log('probe keys: player={' .. keys(p) .. '}')
        log('probe keys: weapon={' .. keys(p.weapon) .. '}')
    end
    log(string.format('probe: life=%s avatar=%s unit=%s hp=%s/%s | w=%s cat=%s slot=%s r=%s cap=%s mags=%s max=%s | lo.p=%s lo.s=%s lo.sec=%s',
        tostring(p.life), tostring(p.entity), tostring(p.unit), tostring(p.health), tostring(p.health_max),
        tostring(we), tostring(cat), tostring(slot),
        tostring(w and w.rounds), tostring(w and w.capacity), tostring(w and w.mags), tostring(w and w.mags_max),
        tostring(lo.primary and lo.primary.entity), tostring(lo.support and lo.support.entity), tostring(lo.secondary and lo.secondary.entity)))
end

-- [1.0.31] 哪些武器没有第三人称准星：优先用枪名；拿不到名字就按 Data Hub 弹药指纹认。
-- 指纹来自 1.0.30 探针实测：APW-1 支援/7 发、AMW-20 支援/5 发、R-40 主武器/10 发。
-- 以后加枪只改这里；认错了就删掉对应那行。
local function ret_kind(w, name)
    if CFG.ret and CFG.ret.all_weapons then return 'ALL' end
    -- [1.0.77] 黄蜂（StA-X3 W.A.S.P.）不需要补准星：本来就有，且弹容指纹会误撞 AMW-20 的 5 发。
    if type(w) == 'table' and w.entity ~= nil then
        local e = tostring(w.entity)
        if e == '14733648658679365221'    -- 武器模型
            or e == '747660740534049118'  -- 支架/发射器
            or e == '13330286337704337139' -- 背包
        then
            return nil
        end
    end
    if type(name) == 'string' and name ~= '' then
        local n = name:lower()
        if n:find('wasp') or n:find('w%.a%.s%.p') then return nil end
        if n:find('apw') then return 'APW-1' end
        if n:find('sightliner') or n:find('r%-40') or n:find('r40') then return 'R-40' end
        if n:find('apex') or n:find('amw') then return 'AMW-20' end
    end
    if type(w) ~= 'table' then return nil end
    local cap, cat, slot = tonumber(w.capacity), tonumber(w.category), w.slot
    if slot == 'support' and cat == 3 and cap == 7 then return 'APW-1' end
    if slot == 'support' and cat == 3 and cap == 5 then return 'AMW-20' end
    if slot == 'primary'  and cat == 1 and cap == 10 then return 'R-40' end
    return nil
end

function M.refresh_ammo()
    local d = rawget(_G, 'HD2Data')
    if type(d) ~= 'table' or type(d.player_ammo) ~= 'function' then return end
    local ok, p = pcall(d.player_ammo)
    if not ok or type(p) ~= 'table' then return end

    if CFG.debug_probe then pcall(M.probe_vehicle, p) end

    local w, wsrc = M.held_weapon(p)
    if type(w) == 'table' then
        local rounds = tonumber(w.rounds)
        local cap    = tonumber(w.capacity)
        local mags   = tonumber(w.mags)
        local id     = w.entity

        if id ~= nil then
            local r = M.ammo_rec(id)
            r.name = r.name or AMMO.names[id]
            M.ammo_observe(r, id, rounds, cap, mags)
            local mode = ammo_mode(r)
            if mode ~= r.mode then
                r.mode = mode
                log(string.format('ammo mode: %s id=%s -> %s  (mag_ev=%d shell_ev=%d cap=%s mags=%s max=%s)',
                    tostring(r.name or '?'), tostring(id), tostring(mode or 'unknown'),
                    r.ev_mag, r.ev_shell, tostring(cap), tostring(mags), tostring(w.mags_max)))
            end
            S.ammo_mode = mode
            S.weapon_name = r.name
            if id ~= S.last_weapon then
                S.last_weapon = id
                local bp = type(p.backpack) == 'table' and p.backpack or nil
                log(string.format('weapon: id=%s src=%s name=%s cat=%s slot=%s rounds=%s cap=%s mags=%s mags_max=%s fed=%s mags_bp=%s | backpack=%s | avatar unit=%s entity=%s hp_max=%s',
                    tostring(id), tostring(wsrc), tostring(r.name or '?'), tostring(w.category), tostring(w.slot),
                    tostring(rounds), tostring(cap), tostring(mags), tostring(w.mags_max),
                    tostring(w.backpack_fed), tostring(w.mags_backpack),
                    bp and string.format('count=%s max=%s type=%s', tostring(bp.count), tostring(bp.max), tostring(bp.type)) or 'nil',
                    tostring(p.unit), tostring(p.entity), tostring(p.health_max)))
                -- [1.0.31] 认「原本没有第三人称准星」的三把枪
                local rk = ret_kind(w, r.name)
                if rk ~= S.ret_kind then
                    S.ret_kind = rk
                    log('ret: weapon=' .. tostring(rk or 'none'))
                end
            end
        end


        S.rounds   = rounds
        S.capacity = cap
        S.mags     = mags
        S.mags_max = tonumber(w.mags_max)
        S.mounted_id = (wsrc == 'mounted') and w.entity or nil
        S.ammo_type = w.ammo_type
        S.heat      = w.heat
        -- 兼容旧字段：备弹统一按"备用数量"原样显示
        S.reserve  = mags and math.floor(mags) or nil
    end

    -- 背包类型（复用 tick 的 1s 缓存 S.backpacks，避免重复调用 D.backpacks()）
    if (S.pack_at or -1) == -1 or (S.now or 0) - (S.pack_at or -1) > 1.0 then
        S.pack_at = S.now or 0
        S.pack_type, S.pack_fill = nil, nil
        local arr = S.backpacks
        if type(arr) ~= 'table' and S.in_mission == true and not S.ui_open then
            local d = rawget(_G, 'HD2Data')
            if type(d) == 'table' and type(d.backpacks) == 'function' then
                local ok, rows = pcall(d.backpacks)
                if ok and type(rows) == 'table' then
                    arr = rows
                    S.backpacks = rows
                    S.backpacks_at = S.now or 0
                end
            end
        end
        if type(arr) == 'table' then
            for _, row in ipairs(arr) do
                if type(row) == 'table' and row.is_local and type(row.backpack) == 'table' then
                    S.pack_type = row.backpack.type
                    S.pack_fill = tonumber(row.backpack.fill)
                    break
                end
            end
        end
    end
    local ptype = S.pack_type

    -- 背包供弹判定（只影响弹药卡，不动血条/战备）
    --   护卫犬不算武器弹箱
    --   support：武器完全没有弹药字段（重机枪那种）→ 只有像样的弹箱(≥50)才算 belt
    --            有弹药字段 → 弹箱要与容量同量级（0.5×~6×）才算 spare/belt
    --   held_item：手持物无弹药 + 背包 ≤50 → pack（C4）
    local bp = type(p.backpack) == 'table' and p.backpack or nil
    local bmax = tonumber(bp and bp.max)
    local atype = type(w) == 'table' and w.ammo_type or nil
    local slot = type(w) == 'table' and w.slot or nil
    local has_ammo = type(w) == 'table'
        and (w.rounds ~= nil or w.capacity ~= nil or w.mags ~= nil)
    local kind = nil
    -- 0.15.30 弹药背包判定：
    --   ① AWM 家族（cap=5、无 mags/mags_max 数据）的背包就是 4 发备弹，认；
    --   ② 其余武器：背包上限必须 >4（排除补给背包的 4 次使用量），且与容量同量级；
    --   ③ 单发武器（cap<=1）同样要求 bmax>4 —— 4/4 一律按补给背包处理。
    local wmag = tonumber(type(w) == 'table' and w.mags or nil)
    local wmmax = tonumber(type(w) == 'table' and w.mags_max or nil)
    if type(w) == 'table' and bp and bmax and atype ~= 'heat' and ptype ~= 'guard_dog' then
        local cap = tonumber(w.capacity)
        if slot == 'support' then
            if not has_ammo then
                if bmax >= 50 then kind = 'belt' end
            elseif cap and cap > 0 and cap <= 64 then
                local awm_family = (cap == 5) and (wmag == nil or wmag == 0)
                    and (wmmax == nil or wmmax == 0)
                if awm_family and bmax >= 2 then
                    kind = 'spare'
                elseif bmax > 4 and bmax >= cap * 0.5 and bmax <= cap * 6 + 2 then
                    kind = 'spare'
                end
            end
        elseif slot == 'held_item' or w.category == 5 then
            if not has_ammo and bmax <= 50 then
                kind = 'pack'
            end
        end
    end
    -- 0.15.26：mbp 先取，日志里才能打到真实值（原来在日志后面才声明，日志总是 nil）
    local mbp = tonumber(type(w) == 'table' and w.mags_backpack or nil)
    local capv = tonumber(type(w) == 'table' and w.capacity or nil)
    if kind ~= S.fed_kind then
        log(string.format('fed: kind=%s ammo_type=%s cap=%s mags_max=%s mags_bp=%s bp=%s/%s ratio=%s',
            tostring(kind), tostring(atype), tostring(capv),
            tostring(w and w.mags_max), tostring(mbp),
            tostring(bmax and bp.count), tostring(bmax),
            (capv and capv > 0 and bmax) and string.format('%.2f', bmax / capv) or '-'))
    end
    S.mags_backpack = mbp
    -- 弹匣内的备弹 = mags - 背包那部分（Compact-HUD 的做法，比直接看 mags 准）
    local body = tonumber(type(w) == 'table' and w.mags or nil)
    S.body_mags = (body and mbp) and math.max(0, body - mbp) or body
    if kind ~= nil and bp then S.weapon_pack_entity = bp.entity end
    S.fed_kind = kind
    S.ammo_fed = (kind ~= nil)
    S.ammo_fed_kind = kind
    S.backpack_ammo = kind and (mbp or tonumber(bp and bp.count)) or nil
    S.backpack_max = kind and tonumber(bp and bp.max) or nil
    -- 左下角「补」那一格只给补给背包（固定 4 次）；其余背包都是战备的弹药包，一律不画在那
    -- AWM「尖峰」的背包也是 4 次，不能只看 max==4：
    -- 背包供弹的 AWM 在 loadout 里是 cap=5 / mags=0 / mags_max=0，
    -- 拿着别的武器时它仍然在 loadout 里，靠这个把 AWM 背包和补给背包分开。
    local awm_pack = false
    if kind == nil and bp and tonumber(bp.max) == 4 then
        local lo = type(p.loadout) == 'table' and p.loadout or nil
        if lo then
            for _, slot_name in ipairs({ 'support', 'primary', 'secondary' }) do
                local it = lo[slot_name]
                if type(it) == 'table' then
                    local cap = tonumber(it.capacity)
                    local mmax = tonumber(it.mags_max)
                    local mags = tonumber(it.mags)
                    if cap == 5 and (mmax == nil or mmax == 0) and (mags == nil or mags == 0) then
                        awm_pack = true
                        if not S.awm_pack_logged then
                            S.awm_pack_logged = true
                            log('backpack: AWM spike pack detected in loadout.' .. tostring(slot_name) .. ', skip supply cell')
                        end
                        break
                    end
                end
            end
        end
    end
    -- [0.15.35] 补给格（左下角「补」4/4）只给补给背包。
    --   Guard Dog / Rover / Dog Breath / Hot Dog 这些护卫犬的背包 type 也是 'guard_dog'，
    --   它们的 refills 正好是 4 次，会被 max==4 误判成补给背包 —— 必须排除。
    S.backpack = (kind == nil and bp and tonumber(bp.max) == 4 and not awm_pack
        and ptype ~= 'guard_dog') and bp or nil
    -- Slice 3 (v2): expose all 9+ real D.backpacks() types for the top 20-seg white rail.
    -- Strictly hide when absent or 'other'.
    if bp and ptype ~= nil and ptype ~= 'other' then
        local valid_types = {
            deposit = true, shield = true, directional_shield = true,
            jump_pack = true, hover_pack = true, recharge = true,
            health = true, warp_pack = true, guard_dog = true, explosive = true,
        }
        if valid_types[ptype] then
            local fill = tonumber(bp.fill)
            if fill == nil then
                local c, m = tonumber(bp.count), tonumber(bp.max)
                if c and m and m > 0 then fill = c / m end
            end
            local recharging = (type(bp.shield) == 'table' and bp.shield.recharging == true)
                or (bp.cooling == true) or (bp.ready == false and bp.in_use ~= true)
            S.pack_bar = (fill ~= nil) and {
                type = ptype, fill = fill, low = bp.low == true, recharging = recharging,
            } or nil
        else
            S.pack_bar = nil
        end
    else
        S.pack_bar = nil
    end

    -- [HD2Data] 手雷 / 针剂数量
    S.grenades = tonumber(p.grenades)
    S.stims    = tonumber(p.stims)
end

-- [HD2Data 0.6] 本地玩家 booster / 状态效果（只取本地玩家，最多留 4 条给 HUD）
function M.refresh_buffs()
    local d = rawget(_G, 'HD2Data')
    if type(d) ~= 'table' or type(d.buffs) ~= 'function' then S.buffs = nil; return end
    local ok, b = pcall(d.buffs)
    if not ok or type(b) ~= 'table' or type(b.players) ~= 'table' then S.buffs = nil; return end
    for _, pl in ipairs(b.players) do
        if type(pl) == 'table' and pl.is_local then
            local eff = {}
            for _, e in ipairs(type(pl.effects) == 'table' and pl.effects or {}) do
                if type(e) == 'table' then
                    local left = tonumber(e.time_left)
                    if left == nil or left > 0 then
                        eff[#eff + 1] = {
                            label = tostring(e.label or e.type or '?'),
                            left  = left,
                        }
                        if #eff >= 4 then break end
                    end
                end
            end
            S.buffs = {
                booster = (type(pl.booster) == 'table' and pl.booster.name) and tostring(pl.booster.name) or nil,
                effects = eff,
            }
            return
        end
    end
    S.buffs = nil
end

-- Booster object IDs belong to one session and owner. They are cleared whenever
-- the topology changes, including migration that keeps the same session handle.
local BOOSTER_OBJECTS, booster_scan_seat = {}, 1

local function booster_object(scope, key)
    local gs, session = scope.gs, scope.session
    local objects = TeamNet.call(gs, 'objects_owned_by', session, scope.peers[key])
    if type(objects) ~= 'table' then return nil end
    local scanned = 0
    for _, id in pairs(objects) do
        scanned = scanned + 1
        if scanned > 1024 then break end
        if type(id) == 'number' and id >= 0 and id < math.huge and id == math.floor(id)
            and TeamNet.call(gs, 'game_object_exists', session, id) == true
            and TeamNet.call(gs, 'game_object_is_type', session, id, 'un6y1d') == true then
            return id
        end
    end
end

function M.refresh_boosters(scope)
    if not scope or not (CFG.boosters and CFG.boosters.enabled ~= false) then
        S.boosters = nil
        return
    end
    local gs, session = scope.gs, scope.session
    local rows, scan_key = {}, nil
    local count = math.min(4, #scope.order)
    for offset = 0, count - 1 do
        local seat = (booster_scan_seat + offset - 1) % count + 1
        local key = scope.order[seat]
        if not BOOSTER_OBJECTS[key] then
            scan_key, booster_scan_seat = key, seat % count + 1
            break
        end
    end
    for seat = 1, count do
        local key = scope.order[seat]
        local obj = BOOSTER_OBJECTS[key]
        if key == scan_key then obj = booster_object(scope, key) end
        if obj then
            local exists = TeamNet.call(gs, 'game_object_exists', session, obj)
            local owner = exists == true and TeamNet.peer_key(TeamNet.call(gs, 'game_object_owner', session, obj))
            if owner == key and TeamNet.call(gs, 'game_object_is_type', session, obj, 'un6y1d') == true then
                BOOSTER_OBJECTS[key] = obj
                local index = TeamNet.call(gs, 'game_object_field', session, obj, 'index')
                local booster = TeamNet.call(gs, 'game_object_field', session, obj, 'booster')
                if type(index) == 'number' and type(booster) == 'number' and booster >= 1
                    and booster <= 20 and booster == math.floor(booster) then
                    rows[#rows + 1] = { index = index, booster = booster, seat = seat,
                        peer = key, is_local = key == scope.mine }
                end
            else
                BOOSTER_OBJECTS[key] = nil
            end
        end
    end
    S.boosters = rows
end

local function clear_team_data()
    S.players, S.players_t, S.boosters, S.latency = nil, nil, nil, nil
    S.backpacks, S.squad_strats = nil, nil
    M3.sq, M3.sqb = nil, nil
    BOOSTER_OBJECTS, booster_scan_seat = {}, 1
end

function M.reset_multiplayer()
    S.team_scope, S.team_at, S.team_ready, S.team_supported = nil, nil, nil, nil
    clear_team_data()
end

function M.refresh_multiplayer(hub)
    local squad = CFG.squad and CFG.squad.enabled ~= false
    local boosters = CFG.boosters and CFG.boosters.enabled ~= false
    local latency = CFG.latency and CFG.latency.enabled ~= false
    if not S.in_mission or not S.landed or S.ui_open or S.locked or S.hud_off
        or not (squad or boosters or latency) then
        if S.team_at then M.reset_multiplayer() end
        return
    end

    local now = S.now
    local sample = now >= (S.team_at or 0)
    if sample then
        local scope, supported = TeamNet.capture()
        local same = TeamNet.same(scope, S.team_scope)
        if not same and (scope or S.team_scope or supported ~= S.team_supported) then
            if S.team_scope then
                Places.pause()
                S.incoming,S.call_ids,S.pips={},{},{}
                M3.effects=nil
            end
            clear_team_data()
        end
        S.team_scope, S.team_supported, S.team_ready = scope, supported, same
        S.team_at = now + 0.5
    end

    if not squad then
        S.players, S.players_t = nil, nil
    elseif (S.team_ready or S.team_supported == false) and now >= (S.players_t or 0) then
        -- 2.8.10 (P0 perf): Drop players(true) from 20Hz to 3Hz (2Hz in Low Overhead) to cut E_BUDGET.
        S.players_t = now + ((CFG.perf_preset == 'low') and 0.50 or 0.33)
        local players = TeamNet.call(hub, 'players', true)
        S.players = nil  -- Never carry the previous snapshot across an error or missing result.
        if type(players) == 'table' then
            local scope, rows = S.team_scope, {}
            for _, p in ipairs(players) do
                if type(p) == 'table' then
                    local peer = TeamNet.peer_key(p.peer)
                    if not scope or (peer and (scope.peers[peer] or peer == scope.mine)) then
                        rows[#rows + 1] = p
                    end
                end
            end
            S.players = rows
        end
    end

    if not latency then S.latency = nil end
    if not boosters then S.boosters = nil end
    if sample and S.team_ready then
        if latency then S.latency = team_latency(S.team_scope, S.players) end
        if boosters then M.refresh_boosters(S.team_scope) end
    end
end

-- [原生] 载具血条：接口抄自 DRIVER HUD 1.6.5
--   链路：owned → is_type(id,'un6y1d') 玩家 → field(player,'baegche') 化身
--        → batched(avatar)[64][25] 载具引用（32767 = 没上车）
--   车型判据（DRIVER 的 hull_sig，第 95 行）：对车体做 batched，f[15] 是最大血量、
--        f[30] 是当前血量；FRV 车体满血恒为 8000，其它值按坦克处理。
--   血量兜底：命名字段 sd7m7FWA / nZ5Vxt8x（范围校验 max∈(0,1e7]、hp∈[0,max]）。
-- 崩过两次，所以严格照 DRIVER 的守卫：
--   · 令牌桶 4 个、每秒补 40、每帧 ≤4 —— 预算耗尽就放弃这一帧，不排队重试
--   · 调 batched 前紧邻 game_object_exists，不是 true 就不调
--   · 同一对象一帧只取一次快照
local VEH = {
    player = nil, ref = nil, hp = nil, max = nil, active = false, kind = nil,
    tokens = 4, clock = 0, frame = -1, count = 0,
    snap = {}, logged = nil, probe_at = 0,
}

local function veh_diag(msg)
    if VEH.diag_msg ~= msg then
        VEH.diag_msg = msg
        log('vehicle: ' .. msg)
    end
end

local function veh_call(f, ...)
    if type(f) ~= 'function' then return nil end
    local ok, v = pcall(f, ...)
    if ok then return v end
    return nil
end

-- 预算受控的 batched 读取；返回 table 或 nil
function M.veh_batch(session, GS, id, now)
    local cached = VEH.snap[id]
    if cached then return cached end
    local dt = now - (VEH.clock or now)
    if dt > 0 then
        VEH.tokens = math.min(4, (VEH.tokens or 4) + dt * 40)
        VEH.clock = now
    end
    local frame = math.floor(now * 60)
    if VEH.frame ~= frame then VEH.frame, VEH.count = frame, 0 end
    if (VEH.tokens or 0) < 1 or (VEH.count or 0) >= 4 then return nil end
    if type(id) ~= 'number' or type(GS.game_object_field_batched) ~= 'function' then return nil end
    if veh_call(GS.game_object_exists, session, id) ~= true then return nil end
    VEH.tokens = VEH.tokens - 1
    VEH.count = VEH.count + 1
    local ok, f = pcall(GS.game_object_field_batched, session, id, {})
    if not ok or type(f) ~= 'table' then return nil end
    VEH.snap[id] = f
    return f
end

function M.refresh_vehicle(now)
    if (VEH.next or 0) > now then return end
    VEH.next = now + 0.25
    local sr = rawget(_G, 'stingray') or rawget(_G, 's3d')
    if type(sr) ~= 'table' then veh_diag('no stingray/s3d'); return end
    local N, GS = sr.Network, sr.GameSession
    if type(N) ~= 'table' or type(GS) ~= 'table' then
        veh_diag(string.format('no Network/GameSession (N=%s GS=%s)', type(N), type(GS)))
        return
    end
    local session = veh_call(N.game_session, N)
    local peer = veh_call(N.peer_id, N)
    if session == nil or peer == nil then VEH.active = false; veh_diag('no session/peer'); return end

    -- 玩家对象：缓存 + exists 校验
    local player = VEH.player
    if player ~= nil and veh_call(GS.game_object_exists, session, player) ~= true then player = nil end
    if player == nil then
        local owned = veh_call(GS.objects_owned_by, session, peer)
        if type(owned) == 'table' then
            for _, id in pairs(owned) do
                -- 0 是合法的：本地玩家的对象 id 就是 0（0.14.33 加了 id>0 反而把链路整条切断）
                if type(id) == 'number'
                    and veh_call(GS.game_object_is_type, session, id, 'un6y1d') == true then
                    player = id
                    break
                end
            end
        end
        VEH.player = player
    end
    if player == nil then VEH.active, VEH.ref, VEH.kind = false, nil, nil veh_diag('no player object') return end

    local avatar = veh_call(GS.game_object_field, session, player, 'baegche')
    if type(avatar) ~= 'number' or avatar <= 0 then VEH.active, VEH.ref, VEH.kind = false, nil, nil veh_diag('no avatar (baegche)') return end
    if veh_call(GS.game_object_exists, session, avatar) ~= true then
        VEH.active, VEH.ref, VEH.kind = false, nil, nil
        return
    end

    -- 车内探测：人上车后 [64][25] 恒为 32767（人换了对象）。此时把几个候选对象的
    -- [64] 表打出来，找出真正的载具引用在哪一格。每 2 秒一次，最多 30 行。
    local function veh_dump64(tag, f)
        if type(f) ~= 'table' then
            log('dump ' .. tag .. ': no fields')
            return
        end
        local p64 = f[64]
        if type(p64) ~= 'table' then
            log(string.format('dump %s: f[64]=%s', tag, type(p64)))
            return
        end
        local parts = {}
        for k, v in pairs(p64) do
            local tv = type(v)
            if tv == 'number' then
                parts[#parts + 1] = tostring(k) .. '=' .. tostring(v)
            elseif tv == 'table' then
                parts[#parts + 1] = tostring(k) .. '=tbl'
            end
        end
        table.sort(parts)
        log(string.format('dump %s [64]: %s', tag, table.concat(parts, ' ')))
    end

    local af = M.veh_batch(session, GS, avatar, now)
    if type(af) ~= 'table' then veh_diag('avatar batch budget/failed') end
    local veh = type(af) == 'table' and type(af[64]) == 'table' and af[64][25] or nil
    if type(veh) ~= 'number' or veh <= 0 or veh == 32767 then
        VEH.active, VEH.ref, VEH.kind = false, nil, nil
        VEH.hp, VEH.max = nil, nil
        veh_diag(af and 'not seated (32767)' or 'no ref')
        -- 候选 ID 扫描已删除：会对 mounted 武器 ±4 的任意 id 调原生函数，
        -- 一旦命中无效对象就是进程级崩溃（0.14.44 那次疑似它），pcall 兜不住。
        return
    end

    VEH.ref = veh
    VEH.active = true

    -- 车型：照 DRIVER 的 profiles 表用类型 id 判（一次调用，最稳）
    --   MJAkcNku = 机枪 FRV，3LHk6DNB = 补给 FRV，rHVbvgIu = 坦克车体
    local is_hmg    = veh_call(GS.game_object_is_type, session, veh, 'MJAkcNku') == true
    local is_supply = veh_call(GS.game_object_is_type, session, veh, '3LHk6DNB') == true
    local is_tank   = veh_call(GS.game_object_is_type, session, veh, 'rHVbvgIu') == true
    local f10 = type(hf) == 'table' and tonumber(hf[10]) or nil
    local f15 = type(hf) == 'table' and tonumber(hf[15]) or nil
    local f24 = type(hf) == 'table' and tonumber(hf[24]) or nil
    local f25 = type(hf) == 'table' and tonumber(hf[25]) or nil
    local f30 = type(hf) == 'table' and tonumber(hf[30]) or nil

    -- 血量：FRV 在第 25 格（补给第 24 格），最大值第 10 格；坦克是 f[30] / f[15]
    local hp, mx
    if is_hmg or is_supply then
        VEH.kind = 'FRV'
        hp = is_supply and f24 or f25
        mx = f10
    elseif is_tank then
        VEH.kind = 'TANK'
        hp, mx = f30, f15
    else
        VEH.kind = 'UNKNOWN'
    end

    -- 兜底：命名字段（范围校验 max∈(0,1e7]、hp∈[0,max]）
    local oknum = type(mx) == 'number' and mx == mx and mx > 0 and mx <= 10000000
        and type(hp) == 'number' and hp == hp and hp >= 0 and hp <= mx
    if not oknum then
        local hp2 = veh_call(GS.game_object_field, session, veh, 'sd7m7FWA')
        local mx2 = veh_call(GS.game_object_field, session, veh, 'nZ5Vxt8x')
        if type(mx2) == 'number' and mx2 == mx2 and mx2 > 0 and mx2 <= 10000000
            and type(hp2) == 'number' and hp2 == hp2 and hp2 >= 0 and hp2 <= mx2 then
            hp, mx = hp2, mx2
            if VEH.kind == 'UNKNOWN' then
                VEH.kind = (mx <= 3000) and 'FRV' or 'TANK'
            end
        end
    end
    VEH.hp, VEH.max = hp, mx

    -- 诊断：1 秒一行（f15/f30 用来确认车型判据）
    if now >= (VEH.probe_at or 0) then
        VEH.probe_at = now + 1
        log(string.format('vehicle: ref=%s kind=%s hp=%s max=%s f15=%s f30=%s',
            tostring(veh), tostring(VEH.kind), tostring(VEH.hp), tostring(VEH.max),
            tostring(f10), tostring(f15)) .. string.format(' f24=%s f25=%s f30=%s',
            tostring(f24), tostring(f25), tostring(f30)))
    end
end

-- [HD2Data] 是否在举镜瞄准（决定 HUD 是否下移）
function M.refresh_aim()
    local d = rawget(_G, 'HD2Data')
    if type(d) ~= 'table' or type(d.aim) ~= 'function' then return end
    local ok, a = pcall(d.aim)
    if ok and type(a) == 'table' then
        S.aim_raw = a
        S.aim_ok_at = S.now          -- 开地图/菜单时 aim() 会返回 nil，用它做 UI 判据
        S.aim_nil_at = nil
        S.aiming = a.aiming and true or false
        -- 0.14.5：`frozen` 文档写的是「输入是否被冻结」。落地空降、撤离上船后的
        -- 结算动画都会锁操作 —— 按用户要求，锁定期间整块 HUD 不画，解锁后自动回来。
        S.locked = (a.frozen == true)
        S.frozen = a.frozen and true or false
        -- 准星屏幕坐标（像素，从屏幕左上角算）
        local sc = a.screen
        S.aim_scr = (type(sc) == 'table')     -- 0.14.4：地图里这个会不会变 nil，有待验证
        if type(sc) == 'table' then
            local sx, sy = tonumber(sc.x), tonumber(sc.y)
            if sx and sy then S.cross_x, S.cross_y = sx, sy end
        end
        -- 准星射线：相机位置 + 朝向 + 命中距离，用于挑选真正的瞄准目标。
        local cam, fwd = a.camera, a.forward
        if type(cam) == 'table' and type(fwd) == 'table' then
            local cx, cy, cz = tonumber(cam.x), tonumber(cam.y), tonumber(cam.z)
            local fx, fy, fz = tonumber(fwd.x), tonumber(fwd.y), tonumber(fwd.z)
            if cx and cy and cz and fx and fy and fz then
                local fl = math.sqrt(fx * fx + fy * fy + fz * fz)
                if fl > 0 then fx, fy, fz = fx / fl, fy / fl, fz / fl end
                S.aim_cam = { x = cx, y = cy, z = cz }
                S.aim_fwd = { x = fx, y = fy, z = fz }
                S.aim_dist = tonumber(a.distance)
                S.aim_hit = (a.camera_hit == true)
            else
                S.aim_cam, S.aim_fwd, S.aim_dist, S.aim_hit = nil, nil, nil, false
            end
        else
            S.aim_cam, S.aim_fwd, S.aim_dist, S.aim_hit = nil, nil, nil, false
        end
        -- [1.0.35] 开镜判别：开镜时相机在头顶（水平偏移 ≈0.1 m），肩射在肩后（≈0.7 m）。
        -- 阈值 0.25 m；不做多帧确认，切镜当帧就生效（1.0.33 的 2 帧迟滞造成 0.2 秒滞后）。
        -- [1.0.43] 开镜判别改用「相机相对角色、在视线方向上的前后位置」：
        -- 开镜时相机在头上（前后向 ≈0 或略靠前）；肩射在肩后（明显为负）。趴下也不受影响；hz 只做兜底。
        local pl = S.player
        local pp = type(pl) == 'table' and pl.position or nil
        local hz, fwdv = nil, nil
        if type(cam) == 'table' and type(pp) == 'table' then
            local dx, dy, dz0 = cam.x - pp.x, cam.y - pp.y, cam.z - pp.z
            hz = math.sqrt(dx * dx + dy * dy)
            local fwd = a.forward
            if type(fwd) == 'table' then
                fwdv = dx * fwd.x + dy * fwd.y + dz0 * fwd.z
            end
        end
        S.cam_hz, S.cam_fwd = hz, fwdv
        -- [1.0.45 调试] 瞄准中每 0.5 秒打一行原始几何量，用来定位趴下开镜的误判
        if CFG.debug_log and a.aiming == true and (S.dbg_t == nil or (S.now or 0) - S.dbg_t >= 0.5) then
            S.dbg_t = S.now or 0
            local cd, dz0 = nil, nil
            if type(cam) == 'table' and type(pp) == 'table' then
                local dx0, dy0, dzx = cam.x - pp.x, cam.y - pp.y, cam.z - pp.z
                cd = math.sqrt(dx0 * dx0 + dy0 * dy0 + dzx * dzx)
                dz0 = dzx
            end
            log(string.format('dbg aim: hz=%.2f dz=%.2f cd=%.2f fwd=%.2f scoped=%s',
                tonumber(hz) or -1, tonumber(dz0) or -99, tonumber(cd) or -1,
                tonumber(fwdv) or -99, tostring(S.scope_locked)))
        end
        if hz then
            if S.hz_s == nil then S.hz_s = hz else S.hz_s = S.hz_s + (hz - S.hz_s) * 0.4 end
        else
            S.hz_s = nil
        end
        if fwdv then
            if S.fwd_s == nil then S.fwd_s = fwdv else S.fwd_s = S.fwd_s + (fwdv - S.fwd_s) * 0.4 end
        else
            S.fwd_s = nil
        end
        -- [1.0.44] 只用「相机到角色的水平距离」判断开镜：
        -- 站立开镜 ≈0.1、趴下开镜 ≈0.33、肩射 ≥0.7，阈值放 0.45 能同时覆盖。
        -- 之前用「视线前后位置」在抬头/低头角度下会被几何关系带偏（特定角度误隐藏），不再做主判据。
        -- [1.0.47] 两个信号同时成立才算开镜（之前单用 hz，切换瞬间/趴姿会误判）：
        --   hz 小（相机靠角色） 且 fwd 不靠后（相机不在角色背后）。
        -- 实测：开镜 fwd ≈ +0.2；肩射 fwd ≈ -1.5 ~ -3。阈值留足余量。
        local scoped
        if S.scope_locked then
            scoped = (a.aiming == true) and S.hz_s ~= nil and S.hz_s < 0.60
                and (S.fwd_s == nil or S.fwd_s > -0.45)
        else
            scoped = (a.aiming == true) and S.hz_s ~= nil and S.hz_s < 0.55
                and (S.fwd_s == nil or S.fwd_s > -0.30)
        end
        if scoped ~= S.scope_locked then
            S.scope_locked = scoped
            log(string.format('ret: scope=%s hz=%.2f fwd=%.2f', tostring(scoped),
                tonumber(S.hz_s) or -1, tonumber(S.fwd_s) or -99))
        end
        S.ret_on = (CFG.ret and CFG.ret.enabled ~= false) and S.ret_kind ~= nil
            and (not scoped) and (S.cross_x ~= nil)
        -- [1.0.36] 准星落在「武器真实瞄准点」上：投影 aim().target（含摆动与后坐抬枪），
        -- 这样开枪时准星会跟着枪口上抬，而不是钉在屏幕中心。拿不到就退回屏幕准星坐标。
        -- [1.0.48] 依次尝试 impact → camera_point → target，取第一个投影成功的点。
        -- 用户反馈「圈冻住不动」：target 在瞄地面/远景时不刷新，所以优先用每帧都在动的 impact。
        local tx, ty, src = nil, nil, 'none'
        local cam2, sr2 = M.get_camera()
        if cam2 then
            local cand = { { 'impact', a.impact }, { 'camera_point', a.camera_point }, { 'target', a.target } }
            for _, c in ipairs(cand) do
                local v = c[2]
                if type(v) == 'table' then
                    local vx, vy, vz = tonumber(v.x), tonumber(v.y), tonumber(v.z)
                    if vx and vy and vz then
                        local sx, sy = M.project_pos(cam2, sr2, vx, vy, vz)
                        if sx and sy then tx, ty, src = sx, sy, c[1]; break end
                    end
                end
            end
        end
        S.ret_x, S.ret_y = tx, ty
        S.ret_src = src
        if a.aiming == true and (S.dbg2_t == nil or (S.now or 0) - S.dbg2_t >= 1.0) then
            S.dbg2_t = S.now or 0
            log(string.format('ret pos: src=%s x=%s y=%s | has impact=%s cp=%s tgt=%s',
                tostring(src), tostring(tx and math.floor(tx + 0.5)), tostring(ty and math.floor(ty + 0.5)),
                tostring(type(a.impact)), tostring(type(a.camera_point)), tostring(type(a.target))))
        end
    else
        -- 0.14.1：TAB 地图 / ESC 菜单里 aim() 拿不到数据，记下来当「地图开着」用
        S.aim_raw = nil
        S.aim_nil_at = S.now
        S.aim_cam, S.aim_fwd, S.aim_dist, S.aim_hit = nil, nil, nil, false
    end
end

-- The catalog is static per mission. Its first request may return nil.
local function strat_catalog(d)
    if S.strat_catalog_source ~= d then
        S.strat_catalog_source, S.strat_catalog, S.strat_catalog_at = d, nil, nil
    end
    if S.strat_catalog then return S.strat_catalog end
    local now = S.now or 0
    if type(d.stratagem_catalog) ~= 'function' or now < (S.strat_catalog_at or 0) then return nil end
    S.strat_catalog_at = now + 1
    local ok, raw = pcall(d.stratagem_catalog)
    if not ok or type(raw) ~= 'table' then return nil end
    local catalog = {}
    for key, entry in pairs(raw) do
        if type(entry) == 'table' then
            local id = tonumber(entry.type) or tonumber(key)
            if id then catalog[id] = entry end
        end
    end
    if next(catalog) then S.strat_catalog = catalog end
    return S.strat_catalog
end

local function strat_entry(st, icon)
    return {
        id = st.id,
        valid_ready = type(st.ready)=='boolean',
        valid_base = (tonumber(st.cooldown_base) or 0)>0,
        cooldown_left = tonumber(st.cooldown_left) or 0,
        cooldown_base = tonumber(st.cooldown_base) or 1,
        ready         = st.ready and true or false,
        uses          = tonumber(st.uses),
        unlimited     = st.unlimited and true or false,
        name          = tostring(st.name or ''),
        type          = tonumber(st.type),
        call_in       = tonumber(st.call_in_base),
        icon          = icon or false,
    }
end

local function refresh_stratagems()
    local d = rawget(_G, 'HD2Data')
    if type(d) ~= 'table' or type(d.stratagems) ~= 'function' then return end
    local ok, list = pcall(d.stratagems)
    if not ok or type(list) ~= 'table' then return end
    local catalog = strat_catalog(d)
    S.squad_strats = S.squad_strats or {}
    for _, pl in ipairs(list) do
        if type(pl) == 'table' and type(pl.stratagems) == 'table' then
            local equipped, granted, reinforce = {}, {}, nil
            local tagged = false
            for i, st in ipairs(pl.stratagems) do
                if type(st) == 'table' then
                    tagged = tagged or st.loadout ~= nil
                    local icon, kind = StratagemIcons.resolve(st, catalog)
                    if kind == 'reinforce' then
                        reinforce = pl.is_local and strat_entry(st, icon) or nil
                    elseif not kind then
                        local rows = st.loadout == true and equipped or granted
                        local entry = strat_entry(st, icon)
                        entry.source_index = i
                        rows[#rows + 1] = entry
                    end
                end
            end
            if pl.is_local then
                local out, maxn = {}, CFG.strat.max or 12
                if CFG.strat.loadout_only == false or not tagged then
                    for _, entry in ipairs(granted) do
                        if #out >= maxn then break end
                        if tagged or entry.source_index >= 4 then out[#out + 1] = entry end
                    end
                end
                for _, entry in ipairs(equipped) do
                    if #out >= maxn then break end
                    out[#out + 1] = entry
                end
                S.stratagems = out
                S.reinforce = reinforce and reinforce.uses
                S.reinforce_unlimited = reinforce and reinforce.unlimited
                local signature = {}
                for i, entry in ipairs(out) do
                    signature[i] = string.format('%d=%s:%s:%s', i, tostring(entry.type),
                        entry.name, tostring(entry.icon))
                end
                local sig = table.concat(signature, ' ')
                if sig ~= S.strat_sig then
                    S.strat_sig = sig
                    log('strat icons: ' .. sig)
                end
            else
                local arr = {}
                local rows = #equipped > 0 and equipped or granted
                for i = 1, math.min(4, #rows) do
                    local entry = rows[i]
                    arr[i] = { type = entry.type, name = entry.name, icon = entry.icon,
                        ready = entry.ready, cd = entry.cooldown_left, base = entry.cooldown_base,
                        uses = entry.uses }
                end
                if #arr > 0 then
                    if pl.peer ~= nil then S.squad_strats[tostring(pl.peer)] = arr end
                    if pl.slot ~= nil then S.squad_strats[tostring(pl.slot)] = arr end
                    S.strat_sync_at = S.now
                end
            end
        end
    end
end
-- [MDL3 引擎 API] 把玩家世界坐标投影成屏幕像素（左上角原点）
-- per-frame camera + generic world->screen projection (used by damage numbers)
-- 换图、被移交房主时 sr.Application.main_world() 会换成新世界，旧相机/旧单位句柄随之失效。
-- 这之后 3 秒内不做任何引擎投影与单位读取；顺手清空旧世界的敌人池。
local function hud_world_paused(w)
    local now = S.now or 0
    if S.hud_world ~= w then
        local had = S.hud_world ~= nil
        S.hud_world = w
        S.hud_world_t = now
        -- 2.8.10 (A-1 / A-5 fix): Always wipe cached camera handles whenever main_world changes.
        M._clear_cam_cache()
        if had and enemy_clear then pcall(enemy_clear) end
        return true
    end
    return (now - (S.hud_world_t or -1e9)) < 3.0
end

function M._clear_cam_cache()
    S.cam_cache, S.cam_frame, S.cam_world = nil, nil, nil
    S.cam_rescan_t, S.cam_pick_cam, S.cam_pick_n, S.cam_pick_t, S.cam_pick_err = nil, nil, nil, nil, nil
    S.active_cam_pos, S.active_cam_fwd = nil, nil
    if RenderM3 then
        RenderM3.active_cam_pos = nil
        RenderM3.cam_sig = nil
    end
end

function M3.index_field(obj, key)
    return obj[key]
end

function M3.raw_field(obj, key)
    if obj == nil then return nil end
    if type(obj) == 'table' then return obj[key] end
    local ok, val = pcall(M3.index_field, obj, key)
    if ok then return val end
    return nil
end

local function vec3_xyz(sr, v)
    if v == nil then return nil end
    if type(v) == 'table' then
        local x, y, z = tonumber(v.x), tonumber(v.y), tonumber(v.z)
        if x and y and z then return x, y, z end
        x, y, z = tonumber(v[1]), tonumber(v[2]), tonumber(v[3])
        if x and y and z then return x, y, z end
        return nil
    end
    local x = tonumber(M3.raw_field(v, 'x'))
    local y = tonumber(M3.raw_field(v, 'y'))
    local z = tonumber(M3.raw_field(v, 'z'))
    if x and y and z then return x, y, z end
    local V3 = type(sr) == 'table' and sr.Vector3 or nil
    if type(V3) == 'table' and type(V3.to_elements) == 'function' then
        local ok, ex, ey, ez = pcall(V3.to_elements, v)
        if ok then
            x, y, z = tonumber(ex), tonumber(ey), tonumber(ez)
            if x and y and z then return x, y, z end
        end
    end
    if type(V3) == 'table' then
        if not x and type(V3.x) == 'function' then local ok, val = pcall(V3.x, v); if ok then x = tonumber(val) end end
        if not y and type(V3.y) == 'function' then local ok, val = pcall(V3.y, v); if ok then y = tonumber(val) end end
        if not z and type(V3.z) == 'function' then local ok, val = pcall(V3.z, v); if ok then z = tonumber(val) end end
    end
    if not x then x = tonumber(M3.raw_field(v, 1)) end
    if not y then y = tonumber(M3.raw_field(v, 2)) end
    if not z then z = tonumber(M3.raw_field(v, 3)) end
    if x and y and z then return x, y, z end
    return nil
end

function M.get_camera()
    local sr = rawget(_G, 'stingray') or rawget(_G, 's3d')
    if type(sr) ~= 'table' then return nil end
    local now = S.now or 0
    -- 2.8.7: Cache camera once per render frame (RenderM3.cam_seq), falling back to S.now
    -- only if M3.hud hasn't run yet. Prevents stale 10Hz camera lag during fast flicks!
    local cam_seq = RenderM3 and RenderM3.cam_seq
    local cache_key = cam_seq or now
    local cache_mode = cam_seq and 'render_seq' or 'tick_now'
    S.cam_cache_mode = cache_mode
    local okw, w = pcall(sr.Application.main_world)
    if not okw or not w then
        M._clear_cam_cache()
        return nil
    end
    if hud_world_paused(w) then return nil end
    -- 2.8.10 (A-1 fix): Cached camera handle MUST match live main_world() and never bypass pause check.
    if S.cam_frame == cache_key and S.cam_cache and S.cam_world == w then return S.cam_cache, sr end
    if S.cam_world ~= nil and S.cam_world ~= w then M._clear_cam_cache() end

    -- 2.8.9 (P0 perf fix): Decouple per-frame pose validation of the cached active camera
    -- handle from enumerating all ~41 `core/units/camera` units!
    -- Fast path: 1x debug_camera_pose + 1x Camera.world_pose(S.cam_cache) -> ZERO units_by_resource,
    -- ZERO 41-camera loop, ZERO Unit.camera calls, and still 100% live pose with zero flick lag.
    local W = sr.World
    local CAPI = sr.Camera
    local M4 = sr.Matrix4x4
    local has_pose_api = type(W) == 'table' and type(W.debug_camera_pose) == 'function'
        and type(CAPI) == 'table' and type(CAPI.world_pose) == 'function'
        and type(M4) == 'table' and type(M4.translation) == 'function'
        and type(M4.forward) == 'function'
    local ax, ay, az, fx, fy, fz
    if has_pose_api then
        local okdp, dpose = pcall(W.debug_camera_pose, w)
        if okdp and dpose ~= nil then
            local okat, atv = pcall(M4.translation, dpose)
            local okaf, afv = pcall(M4.forward, dpose)
            if okat then ax, ay, az = vec3_xyz(sr, atv) end
            if okaf then fx, fy, fz = vec3_xyz(sr, afv) end
        end
    end

    if S.cam_cache and S.cam_world == w and has_pose_api and ax and fx
        and now < (tonumber(S.cam_rescan_t) or 0) then
        local okp, cpose = pcall(CAPI.world_pose, S.cam_cache)
        if okp and cpose ~= nil then
            local okct, ctv = pcall(M4.translation, cpose)
            local okcf, cfv = pcall(M4.forward, cpose)
            local x, y, z, a, b, c
            if okct then x, y, z = vec3_xyz(sr, ctv) end
            if okcf then a, b, c = vec3_xyz(sr, cfv) end
            if x and a then
                local dist2 = (ax - x) * (ax - x) + (ay - y) * (ay - y) + (az - z) * (az - z)
                local dot = fx * a + fy * b + fz * c
                if dist2 <= 16 and dot >= 0.98 then
                    local ap = S.active_cam_pos; if not ap then ap = {}; S.active_cam_pos = ap end
                    ap.x, ap.y, ap.z = x, y, z
                    local af = S.active_cam_fwd; if not af then af = {}; S.active_cam_fwd = af end
                    af.x, af.y, af.z = a, b, c
                    S.cam_frame = cache_key
                    if RenderM3 then
                        RenderM3.active_cam_pos = ap
                        RenderM3.cam_sig = string.format('%.2f,%.2f,%.2f|%.3f,%.3f,%.3f', x, y, z, a, b, c)
                    end
                    return S.cam_cache, sr
                end
            end
        end
    end

    -- Slow path: rescan `core/units/camera` only on first lookup, world change,
    -- pose mismatch/handle loss, or periodic 1.0s safety check.
    if RenderM3 then RenderM3._stat_cam_rescans = (RenderM3._stat_cam_rescans or 0) + 1 end
    local oku, units = pcall(W.units_by_resource, w, 'core/units/camera')
    if not oku or type(units) ~= 'table' then return nil end
    local cu, cam
    local n = 0
    for _ in pairs(units) do n = n + 1 end
    if n == 0 then return nil end
    local act_pos, act_fwd, act_src = nil, nil, 'fallback'
    -- 2.8.6 (P0 world-binding fix): Match active main render camera via World.debug_camera_pose
    -- (dist^2 <= 16, dot >= 0.98, minimizing dist^2 + 100 * max(0, 1 - dot)).
    if has_pose_api and ax and fx then
        local best, best_err = nil, nil
        local cnt = 0
        for _, u in pairs(units) do
            if cnt >= 64 then break end
            cnt = cnt + 1
            local okc, c1 = pcall(sr.Unit.camera, u, 1)
            if okc and c1 then
                local okp, cpose = pcall(CAPI.world_pose, c1)
                if okp and cpose ~= nil then
                    local okct, ctv = pcall(M4.translation, cpose)
                    local okcf, cfv = pcall(M4.forward, cpose)
                    local x, y, z, a, b, c
                    if okct then x, y, z = vec3_xyz(sr, ctv) end
                    if okcf then a, b, c = vec3_xyz(sr, cfv) end
                    if x and a then
                        local dist2 = (ax - x) * (ax - x) + (ay - y) * (ay - y) + (az - z) * (az - z)
                        local dot = fx * a + fy * b + fz * c
                        local err = dist2 + 100 * math.max(0, 1 - dot)
                        if dist2 <= 16 and dot >= 0.98 and (not best_err or err < best_err) then
                            best, best_err, cu = c1, err, u
                            if not act_pos then act_pos = {} end
                            act_pos.x, act_pos.y, act_pos.z = x, y, z
                            if not act_fwd then act_fwd = {} end
                            act_fwd.x, act_fwd.y, act_fwd.z = a, b, c
                        end
                    end
                end
            end
        end
        if best then cam, act_src = best, 'debug_camera_pose' end
    end
    if not cam and n == 1 then
        for _, u in pairs(units) do cu = u; break end
        local ok1, c1 = pcall(sr.Unit.camera, cu, 1)
        if not ok1 or not c1 then return nil end
        cam, act_src = c1, 'single_cam'
    elseif not cam then
        if (S.cam_pick_n ~= n) or now >= (tonumber(S.cam_pick_t) or 0) or not S.cam_pick_cam then
            S.cam_pick_n, S.cam_pick_t = n, now + 0.5
            local ax, ay = tonumber(S.cross_x), tonumber(S.cross_y)
            local rx, ry, rz
            local ar = S.aim_raw
            local ref = type(ar) == 'table' and (ar.impact or ar.camera_point) or nil
            if type(ref) == 'table' then
                rx, ry, rz = tonumber(ref.x), tonumber(ref.y), tonumber(ref.z)
            end
            if not (rx and ry and rz) then
                local ac, af, ad = S.aim_cam, S.aim_fwd, tonumber(S.aim_dist)
                if type(ac) == 'table' and type(af) == 'table' and ad then
                    rx, ry, rz = ac.x + af.x * ad, ac.y + af.y * ad, ac.z + af.z * ad
                end
            end
            local best, bd = nil, nil
            if ax and ay and rx and ry and rz then
                local cnt = 0
                for _, u in pairs(units) do
                    if cnt >= 48 then break end
                    cnt = cnt + 1
                    local okc, c1 = pcall(sr.Unit.camera, u, 1)
                    if okc and c1 then
                        local okp, sp = pcall(sr.Camera.world_to_screen, c1, sr.Vector3(rx, ry, rz))
                        if okp and sp ~= nil then
                            local sx, sy = tonumber(M3.raw_field(sp, 'x')), tonumber(M3.raw_field(sp, 'y'))
                            if not (sx and sy) and type(sr.Vector2) == 'table' then
                                local vx2 = type(sr.Vector2.x) == 'function' and sr.Vector2.x(sp) or nil
                                local vy2 = type(sr.Vector2.y) == 'function' and sr.Vector2.y(sp) or nil
                                sx, sy = tonumber(vx2), tonumber(vy2)
                            end
                            if sx and sy then
                                local dx, dy = sx - ax, sy - ay
                                local d2 = dx * dx + dy * dy
                                if not bd or d2 < bd then best, bd, cu = c1, d2, u end
                            end
                        end
                    end
                end
            end
            S.cam_pick_cam = best
            S.cam_pick_err = bd and math.sqrt(bd) or nil
        end
        cam = S.cam_pick_cam
        if not cam then
            -- 2.8.10: During high-altitude hellpod drop (z > 800m) don't blindly pick an arbitrary
            -- secondary camera that yields depth ~1500m; wait for debug_camera_pose match instead.
            local pl = S.player
            local pz = type(pl) == 'table' and type(pl.position) == 'table' and tonumber(pl.position.z) or nil
            if pz and pz > 800 then return nil end
            for _, u in pairs(units) do cu = u; break end
            local okf, c1 = pcall(sr.Unit.camera, cu, 1)
            if not okf or not c1 then return nil end
            cam = c1
        end
    end
    if not cam then return nil end
    if not act_pos and type(sr.Camera) == 'table' and type(sr.Camera.world_pose) == 'function'
        and type(sr.Matrix4x4) == 'table' and type(sr.Matrix4x4.translation) == 'function'
        and type(sr.Matrix4x4.forward) == 'function' then
        local okp, cpose = pcall(sr.Camera.world_pose, cam)
        if okp and cpose ~= nil then
            local okct, ctv = pcall(sr.Matrix4x4.translation, cpose)
            local okcf, cfv = pcall(sr.Matrix4x4.forward, cpose)
            local x, y, z, a, b, c
            if okct then x, y, z = vec3_xyz(sr, ctv) end
            if okcf then a, b, c = vec3_xyz(sr, cfv) end
            if x and y and z then act_pos = { x = x, y = y, z = z } end
            if a and b and c then act_fwd = { x = a, y = b, z = c } end
        end
    end
    S.active_cam_pos, S.active_cam_fwd, S.active_cam_src, S.cams_n = act_pos, act_fwd, act_src, n
    S.cam_cache, S.cam_frame, S.cam_world = cam, cache_key, w
    S.cam_rescan_t = now + 1.0
    if RenderM3 then
        RenderM3.active_cam_pos = act_pos
        if act_pos and act_fwd then
            RenderM3.cam_sig = string.format('%.2f,%.2f,%.2f|%.3f,%.3f,%.3f',
                act_pos.x, act_pos.y, act_pos.z, act_fwd.x, act_fwd.y, act_fwd.z)
        else
            RenderM3.cam_sig = nil
        end
    end
    -- [1.0.65 诊断] 换图后相机选择：打印相机数量、每个相机把参考点投到屏幕的坐标与误差。
    -- 只写日志（10 秒最多一行），确认问题后删除。
    do
        local now = S.now or 0
        if now >= (S.cam_dbg_t or 0) then
            S.cam_dbg_t = now + 10
            local ar = S.aim_raw
            local ref = type(ar) == 'table' and (ar.impact or ar.camera_point or ar.target) or nil
            local rx, ry, rz
            if type(ref) == 'table' then
                rx, ry, rz = tonumber(ref.x), tonumber(ref.y), tonumber(ref.z)
            end
            if not (rx and ry and rz) and type(S.player) == 'table' then
                local pp = S.player.position
                if type(pp) == 'table' then rx, ry, rz = tonumber(pp.x), tonumber(pp.y), tonumber(pp.z) end
            end
            local ax, ay
            if type(ar) == 'table' and type(ar.screen) == 'table' then
                ax, ay = tonumber(ar.screen.x), tonumber(ar.screen.y)
            end
            if rx and ry and rz then
                local n, parts, pick_err = 0, {}, nil
                for _, u in pairs(units) do
                    n = n + 1
                    if n <= 6 then
                        local e = -1
                        local ok1, c1 = pcall(sr.Unit.camera, u, 1)
                        if ok1 and c1 then
                            local ok2, sp = pcall(sr.Camera.world_to_screen, c1, sr.Vector3(rx, ry, rz))
                            if ok2 and sp ~= nil then
                                local sx, sy
                                sx, sy = tonumber(M3.raw_field(sp, 'x')), tonumber(M3.raw_field(sp, 'y'))
                                if not (sx and sy) and type(sr.Vector2) == 'table' then
                                    local vx2 = type(sr.Vector2.x) == 'function' and sr.Vector2.x(sp) or nil
                                    local vy2 = type(sr.Vector2.y) == 'function' and sr.Vector2.y(sp) or nil
                                    sx, sy = tonumber(vx2), tonumber(vy2)
                                end
                                if sx and sy and ax and ay then
                                    local dx, dy = sx - ax, sy - ay
                                    e = math.sqrt(dx * dx + dy * dy)
                                end
                            end
                        end
                        parts[#parts + 1] = string.format('%d:%s', n - 1,
                            e >= 0 and string.format('%.0f', e) or 'x')
                        if c1 == cam then pick_err = e end
                    end
                end
                local perr = pick_err
                if perr == nil and S.cam_pick_err then perr = S.cam_pick_err end
                log(string.format('camdbg: n=%d aim=%s,%s pick=%s errs=%s',
                    n, tostring(ax), tostring(ay),
                    perr and string.format('%.0f', perr) or 'x', table.concat(parts, ' ')))
            end
        end
    end
    return cam, sr
end
if RenderM3 then RenderM3.get_camera = M.get_camera end

-- read one component from an engine vector (zero-closure fast path for plain tables)
local function vec_comp(sr, obj, axis, idx)
    if obj == nil then return nil end
    if type(obj) == 'table' then
        local v = tonumber(obj[axis])
        if v then return v end
        return tonumber(obj[idx])
    end
    local v = tonumber(M3.raw_field(obj, axis))
    if v then return v end
    local V2 = sr.Vector2
    local fn = (axis == 'x') and V2 and V2.x or (V2 and V2.y)
    if type(fn) == 'function' then
        local ok2, v2 = pcall(fn, obj)
        if ok2 then
            local nv = tonumber(v2)
            if nv then return nv end
        end
    end
    return tonumber(M3.raw_field(obj, idx))
end

-- [1.0.64] 屏幕坐标必须有限且在范围内：world_to_screen 对相机背后的点会返回
-- 巨大值（2 万～5 万），画布收到会拒画并写日志。这里统一挡掉。
local function screen_ok(sx, sy)
    return sx and sy and sx == sx and sy == sy
        and sx > -12000 and sx < 12000 and sy > -12000 and sy < 12000
end

function M.project_pos(cam, sr, x, y, z)
    if not cam or not sr then return nil end
    if RenderM3 then RenderM3._stat_w2s = (RenderM3._stat_w2s or 0) + 1 end
    local dbg = S.dmgp_dbg or 0
    local ok1, sp = pcall(sr.Camera.world_to_screen, cam, sr.Vector3(x, y, z))
    if ok1 and sp ~= nil then
        local sx, sy = vec_comp(sr, sp, 'x', 1), vec_comp(sr, sp, 'y', 2)
        if dbg < 4 then
            log(string.format('dmgproj C: type=%s raw=%s,%s', type(sp), tostring(sx), tostring(sy)))
        end
        S.dmgp_dbg = dbg + 1
        if screen_ok(sx, sy) then return sx, sy end
        return nil
    end
    S.dmgp_dbg = dbg + 1
    if dbg < 4 then log(string.format('dmgproj C: call failed ok=%s ret=%s', tostring(ok1), type(sp))) end
    return nil
end

-- 2.8.6 (P0 world-binding fix): Unified reference-pixel projection using the exact active
-- render camera pose (S.active_cam_pos/fwd from debug_camera_pose, fallback S.aim_cam/fwd).
-- Includes one-shot forced `proj_diag:` log for instant live math verification.
M3.project_fn = function(x, y, z)
    local cam, sr2 = M.get_camera()
    if not cam then return nil end
    local sx, sy = M.project_pos(cam, sr2, x, y, z)
    if not (sx and sy) then return nil end
    local ac = S.active_cam_pos or S.aim_cam
    local fwd = S.active_cam_fwd or S.aim_fwd
    local depth = nil
    if type(ac) == 'table' and type(fwd) == 'table' then
        local cx, cy, cz = tonumber(ac.x), tonumber(ac.y), tonumber(ac.z)
        local fx, fy, fz = tonumber(fwd.x), tonumber(fwd.y), tonumber(fwd.z)
        if cx and cy and cz and fx and fy and fz then
            depth = (x - cx) * fx + (y - cy) * fy + (z - cz) * fz
            if not depth or depth <= 0.5 then return nil end
        end
    end
    if sx ~= sx or sy ~= sy or sx == math.huge or sx == -math.huge
        or sy == math.huge or sy == -math.huge then
        return nil
    end
    local px = tonumber(M3.px) or 1
    local py = tonumber(M3.py) or 1
    local sh = tonumber(M3.sh) or 1080
    if px <= 0 then px = 1 end
    if py <= 0 then py = 1 end
    -- 2.8.7 (P0 Y-flip fix): Stingray Camera.world_to_screen returns bottom-left origin (Y-up),
    -- matching `damage` (L959 `M3.sh - y - size`). Flip into MDL3.gui top-left origin (Y-down)
    -- so ground compass stays at the player's feet (never an overhead "halo") and enemy lock
    -- brackets track pitch/yaw accurately in 3D world space.
    local y_flipped = true
    if not S.proj_diag_logged then
        S.proj_diag_logged = true
        local mp = (type(S.player) == 'table' and S.player.position) or {}
        local mx = tonumber(mp.x) or x
        local my = tonumber(mp.y) or y
        local mz = tonumber(mp.z) or z
        local _, feet_ry = M.project_pos(cam, sr2, mx, my, mz)
        local _, head_ry = M.project_pos(cam, sr2, mx, my, mz + 1.8)
        log(string.format('proj_diag: cams=%s src=%s cam_cache=%s y_flipped=%s feet_raw_y=%s head_raw_y=%s cam=(%.1f,%.1f,%.1f) me=(%.1f,%.1f,%.1f) raw=(%.1f,%.1f) depth=%s px=%.3f py=%.3f ref=%sx%s',
            tostring(S.cams_n), tostring(S.active_cam_src), tostring(S.cam_cache_mode), tostring(y_flipped),
            feet_ry and string.format('%.1f', feet_ry) or 'nil',
            head_ry and string.format('%.1f', head_ry) or 'nil',
            tonumber(ac and ac.x) or 0, tonumber(ac and ac.y) or 0, tonumber(ac and ac.z) or 0,
            tonumber(mp.x) or 0, tonumber(mp.y) or 0, tonumber(mp.z) or 0,
            sx, sy, depth and string.format('%.2f', depth) or 'nil',
            px, py, tostring(M3.sw), tostring(sh)), true)
    end
    return sx * px, y_flipped and (sh - sy * py) or (sy * py), depth
end

project_player = function(p)
    -- [1.0.66] 和 M.get_camera 共用同一份"本帧相机"缓存，一帧只查一次引擎；
    -- 原来这里自己又查一遍 world / units_by_resource / Unit.camera，每帧重复好几次。
    local cam, sr = M.get_camera()
    if not cam then return nil end
    local pos = p and p.position
    if type(pos) ~= 'table' then return nil end
    local x, y, z = tonumber(pos.x), tonumber(pos.y), tonumber(pos.z)
    if not (x and y and z) then return nil end
    local okp, sp = pcall(sr.Camera.world_to_screen, cam, sr.Vector3(x, y, z))
    if not okp or sp == nil then return nil end
    -- world_to_screen 可能返回 table，也可能返回引擎 Vector2 userdata
    local sx = vec_comp(sr, sp, 'x', 1)
    local sy = vec_comp(sr, sp, 'y', 2)
    if not screen_ok(sx, sy) then return nil end
    return sx, sy
end
-- [血条专用] 敌人血条的世界→屏幕投影：先判"在相机前方"，再判"落在画面内"。
-- 引擎的 world_to_screen 对相机背后的点不会返回 nil，而是把点镜像到屏幕上
-- （近处的背后目标会落到画面底部），所以必须先用相机朝向做深度判定。
-- 通用 project_player 保持原样：准星、伤害数字、玩家锚点都还在用它。
local function enemy_bar_screen(x, y, z, no_bounds)
    -- 落地/加载/菜单/冻结期间不做任何投影：场景切换时相机和实体都在换，
    -- 这时候调引擎投影既有风险又没有意义（HUD 这段本来也不画）。
    if not (S.in_mission and S.landed and not S.ui_open and not S.frozen) then return nil end
    local sx, sy = project_player({ position = { x = x, y = y, z = z } })
    if not (sx and sy) then return nil end
    local cam, fwd = S.aim_cam, S.aim_fwd
    if type(cam) == 'table' and type(fwd) == 'table' then
        local cx, cy, cz = tonumber(cam.x), tonumber(cam.y), tonumber(cam.z)
        local fx, fy, fz = tonumber(fwd.x), tonumber(fwd.y), tonumber(fwd.z)
        if cx and cy and cz and fx and fy and fz then
            local depth = (x - cx) * fx + (y - cy) * fy + (z - cz) * fz
            if not depth or depth <= 0.5 then return nil end
        end
    end
    -- NaN / inf 一律丢弃：MDL3.gui 收到会拒画，还会把整块画布打死
    if sx ~= sx or sy ~= sy or sx == math.huge or sx == -math.huge
        or sy == math.huge or sy == -math.huge then
        return nil
    end
    if no_bounds then return sx, sy end
    local px = tonumber(RenderM3 and RenderM3.px) or 1
    local py = tonumber(RenderM3 and RenderM3.py) or 1
    local sw = tonumber(RenderM3 and RenderM3.sw) or 1920
    local sh = tonumber(RenderM3 and RenderM3.sh) or 1080
    if px <= 0 then px = 1 end
    if py <= 0 then py = 1 end
    local ccx, ccy = sx * px, sy * py
    if ccx < 0 or ccx > sw or ccy < 0 or ccy > sh then return nil end
    return sx, sy
end

-- 生命值 + 掉血兜底检测
function M.update_health(p)
    if type(p) ~= 'table' or type(p.health_frac) ~= 'number' then return end
    local f = math.max(0, math.min(1, p.health_frac))
    if S.health - f > 0.02 then
        S.flash_until = math.max(S.flash_until, S.now + CFG.flash.duration)
    end
    S.health = f
    -- 数值显示用：原始整数血量（不等于 health_frac，后者是平滑值）
    S.health_hp = tonumber(p.health)
    S.health_max = tonumber(p.health_max)
end

-- [HD2Data] 订阅受击
-- explosions carry their own position + a local_player flag: remember ours so the
-- damage they cause can be credited even when entity_damaged has no local attacker
local resolve_pending

function M.on_explosion(e)
    if type(e) ~= 'table' then return end
    if not e.local_player then return end
    local pos = e.position
    local px, py, pz
    if pos ~= nil then
        local ax, ay, az = M3.raw_field(pos, 'x'), M3.raw_field(pos, 'y'), M3.raw_field(pos, 'z')
        px, py, pz = tonumber(ax), tonumber(ay), tonumber(az)
    end
    if not (px and py and pz) then return end
    S.blasts = S.blasts or {}
    if #S.blasts >= 12 then table.remove(S.blasts, 1) end
    S.blasts[#S.blasts + 1] = { x = px, y = py, z = pz, t0 = S.now }
    resolve_pending()
    if (S.exp_dbg or 0) < 6 then
        S.exp_dbg = (S.exp_dbg or 0) + 1
        log(string.format('blastdbg: name=%s local=%s pos=%s,%s,%s', tostring(e.name), tostring(e.local_player), tostring(px), tostring(py), tostring(pz)))
    end
end

-- was this damage caused by one of our recent explosions?
local function from_my_blast(x, y, z)
    local DC = CFG.damage
    local list = S.blasts
    if not list or #list == 0 then return false end
    local win = (DC and DC.blast_window) or 0.9
    local rad = (DC and DC.blast_radius) or 14
    local now = S.now or 0
    for i = #list, 1, -1 do
        local b2 = list[i]
        if now - b2.t0 > win then
            table.remove(list, i)
        else
            local dx, dy, dz = x - b2.x, y - b2.y, z - b2.z
            if (dx * dx + dy * dy + dz * dz) <= rad * rad then return true end
        end
    end
    return false
end

-- damage that has no local attacker yet may still belong to one of our explosions
-- that the game reports a frame or two later: hold it briefly and retry.
resolve_pending = function()
    local list = S.dmg_pending
    if not list or #list == 0 then return end
    local DC = CFG.damage
    local life = (DC and DC.pending_life) or 0.6
    local now = S.now or 0
    for i = #list, 1, -1 do
        local q = list[i]
        if now - q.t0 > life then
            table.remove(list, i)
        elseif from_my_blast(q.x, q.y, q.z) then
            table.remove(list, i)
            q.resolve_only = nil
            S.dmg = S.dmg or {}
            local cap = (DC and DC.max) or 24
            if #S.dmg >= cap then table.remove(S.dmg, 1) end
            S.dmg[#S.dmg + 1] = { key = q.key, x = q.x, y = q.y, z = q.z, d = q.d, t0 = q.t0, pop_t = now }
            log(string.format('dmgpend: resolved dmg=%s after %.2fs', tostring(q.d), now - q.t0))
        end
    end
end

-- Objective weakspot/core zone hashes cross-checked from Helldivers2_RawData 1.007.200 (2026-10-20)
M3.WEAKSPOT_HASHES = {
    ['2354409673'] = true, -- Charger / Rupture Charger / Impaler / Bile Titan / Berserker weak zone (89x)
    ['2601604451'] = true, -- Hivelord / Berserker / Devastator head/core zone (18x)
    ['2976822860'] = true, -- Devastator MK3 / Harvester / Gatekeeper weak zone (30x)
}

function M3.classify_zone(z)
    if type(z) ~= 'table' then return nil end
    local zn = tostring(z.name or ''):lower()
    local zh = tostring(z.hash or '')
    if zn == 'head' then return 'head' end
    if zn == 'helmet' or zn == 'head_armor' then return 'armor' end
    if z.destroyed == true or M3.WEAKSPOT_HASHES[zh] or M3.WEAKSPOT_HASHES[zn:match('^zone_(%d+)$') or ''] then
        return 'weakspot'
    end
    if zn:find('weak', 1, true) or zn:find('vent', 1, true) or zn:find('sack', 1, true)
        or zn:find('eye', 1, true) or zn:find('heatsink', 1, true) or zn:find('core', 1, true)
        or zn == 'jetpack' or zn == 'battery' or zn == 'l_engine' or zn == 'r_engine' then
        return 'weakspot'
    end
    return 'armor'
end

local function on_damaged(e)
    if type(e) ~= 'table' then return end
    local p = S.player
    if not p then return end

    local hit = false
    if e.entity_id and p.entity and e.entity_id == p.entity then hit = true end
    local victim = e.entity
    if not hit and type(victim) == 'table' and victim.avatar
        and p.unit and victim.unit == p.unit then
        hit = true
    end
    if hit then S.flash_until = S.now + CFG.flash.duration end

    local DC = CFG.damage
    if not (DC and DC.on ~= false) then return end
    local dmg = tonumber(e.damage) or 0
    if dmg <= 0 then return end

    -- entity position: plain table or engine Vector3 userdata
    local pos = e.entity and e.entity.pos
    local px, py, pz
    if pos ~= nil then
        local ax, ay, az = M3.raw_field(pos, 'x'), M3.raw_field(pos, 'y'), M3.raw_field(pos, 'z')
        px, py, pz = tonumber(ax), tonumber(ay), tonumber(az)
    end
    if not (px and py and pz) then return end

    -- damage counts as ours when the creditor is the local player, OR when one of
    -- our own explosions just went off next to the target (explosions often have no
    -- local attacker on the health record).
    -- remember the remaining health: a killing blow never emits entity_damaged,
    -- so the death handler needs the last value we saw
    if e.entity_id and e.health then
        S.hp_seen = S.hp_seen or {}
        local hpn = tonumber(e.health)
        if hpn then
            S.hp_seen[e.entity_id] = hpn
            S.hp_seen_t = S.hp_seen_t or {}
            S.hp_seen_t[e.entity_id] = S.now or 0
        end
    end

    local mine = e.local_attacker == true
    if not mine then mine = from_my_blast(px, py, pz) end
    if (S.dmg_dbg or 0) < 12 then
        S.dmg_dbg = (S.dmg_dbg or 0) + 1
        log(string.format('dmgdbg: local=%s mine=%s dmg=%s xyz=%s,%s,%s id=%s',
            tostring(e.local_attacker), tostring(mine), tostring(e.damage),
            tostring(px), tostring(py), tostring(pz), tostring(e.entity_id)))
    end
    -- 载具/建筑这类非敌人目标的受击事件：记下来看 entity_id / kind / 血量
    if e.enemy ~= true and (S.obj_dbg or 0) < 15 then
        S.obj_dbg = (S.obj_dbg or 0) + 1
        log(string.format('objdmg: id=%s kind=%s name=%s hp=%s/%s mine=%s local=%s',
            tostring(e.entity_id), tostring(e.kind), tostring(e.name),
            tostring(e.health), tostring(e.max_health),
            tostring(mine), tostring(e.local_attacker)))
    end

    if not mine then
        S.dmg_pending = S.dmg_pending or {}
        if #S.dmg_pending >= 24 then table.remove(S.dmg_pending, 1) end
        S.dmg_pending[#S.dmg_pending + 1] = { x = px, y = py, z = pz, d = dmg, key = e.entity_id or 0, t0 = S.now }
        S.dmg_pk = (S.dmg_pk or 0) + 1
        if S.dmg_pk <= 20 then log(string.format('dmgpend: parked dmg=%s (queued)', tostring(dmg))) end
        return
    end

    if mine then
        local z_head, z_weak, z_armor = false, false, false
        if type(e.zones) == 'table' then
            for zi = 1, #e.zones do
                local z = e.zones[zi]
                if type(z) == 'table' and (tonumber(z.damage) or 0) > 0 then
                    local zk = M3.classify_zone(z)
                    if zk == 'head' then z_head = true
                    elseif zk == 'weakspot' then z_weak = true
                    elseif zk == 'armor' then z_armor = true end
                end
            end
        end
        local cur_hm = S.hitm
        local cur_age = cur_hm and ((S.now or 0) - (cur_hm.t0 or -99)) or 99
        local new_kind = z_head and 'head' or (z_weak and 'weakspot' or (z_armor and 'armor' or 'hit'))
        local prio_map = { hit = 1, armor = 2, weakspot = 3, head = 4, kill = 5 }
        if not cur_hm or cur_age >= 0.22 or (prio_map[new_kind] or 1) >= (prio_map[cur_hm.kind] or 0) then
            S.hitm = { kind = new_kind, t0 = S.now }
        end
        pcall(Cue.play_hit_sfx, new_kind, S.now)
        S.last_dmg_tier = z_head and 4 or ((z_weak or dmg >= (DC.big or 150)) and 3 or (z_armor and 2 or 1))
    end

    S.dmg = S.dmg or {}
    local cap = DC.max or 24
    local key = e.entity_id or 0
    local merge = DC.merge or 0
    local tier = S.last_dmg_tier or 1
    S.last_dmg_tier = nil
    local found
    if merge > 0 then
        for i = 1, #S.dmg do
            local f = S.dmg[i]
            if f.key == key and (S.now - f.t0) < merge then found = f; break end
        end
    end
    if found then
        found.d = found.d + dmg
        found.pop_t = S.now
        found.x, found.y, found.z = px, py, pz
        if tier > (found.tier or 1) then found.tier = tier end
    else
        if #S.dmg >= cap then table.remove(S.dmg, 1) end
        S.dmg[#S.dmg + 1] = { key = key, x = px, y = py, z = pz, d = dmg, t0 = S.now, pop_t = S.now, tier = tier }
    end
end

-- a killing blow shows no entity_damaged; derive the number from the last health we saw
local function on_died(e)
    if type(e) ~= 'table' then return end
    local DC = CFG.damage
    if not (DC and DC.on ~= false and DC.kills ~= false) then return end
    local pos = e.position
    local px, py, pz
    if pos ~= nil then
        local ax, ay, az = M3.raw_field(pos, 'x'), M3.raw_field(pos, 'y'), M3.raw_field(pos, 'z')
        px, py, pz = tonumber(ax), tonumber(ay), tonumber(az)
    end
    if not (px and py and pz) then return end
    local mine = e.local_killer == true
    -- 击杀事件保留 Hub 提供的延迟归属字段，与本地角色的生命显示无关。
    if not mine and e.downed_by_entity and S.player then
        local de = tonumber(e.downed_by_entity)
        local pe = tonumber(S.player.entity) or tonumber(S.player.player_entity)
        local pp = tonumber(S.player.player_entity)
        if de and ((pe and de == pe) or (pp and de == pp)) then mine = true end
    end
    if not mine then mine = from_my_blast(px, py, pz) end
    if not mine then return end
    S.hitm_killed = S.hitm_killed or {}
    local eid = e.entity_id
    if not (eid and (S.hitm_killed[eid] or -99) > (S.now or 0) - 3) then
        if eid then S.hitm_killed[eid] = S.now or 0 end
        S.hitm = { kind = 'kill', t0 = S.now, armor = (S.hitm and (S.hitm.kind == 'armor' or S.hitm.kind == 'weakspot') and (S.now - S.hitm.t0) < 0.35) }
        pcall(Cue.play_hit_sfx, 'kill', S.now)
    end
    local dmg = 0
    if e.entity_id and S.hp_seen and S.hp_seen[e.entity_id] then
        dmg = S.hp_seen[e.entity_id]
        S.hp_seen[e.entity_id] = nil
        if S.hp_seen_t then S.hp_seen_t[e.entity_id] = nil end
    end
    if dmg <= 0 and DC.kill_fallback_max ~= false then
        dmg = tonumber(e.max_health) or 0
    end
    if dmg <= 0 then return end
    S.dmg = S.dmg or {}
    local cap = DC.max or 16
    if #S.dmg >= cap then table.remove(S.dmg, 1) end
    S.dmg[#S.dmg + 1] = { key = e.entity_id or 0, x = px, y = py, z = pz, d = dmg, t0 = S.now, pop_t = S.now, kill = true }
    if (S.kill_dbg or 0) < 10 then
        S.kill_dbg = (S.kill_dbg or 0) + 1
        log(string.format('killdbg: dmg=%s max=%s local=%s at %s,%s,%s', tostring(dmg), tostring(e.max_health),
            tostring(e.local_killer), tostring(px), tostring(py), tostring(pz)))
    end
end

-- ============================================================
-- 敌人血条：只锁定一只，目标不死不换
-- ============================================================
local ENEMY = { current = nil, pool = {}, pick_at = 0, hit = nil, n = 0, prune_at = 0 }

-- 0.15.17：不再用 type / ENEMY_ARMOR 判体型（实测 type 恒为 nil，护甲表永远查不到）。
-- 重型单位只按 max_health 判定；玩家亲手打中的目标另走 forced 通道。
-- Lua 5.1 的 string.find 不支持 `|` 交替；这里用词表逐项 plain find。
local ENEMY_TURRET_WORDS = { 'turret', 'sentry', 'empla', 'tesla', 'mortar', 'gatling', 'autocannon', 'battlement' }
local ENEMY_BAD_WORDS = { 'dropship', 'shuttle', 'transport', 'spawner', 'barrel', 'hellbomb', 'objective', 'beacon', 'spire', 'spore_lung', 'shield' }
-- 敌方建筑单独放行：Fabricator / 虫巢 / Spore Spewer / 尖啸巢等。
-- 仍然排除运输船、炮塔、油桶、地狱火炸弹和信标。
local ENEMY_STRUCTURE_BAD_WORDS = { 'dropship', 'shuttle', 'transport', 'barrel', 'hellbomb', 'beacon' }
-- 与 Enemy HP HUD 3.12.93 的 NON_UNIT_KIND 对齐：这些 kind 都是"事件快照，不绑句柄"的建筑类
local ENEMY_STRUCT_KINDS = { structure = true, facility = true, destructible = true, prop = true }
local ENEMY_PART_WORDS = {
    'tentacle', '_turret', 'turret_', '_cannon', '_head', '_leg', '_arm', '_wing', '_tail', '_shield', '_hull', '_base',
    '_torso', 'torso_', '_limb', 'limb_', '_vent', 'vent_', '_body', '_plate', '_shell', '_weak', '_pelvis', '_spine',
}
-- Pure body-part names that must never masquerade as a species/enemy card title.
M3.PART_ONLY_NAMES = {
    torso = true, limb = true, arm = true, leg = true, vent = true, head = true, armor = true,
    left_arm = true, right_arm = true, left_leg = true, right_leg = true,
    upper_body = true, lower_body = true, chest = true, abdomen = true, tail = true, wing = true,
    hull = true, shield = true, tentacle = true, cannon = true, turret = true, weakspot = true,
    helmet = true, head_armor = true, pelvis = true, spine = true, body = true,
    ['躯干'] = true, ['肢体'] = true, ['头部'] = true, ['护甲'] = true, ['散热口'] = true,
    ['左臂'] = true, ['右臂'] = true, ['左腿'] = true, ['右腿'] = true, ['胸部'] = true, ['腹部'] = true,
}
function M3.is_part_only_name(s)
    if type(s) ~= 'string' then return false end
    local t = s:lower():gsub('^%s+', ''):gsub('%s+$', ''):gsub('%s+', '_')
    if t == '' then return false end
    if M3.PART_ONLY_NAMES[t] then return true end
    local tail = t:match('([^/]+)$') or t
    if M3.PART_ONLY_NAMES[tail] then return true end
    return false
end
-- 大体型单位不能只采样脚上方 0.8/1.6m；泰坦/强袭虫按身高取多个点。
local AIM_HEIGHT_FRACS = { 0.15, 0.45, 0.75, 0.95 }

local function enemy_sem(e)
    return tostring(e.semantic_id or e.name or ''):lower()
end

local function enemy_any(s, words)
    s = tostring(s or ''):lower()
    for i = 1, #words do
        if s:find(words[i], 1, true) then return true end
    end
    return false
end

local function enemy_faction_ok(e)
    local f = tostring(e.faction or ''):lower()
    return f == 'terminids' or f == 'automatons' or f == 'illuminate'
end

-- 只保留真正的战斗单位。普通敌人走原过滤；敌方建筑单独放行。
local function enemy_struct_kind(k)
    return ENEMY_STRUCT_KINDS[tostring(k or ''):lower()] == true
end

function M.enemy_identity_ok(e)
    if e.avatar == true then return false end
    local kind = tostring(e.kind or ''):lower()
    if kind == 'weapon' or kind == 'stratagem' or kind == 'throwable' then return false end
    local sem = enemy_sem(e)
    local fac = tostring(e.faction or ''):lower()

    if enemy_struct_kind(kind) then
        if enemy_any(sem, ENEMY_STRUCTURE_BAD_WORDS) then return false end
        -- 炮塔/炮位（加农炮塔、碉堡炮塔、营地机枪、迫击炮）玩家用常规武器就能打，
        -- 不能按"炮塔词"排除；我方设施由下面的 faction 判断挡掉。
        if e.enemy == true or enemy_faction_ok(e) then return true end
        -- 我方阵营永不显示（友军火力、SEAF 设施）
        if fac == 'helldivers' or fac == 'super_earth' then return false end
        -- 与 Enemy HP HUD 的 is_enemy() 同一套兜底：Hub 对很多建筑不打 enemy/faction 标记，
        -- 但我方正在打它（local_attacker / local_killer / attacker_local）→ 按敌人处理。
        -- 爆炸（手雷/战备）常常没有 local_attacker，用 enemy_is_mine 的兜底一起认
        return M.enemy_is_mine(e) or e.local_killer == true
    end

    if e.enemy ~= true and kind ~= 'enemy' and not enemy_faction_ok(e) then return false end
    if enemy_any(sem, ENEMY_BAD_WORDS) then return false end
    if enemy_any(sem, ENEMY_TURRET_WORDS) and not sem:find('tank', 1, true) then return false end
    return true
end

-- kill=false 的敌方部件（触手、炮塔、装甲、头、腿、躯干……）不是独立击杀目标。
-- 建筑整体是目标，不按部件拆。
local function enemy_part(e)
    if enemy_struct_kind(e.kind) then return false end
    if e.is_part == true then return true end
    if M3.is_part_only_name(e.name) or M3.is_part_only_name(e.display_name) then return true end
    if e.enemy == true then return false end
    return enemy_any(enemy_sem(e), ENEMY_PART_WORDS)
end

local function enemy_root(sem)
    local s = tostring(sem or ''):match('([^/]+)$') or ''
    s = s:gsub('_tier_?%d+$', '')
    s = s:gsub('_tentacle.*$', '')
    s = s:gsub('_turret.*$', '')
    s = s:gsub('_cannon.*$', '')
    s = s:gsub('_head.*$', '')
    s = s:gsub('_leg.*$', '')
    s = s:gsub('_arm.*$', '')
    s = s:gsub('_wing.*$', '')
    s = s:gsub('_tail.*$', '')
    s = s:gsub('_shield.*$', '')
    s = s:gsub('_hull.*$', '')
    s = s:gsub('_torso.*$', '')
    s = s:gsub('_limb.*$', '')
    s = s:gsub('_vent.*$', '')
    s = s:gsub('_body.*$', '')
    s = s:gsub('_plate.*$', '')
    s = s:gsub('_shell.*$', '')
    s = s:gsub('_base$', '')
    return s
end

-- unit_id 是同一单位的主键：打装甲/触手/炮塔部件时优先并回主血条。
local function enemy_key(e)
    local uid = tonumber(e.unit_id)
    if uid and uid > 0 then return 'u' .. tostring(uid) end
    if e.entity_id ~= nil then return 'e' .. tostring(e.entity_id) end
    return 's' .. tostring(e.semantic_id or e.name or 'x')
end

-- 优先用 BFV/Enemy HP HUD 的 zh_hans 表；en 模式返回友好英文名。
-- 2.8.5: Auto-lookup ENEMY_SEM_ZH tail (e.g. 'charger_tier2' -> '巨兽级强袭虫') and never expose raw codenames/parts.
local function enemy_name(e)
    local sem = tostring(e.sem or e.semantic_id or '')
    local tail = sem ~= '' and (sem:match('([^/]+)$') or sem):lower() or ''
    local dn = e.display_name
    local nm = e.name
    local tail_zh = M3.ENEMY_SEM_TAIL_ZH or {}
    if CFG.ui_lang == 'en' then
        local function clean_en(raw)
            if type(raw) ~= 'string' or raw == '' or raw:find('[\128-\255]') or M3.is_part_only_name(raw) then return nil end
            local out = raw:gsub('_base$', ''):gsub('_standard$', ''):gsub('_tier_?%d+$', ''):gsub('_v%d+$', ''):gsub('_%d+$', ''):gsub('_', ' ')
            out = out:gsub('^%s+', ''):gsub('%s+$', '')
            if out == '' or M3.is_part_only_name(out) then return nil end
            return out:upper()
        end
        return clean_en(dn) or clean_en(nm) or clean_en(tail) or 'HOSTILE'
    end
    if ENEMY_SEM_ZH and sem ~= '' and ENEMY_SEM_ZH[sem] then return ENEMY_SEM_ZH[sem] end
    if tail ~= '' and tail_zh[tail] then return tail_zh[tail] end
    if type(dn) == 'string' and dn ~= '' and tail_zh[dn:lower()] then return tail_zh[dn:lower()] end
    if type(nm) == 'string' and nm ~= '' and tail_zh[nm:lower()] then return tail_zh[nm:lower()] end
    if ENEMY_STRUCT_SEM and sem ~= '' then
        if tail ~= '' and ENEMY_STRUCT_SEM[tail] then return ENEMY_STRUCT_SEM[tail] end
        if ENEMY_STRUCT_SEM[sem] then return ENEMY_STRUCT_SEM[sem] end
    end
    if type(dn) == 'string' and dn ~= '' and ENEMY_TAG_ZH and ENEMY_TAG_ZH[dn] then return ENEMY_TAG_ZH[dn] end
    if type(nm) == 'string' and nm ~= '' and ENEMY_TAG_ZH and ENEMY_TAG_ZH[nm] then return ENEMY_TAG_ZH[nm] end
    local ty = string.upper(tostring(e.type or ''))
    if ENEMY_ZH and ENEMY_ZH[ty] then return ENEMY_ZH[ty] end
    -- Root fallback (e.g. unknown variant 'charger_xyz' -> 'charger' -> '强袭虫')
    for _, cand in ipairs({ tail, type(nm) == 'string' and nm:lower() or '', type(dn) == 'string' and dn:lower() or '' }) do
        if cand ~= '' then
            local rt = enemy_root(cand)
            if rt ~= '' and tail_zh[rt] then return tail_zh[rt] end
            if rt ~= '' and tail_zh[rt .. '_base'] then return tail_zh[rt .. '_base'] end
        end
    end
    if type(dn) == 'string' and dn ~= '' and dn ~= nm and not M3.is_part_only_name(dn) and not M3.is_internal_code(dn) then
        return dn
    end
    return '敌人'
end
M3.enemy_name = enemy_name

local function enemy_heavy_hp()
    return tonumber(CFG.enemy_hp and CFG.enemy_hp.heavy_hp) or 1000
end

-- 类型 id 命中 BFV 的 heavy 表 → 血量读不到也按重型处理（强袭虫 / 吐酸泰坦这类）
local function enemy_heavy_type(e)
    local ty = string.upper(tostring((type(e) == 'table' and (e.type or e.key)) or ''))
    return ENEMY_HEAVY_TYPE ~= nil and ENEMY_HEAVY_TYPE[ty] == true
end

-- 纯血量分档：>=1000 大型，>=2500 巨型。护甲/语义不再参与。
local function enemy_tier(max)
    if max >= 2500 then return 5
    elseif max >= 1000 then return 4
    elseif max >= 600 then return 3
    elseif max >= 250 then return 2
    else return 1 end
end

local function enemy_size(e)
    local max = tonumber(e.max_health) or 0
    return enemy_tier(max) * 1000000 + max
end

-- 部件没有自己的 unit_id / 主记录时，用语义根 + 8 米近邻找主目标。
-- 只对 kill=false 的部件做，主目标不走这条，开销只发生在部件受击时。
function M.enemy_find_parent(e, key0)
    if ENEMY.pool[key0] then return key0 end
    if not enemy_part(e) then return nil end
    local pos = e.position or e.pos
    if type(pos) ~= 'table' then return nil end
    local px, py, pz = tonumber(pos.x), tonumber(pos.y), tonumber(pos.z)
    if not (px and py and pz) then return nil end
    local root = enemy_root(enemy_sem(e))
    if #root < 4 then return nil end
    local now = S.now or 0
    local hold = tonumber(CFG.enemy_hp and CFG.enemy_hp.hold) or 8
    local need = enemy_heavy_hp()
    local best, bestd = nil, 1e9
    for k, r in pairs(ENEMY.pool) do
        if not r.dead and (now - (r.last or 0)) <= hold and (r.max or 0) >= need
            and r.x and r.y and r.z then
            local rs = enemy_root(r.sem)
            if rs ~= '' and (rs == root or rs:find(root, 1, true) or root:find(rs, 1, true)) then
                local dx, dy, dz = px - r.x, py - r.y, pz - r.z
                local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                if d <= 8 and d < bestd then best, bestd = k, d end
            end
        end
    end
    return best
end

-- local_attacker 在部分 build 上会漏；再用 attacker_entity 对玩家实体兜底。
function M.enemy_is_mine(e)
    if e.local_attacker == true or e.attacker_local == true then return true end
    local p = S.player
    if not p then return false end
    local ae = tonumber(e.attacker_entity)
    if not ae then return false end
    local pe = tonumber(p.entity) or tonumber(p.player_entity)
    if pe and ae == pe then return true end
    local pu = tonumber(p.unit)
    if pu ~= nil and ae == pu then return true end
    -- 爆炸常常没有 local_attacker；用本 HUD 已有的“最近自己的爆炸”判定兜底。
    local pos = e.position
    if type(pos) == 'table' then
        local x, y, z = tonumber(pos.x), tonumber(pos.y), tonumber(pos.z)
        if x and y and z and from_my_blast(x, y, z) then return true end
    end
    return false
end

-- 事件位置到玩家当前位置的距离（米）。位置只在受击事件更新，够做优先级。
-- 血条新鲜度：只保留"我最近 N 秒内打过"的目标（CFG.enemy_hp.mine_window，0 = 不限）。
-- 时间戳 r.mine_t 只在"本地玩家造成伤害 / 由本地玩家击杀"时刷新。
local function enemy_mine_fresh(r, now)
    local E = CFG.enemy_hp or {}
    -- 建筑不会跑、也不会再"打第二下"，给它更长的窗口，否则打一炮 3 秒后就消失
    local win = tonumber(E.mine_window) or 0
    if enemy_struct_kind(r.kind) then win = tonumber(E.struct_window) or 15 end
    if win <= 0 then return true end
    local t = tonumber(r.mine_t)
    if not t then return false end
    return (now - t) <= win
end

local function enemy_dist(r)
    local p = S.player
    local pp = type(p) == 'table' and p.position or nil
    if type(pp) ~= 'table' or not r.x or not r.y or not r.z then return nil end
    local px, py, pz = tonumber(pp.x), tonumber(pp.y), tonumber(pp.z)
    if not px or not py or not pz then return nil end
    local dx, dy, dz = r.x - px, r.y - py, r.z - pz
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

enemy_clear = function()
    ENEMY.current = nil
    ENEMY.pool = {}
    ENEMY.pick_at = 0
    ENEMY.hit = nil
    ENEMY.n = 0
    ENEMY.prune_at = 0
    S.enemy = nil
    S.enemies = nil
    S.hit_pct = nil
end

-- forced 目标可能很多（打到杂兵也建卡）；给池子硬上限，避免 enemy_pick 的
-- 每帧扫描被拖长。淘汰最久没更新的非当前目标，不做全量重建。
local function enemy_evict_one()
    local oldest_key, oldest_t = nil, 1e18
    for k, r in pairs(ENEMY.pool) do
        if r ~= ENEMY.current and (r.last or 0) < oldest_t then
            oldest_key, oldest_t = k, r.last or 0
        end
    end
    if oldest_key then
        ENEMY.pool[oldest_key] = nil
        ENEMY.n = math.max(0, (ENEMY.n or 1) - 1)
    end
end

local function enemy_min_tier()
    return tonumber(CFG.enemy_hp and CFG.enemy_hp.min_tier) or 4
end

-- range=0 / nil = 不限制距离。返回 nil 时所有距离判断都视为通过。
local function enemy_range()
    local r = tonumber(CFG.enemy_hp and CFG.enemy_hp.range)
    if not r or r <= 0 then return nil end
    return r
end

-- 玩家亲手打过的目标，hold 秒内绕过 min_tier。
local function enemy_forced(r, now)
    return r.force_t ~= nil and (now - r.force_t) <= (tonumber(CFG.enemy_hp and CFG.enemy_hp.hold) or 8)
end

-- [0.15.23] 按 key 限流：目标频繁切换时，同一类日志最多每秒一条。
local LOG_THROTTLE = {}
local function log_throttled(key, msg, gap)
    local now = S.now or 0
    gap = gap or 1.0
    if (LOG_THROTTLE[key] or -1e9) > now - gap then return end
    LOG_THROTTLE[key] = now
    log(msg)
end

local function enemy_close_best(exclude_key)
    local best, bestscore = nil, -1
    local now = S.now or 0
    local range = enemy_range()
    local min_tier = enemy_min_tier()
    for _, r in pairs(ENEMY.pool) do
        local tier = math.floor((r.size or 0) / 1000000)
        if not r.dead and r.key ~= exclude_key
            and (tier >= min_tier or enemy_forced(r, now) or enemy_heavy_type(r))
            and (now - (r.last or 0)) <= (CFG.enemy_hp and CFG.enemy_hp.hold or 8) then
            local d = enemy_dist(r)
            r.dist = d
            if d and (not range or d <= range) then
                local sc = (r.size or 0) * 1000000 + (r.max or 0)
                if sc > bestscore then best, bestscore = r, sc end
            end
        end
    end
    return best
end

local function enemy_pick()
    local best, bestscore = nil, -1
    local close, closescore = nil, -1
    local now = S.now or 0
    local range = enemy_range()
    local min_tier = enemy_min_tier()
    for _, r in pairs(ENEMY.pool) do
        local tier = math.floor((r.size or 0) / 1000000)
        if not r.dead and (tier >= min_tier or enemy_forced(r, now) or enemy_heavy_type(r))
            and (now - (r.last or 0)) <= (CFG.enemy_hp and CFG.enemy_hp.hold or 8) then
            local d = enemy_dist(r)
            r.dist = d
            local sc = (r.size or 0) * 1000000 + (r.max or 0)
            if sc > bestscore then best, bestscore = r, sc end
            if d and (not range or d <= range) and sc > closescore then close, closescore = r, sc end
        end
    end
    -- range=0 时不按距离过滤；仍保留“没有可投影目标就清空”的兜底
    if close then best = close else best = nil end
    ENEMY.current = best
    S.enemy = best
    if best then
        log_throttled('enemy: lock', string.format('enemy: lock %s hp=%s/%s size=%s dist=%s', tostring(best.name),
            tostring(best.hp), tostring(best.max), tostring(best.size), tostring(best.dist)), 1.0)
    else
        ENEMY.pick_at = (S.now or 0) + 0.12
    end
end

local function enemy_update(e, dead)
    if not (CFG.enemy_hp and CFG.enemy_hp.enabled ~= false) then return end
    if type(e) ~= 'table' then return end
    if not M.enemy_identity_ok(e) then return end

    local now = S.now or 0
    local old_rec = ENEMY.pool[enemy_key(e)]
    local max = tonumber(e.max_health) or (old_rec and old_rec.max) or 0
    local size = enemy_size(e)
    local tier = math.floor(size / 1000000)
    local heavy = max >= enemy_heavy_hp() or enemy_heavy_type(e)
    local part = enemy_part(e)
    local key0 = enemy_key(e)
    local parent = M.enemy_find_parent(e, key0)
    local key = parent or key0
    local r = ENEMY.pool[key]
    local dmg = tonumber(e.damage) or 0
    local mine = M.enemy_is_mine(e) or (dead and e.local_killer == true)
    if mine and r then r.mine = true end
    -- 跳弹 / 没打穿（damage=0）也算"我方命中"：0 伤害同样是打中了它。
    -- 不加这条，轻目标要等第一次真伤才进池子，砸跳弹那几发准星里什么都没有。
    local force = mine and (CFG.enemy_hp.force_on_damage ~= false)

    -- 诊断：放在所有门槛之前，才能看见被旧逻辑滤掉的部件事件。
    if now - (S.enemy_dbg_t or -99) > 1 then
        S.enemy_dbg_t = now
        log(string.format('enemy: sem=%s kind=%s enemy=%s max=%s hp=%s tier=%d heavy=%s part=%s force=%s uid=%s parent=%s',
            tostring(e.semantic_id or e.name), tostring(e.kind), tostring(e.enemy),
            tostring(e.max_health), tostring(e.health), tier, tostring(heavy), tostring(part),
            tostring(force), tostring(e.unit_id), tostring(parent ~= nil)))
    end
    -- 建筑类：第一次见到就记下 name / sem / display_name / faction，方便核对名字与归属
    if enemy_struct_kind(e.kind) then
        local sk = tostring(e.entity_id or e.semantic_id or e.name)
        S.struct_seen = S.struct_seen or {}
        if not S.struct_seen[sk] then
            S.struct_seen[sk] = true
            log(string.format('struct: kind=%s name=%s sem=%s display=%s faction=%s enemy=%s mine=%s hp=%s/%s',
                tostring(e.kind), tostring(e.name), tostring(e.semantic_id), tostring(e.display_name),
                tostring(e.faction), tostring(e.enemy), tostring(mine or e.local_attacker),
                tostring(e.health), tostring(e.max_health)))
        end
    end

    if dead and not r and not (ENEMY.current and ENEMY.current.key == key) then return end
    -- 血条只认"我"打出来的伤害：队友、炮台、SEAF 打的怪不进池子（也就不会出血条）。
    -- only_my_damage = false 可恢复成"谁打的都显示"。
    local only_mine = (CFG.enemy_hp and CFG.enemy_hp.only_my_damage) ~= false
    if not r and only_mine and not mine then return end
    if not r and not heavy and not force then return end
    if heavy then force = true end

    -- 部件被打爆不等于主目标死亡；只把它的最后时间刷新，不碰主血条。
    if part and parent and r and dead then
        r.last = now
        r.dist = enemy_dist(r)
        return
    end

    if not r then
        if (ENEMY.n or 0) >= 64 then enemy_evict_one() end
        r = { key = key, type = string.upper(tostring(e.type or '')), kind = e.kind }
        ENEMY.pool[key] = r
        ENEMY.n = (ENEMY.n or 0) + 1
    end
    if mine then r.mine = true; r.mine_t = now end

    -- 建筑/结构：事件常常没有坐标，用当时的准星命中点补上（它不会动）
    if (enemy_struct_kind(r.kind) or enemy_struct_kind(e.kind)) and (r.x == nil or r.y == nil or r.z == nil) then
        local ar = S.aim_raw
        local pt = type(ar) == 'table' and (ar.impact or ar.camera_point) or nil
        if type(pt) == 'table' and pt.x and pt.y and pt.z then
            r.x, r.y, r.z = pt.x, pt.y, pt.z
        end
    end

    -- 主记录已经建立后，部件上报的较小 max_health 不能把主上限拉低。
    local old_max = tonumber(r.max) or 0
    local new_max = math.max(old_max, max)
    local authoritative = old_max == 0 or (max > 0 and max >= old_max * 0.75)
    local hp
    if dead and not part then
        hp = 0
    elseif authoritative and e.health ~= nil then
        hp = tonumber(e.health) or r.hp or new_max
    elseif dmg > 0 then
        -- 装甲/触手等部件不回报主血条：按伤害把主条扣下去，至少让它有反馈。
        hp = (r.hp or new_max) - dmg
    else
        hp = r.hp or new_max
    end
    hp = math.max(0, hp)
    if new_max > 0 then hp = math.min(hp, new_max) end
    -- 部件伤害只是近似扣主血，不能把还活着的主目标扣成 0。
    if part and parent and new_max > 0 then hp = math.max(1, hp) end

    -- 2.8.2: Never let a torso/part sub-event overwrite the main species name or semantic_id.
    if (not parent and not part) or not r.sem or r.sem == '' then
        if not part then r.sem = tostring(e.semantic_id or r.sem or '') end
    end
    if not r.name or r.name == '' then
        r.name = part and (CFG.ui_lang == 'en' and 'HOSTILE' or '敌人') or enemy_name(e)
    elseif not part and (r.name == '敌人' or r.name == 'HOSTILE' or M3.is_part_only_name(r.name)) then
        local cand = enemy_name(e)
        if cand ~= '' and not M3.is_part_only_name(cand) then r.name = cand end
    end
    -- Extract primary weakpoint/damaged zone health ratio for the narrow 6-segment bar above HP.
    if type(e.zones) == 'table' then
        local best_z, best_prio = nil, -1
        for zi = 1, #e.zones do
            local z = e.zones[zi]
            if type(z) == 'table' then
                local zm = tonumber(z.max) or 0
                local za = tonumber(z.after)
                if za == nil then za = tonumber(z.health) end
                if zm > 0 and za ~= nil then
                    local zk = M3.classify_zone and M3.classify_zone(z) or 'armor'
                    local zp = (zk == 'head' and 3) or (zk == 'weakspot' and 2) or 1
                    if (tonumber(z.damage) or 0) > 0 then zp = zp + 2 end
                    if zp > best_prio then
                        best_prio = zp
                        best_z = { frac = math.max(0, math.min(1, za / zm)), name = z.name }
                    end
                end
            end
        end
        if best_z then
            r.zone_frac = best_z.frac
            r.zone_name = best_z.name
        end
    end
    r.max = new_max
    r.hp = hp
    r.frac = new_max > 0 and math.max(0, math.min(1, hp / new_max)) or 0
    r.size = enemy_tier(new_max) * 1000000 + new_max
    r.last = now
    -- 2.8.10 (A-2 fix): Never mix integer hub unit_id into r.unit (reserved for Stingray userdata).
    local uid = tonumber(e.unit_id)
    if uid then r.hub_uid = uid end
    r.kind = e.kind or r.kind
    r.entity = e.entity_id or r.entity
    if force then r.force_t = now end
    r.dead = (dead == true and not part) or (not part and hp <= 0) or (r.dead == true)
    if r.dead and not r.dead_t then r.dead_t = now end

    -- 记住最后位置：血条跟着怪走，不是固定 HUD 卡
    local eobj = e.entity
    local pos = e.position or e.pos or (type(eobj) == 'table' and (eobj.pos or eobj.position))
    if pos ~= nil then
        local px, py, pz = tonumber(M3.raw_field(pos, 'x')), tonumber(M3.raw_field(pos, 'y')), tonumber(M3.raw_field(pos, 'z'))
        if px and py and pz then
            r.x, r.y, r.z = px, py, pz
        end
    end
    r.dist = enemy_dist(r)

    -- 准星下方的当前受击目标百分比：只由玩家自己的伤害触发；之后队友继续打也会刷新数值。
    if mine and dmg > 0 and r.max > 0 and CFG.enemy_hp.hit_pct ~= false then
        ENEMY.hit = {
            key = key, name = r.name, hp = r.hp, max = r.max,
            frac = r.frac, t0 = now, dead = r.dead == true,
        }
    elseif ENEMY.hit and ENEMY.hit.key == key then
        ENEMY.hit.name, ENEMY.hit.hp, ENEMY.hit.max = r.name, r.hp, r.max
        ENEMY.hit.frac, ENEMY.hit.dead = r.frac, r.dead == true
    end
    if dead and mine and r.dead then
        ENEMY.hit = {
            key = key, name = r.name, hp = 0, max = r.max or 0,
            frac = 0, t0 = now, dead = true,
        }
    end

    if ENEMY.current and ENEMY.current.key == key then
        if r.dead then
            ENEMY.current = nil
            S.enemy = nil
            ENEMY.pick_at = now + 0.12
        else
            -- range=0 时不按距离切目标；保留当前目标直到死亡/超时。
            local range = enemy_range()
            local near = (range and r.dist and r.dist > range) and enemy_close_best(r.key) or nil
            if near then
                ENEMY.current = near
                S.enemy = near
                log(string.format('enemy: switch near %s dist=%s', tostring(near.name), tostring(near.dist)))
            elseif range and (not r.dist or r.dist > range) then
                ENEMY.current = nil
                S.enemy = nil
                ENEMY.pick_at = now + 0.12
            else
                ENEMY.current = r
                S.enemy = r
            end
        end
    elseif not ENEMY.current then
        if ENEMY.pick_at == 0 then ENEMY.pick_at = now + 0.12 end
    end
end

-- 准星射线选敌：用 D.aim() 的相机位置/朝向算目标相对射线的最小夹角。
-- 只从已经进入 ENEMY.pool 的目标里选（受击/已发现），不额外扫描世界。
local function enemy_height(r)
    local sem = tostring(r.sem or ''):lower()
    -- 孢子喷涌虫是"大蘑菇"：比普通结构高得多，按 5m 算会瞄伞盖选不中
    if sem:find('bug_fog_generator', 1, true) then return 9.0 end
    if sem:find('strider', 1, true) then return 8.0 end
    if sem:find('charger', 1, true) or sem:find('behemoth', 1, true) then return 3.2 end
    if enemy_struct_kind(r.kind) then return 5.0 end
    local max = tonumber(r.max) or 0
    if max >= 2500 then return 4.5
    elseif max >= 1000 then return 3.0 end
    return 1.6
end

-- 血条锚点比例：重型（max 血量 >= heavy_hp，或 charger/strider 这类重型类型）贴身体下部，
-- 其它单位贴脚底。两个比例都能在 config 里调。
local function enemy_anchor_frac(r)
    local E = CFG.enemy_hp or {}
    local heavy = (tonumber(r.max) or 0) >= (tonumber(E.heavy_hp) or 1000) or enemy_heavy_type(r)
    if heavy then return tonumber(E.anchor_frac_heavy) or 0.4 end
    return tonumber(E.anchor_frac) or 0.1
end

local function enemy_aim_angle(r)
    local cam, fwd = S.aim_cam, S.aim_fwd
    if not cam or not fwd then return nil end
    local px, py, pz = tonumber(r.x), tonumber(r.y), tonumber(r.z)
    if not (px and py and pz) then return nil end
    local height = enemy_height(r)
    local best = nil
    for pass = 1, #AIM_HEIGHT_FRACS do
        local dy = height * AIM_HEIGHT_FRACS[pass]
        -- HD2 是 Z 轴朝上：身高要加在 z 上（加在 y 上等于往地图里平移）
        local vx, vy, vz = px - cam.x, py - cam.y, pz + dy - cam.z
        local t = vx * fwd.x + vy * fwd.y + vz * fwd.z
        if t > 0.5 then
            local d2 = vx * vx + vy * vy + vz * vz
            local perp2 = d2 - t * t
            if perp2 < 0 then perp2 = 0 end
            local angle = math.sqrt(perp2) / t
            if not best or angle < best.angle then best = { angle = angle, t = t } end
        end
    end
    return best
end

local function enemy_aim_pick()
    local cam, fwd = S.aim_cam, S.aim_fwd
    if not cam or not fwd then return nil end
    if S.aim_hit == false then return nil end
    local now = S.now or 0
    local min_tier = enemy_min_tier()
    local hold = tonumber(CFG.enemy_hp and CFG.enemy_hp.hold) or 8
    local max_angle = math.tan(math.rad(tonumber(CFG.enemy_hp and CFG.enemy_hp.aim_angle) or 1.5))
    local aim_dist = tonumber(S.aim_dist)
    local margin_ratio = tonumber(CFG.enemy_hp and CFG.enemy_hp.aim_margin) or 0.05

    -- 当前目标仍在准星锥内就先保持，避免准星轻微抖动导致卡片闪换。
    local cur = ENEMY.current
    if cur and not cur.dead and enemy_mine_fresh(cur, now) then
        local hit = enemy_aim_angle(cur)
        if hit and hit.angle <= max_angle then return cur end
    end

    local best, bestang = nil, 1e9
    for _, r in pairs(ENEMY.pool) do
        local tier = math.floor((r.size or 0) / 1000000)
        if not r.dead and (tier >= min_tier or enemy_forced(r, now) or enemy_heavy_type(r))
            and enemy_mine_fresh(r, now) and (now - (r.last or 0)) <= hold then
            local hit = enemy_aim_angle(r)
            if hit and hit.angle <= max_angle and hit.angle < bestang then
                -- 相机命中点距离用来排除准星后面/墙后的远目标；按目标高度放大容差。
                local margin = aim_dist and math.max(4, aim_dist * margin_ratio, enemy_height(r) * 0.75) or nil
                if not aim_dist or not margin or math.abs(hit.t - aim_dist) <= margin then
                    best, bestang = r, hit.angle
                end
            end
        end
    end
    return best
end

local function on_enemy_damaged(e) enemy_update(e, false) end
local function on_enemy_died(e) enemy_update(e, true) end

-- ============================================================
-- 0.14.94 · 事件合流
-- ------------------------------------------------------------
--  1) 合并订阅：原来 entity_damaged / entity_died 各订阅两次（伤害数字 + 敌人血条），
--     现在只订阅一次、回调里分发给两条消费路径。这是真正减 Hub 分发成本的那一刀。
--  2) 100ms 缓冲：同一目标 100ms 内的连续伤害合并成一条再处理，减少每帧的表格分配与投影计算。
--     代价：伤害数字最多延迟 100ms。死亡事件会先 flush，所以击杀数字不会被算错。
-- ============================================================
local FLUSH_DT = 0.100
local Q_MAX = 96
-- [1.0.63] 血量记忆表的兜底：30 秒没再挨打就丢，最多留 256 条。
-- 它只在死亡事件里消费；打伤没打死的实体会一直留着（审查 M3）。
local HP_SEEN_TTL, HP_SEEN_MAX = 30, 256

local function snap_pos(pos)
    if pos == nil then return nil end
    local x, y, z = tonumber(M3.raw_field(pos, 'x')), tonumber(M3.raw_field(pos, 'y')), tonumber(M3.raw_field(pos, 'z'))
    if not (x and y and z) then return nil end
    return { x = x, y = y, z = z }
end

-- 把引擎事件抄成纯数据。必须在回调里立刻抄完，不能长期持有原表。
local function snap_event(e)
    if type(e) ~= 'table' then return nil end
    local rec = {
        entity_id        = tonumber(e.entity_id),
        damage           = tonumber(e.damage),
        health           = tonumber(e.health),
        max_health       = tonumber(e.max_health),
        local_attacker   = e.local_attacker == true,
        attacker_local   = e.attacker_local == true,
        local_killer     = e.local_killer == true,
        downed_by_entity = tonumber(e.downed_by_entity),
        enemy            = e.enemy == true,
        kind             = e.kind,
        faction          = e.faction,
        name             = e.name,
        display_name     = e.display_name,
        semantic_id      = e.semantic_id,
        -- 0.14.96：炮台归因要用（0.4 起 Hub 就给了这几个字段）
        attacker_entity  = tonumber(e.attacker_entity),
        attacker_name    = e.attacker_name,
        attacker_semantic_id = e.attacker_semantic_id,
        attacker_type    = e.attacker_type,
        unit_id          = tonumber(e.unit_id),
        network_id       = tonumber(e.network_id),
        is_part          = e.is_part == true,
    }
    if type(e.zones) == 'table' then
        local zs = {}
        for zi = 1, math.min(#e.zones, 16) do
            local z = e.zones[zi]
            if type(z) == 'table' then
                zs[#zs + 1] = {
                    index = tonumber(z.index),
                    name = z.name,
                    hash = z.hash,
                    before = tonumber(z.before),
                    after = tonumber(z.after),
                    health = tonumber(z.health),
                    max = tonumber(z.max),
                    damage = tonumber(z.damage),
                    destroyed = z.destroyed == true,
                }
            end
        end
        if #zs > 0 then rec.zones = zs end
    end
    local p = snap_pos(e.position)
    if not p and type(e.entity) == 'table' then
        p = snap_pos(e.entity.pos) or snap_pos(e.entity.position)
    end
    if not p then p = snap_pos(e.pos) end
    rec.position = p
    rec.pos = p
    if type(e.entity) == 'table' then
        rec.entity = { pos = p, avatar = e.entity.avatar, unit = e.entity.unit }
    elseif p then
        rec.entity = { pos = p }
    end
    return rec
end

-- ============================================================
-- 0.14.96 · 炮台采样（临时探针，只写日志）
-- ------------------------------------------------------------
-- 要验证两件事：
--   1) 炮台放下时 entity_spawned 会不会报，报出来的 name / semantic_id 是什么
--   2) 炮台开火时 entity_damaged 的 attacker_* 能不能指到那个炮台
-- 不改任何显示与判定。CFG.probe_turrets = false 即可整体关闭。
-- ============================================================
local TP = { spawn = {}, vocab = {}, vocab_n = 0, dmg = {}, die = {} }

local function tp_on()
    return CFG.debug_log and CFG.probe_turrets == true
end

local function tp_is_turret(a, b, c)
    local s = (tostring(a or '') .. ' ' .. tostring(b or '') .. ' ' .. tostring(c or '')):lower()
    return enemy_any(s, ENEMY_TURRET_WORDS)
end

local function tp_spawn(e)
    if not tp_on() or type(e) ~= 'table' then return end
    local nm = tostring(e.name or '')
    local sm = tostring(e.semantic_id or '')
    local key = nm .. '|' .. sm
    if tp_is_turret(nm, sm) then
        if not TP.spawn[key] then
            TP.spawn[key] = true
            log(string.format('TP spawn TURRET name=%s sem=%s eid=%s unit=%s net=%s kind=%s',
                nm, sm, tostring(e.entity_id), tostring(e.unit_id),
                tostring(e.network_id), tostring(e.kind)))
        end
    elseif TP.vocab_n < 90 and not TP.vocab[key] then
        TP.vocab[key] = true
        TP.vocab_n = TP.vocab_n + 1
        log('TP vocab name=' .. nm .. ' sem=' .. sm .. ' kind=' .. tostring(e.kind))
    end
end

local function tp_damage(rec)
    if not tp_on() or not rec then return end
    local a_nm = tostring(rec.attacker_name or '')
    local a_sm = tostring(rec.attacker_semantic_id or '')
    local a_e  = rec.attacker_entity
    if a_nm == '' and a_sm == '' and a_e == nil then return end
    local key = a_nm .. '|' .. a_sm
    local c = TP.dmg[key]
    if not c then c = { n = 0, shown = 0 }; TP.dmg[key] = c end
    c.n = c.n + 1
    if c.shown < 4 then
        c.shown = c.shown + 1
        log(string.format('TP dmg atk=%s|%s ent=%s local=%s dmg=%s victim=%s|%s',
            a_nm, a_sm, tostring(a_e), tostring(rec.local_attacker),
            tostring(rec.damage), tostring(rec.name), tostring(rec.semantic_id)))
    elseif c.n % 250 == 0 then
        log(string.format('TP dmg count %s|%s = %d', a_nm, a_sm, c.n))
    end
end

local function tp_death(rec)
    if not tp_on() or not rec then return end
    local nm = tostring(rec.name or '')
    local sm = tostring(rec.semantic_id or '')
    if not tp_is_turret(nm, sm) then return end
    local key = nm .. '|' .. sm
    if TP.die[key] then return end
    TP.die[key] = true
    log(string.format('TP death name=%s sem=%s eid=%s local_killer=%s',
        nm, sm, tostring(rec.entity_id), tostring(rec.local_killer)))
end

local function q_clear()
    S.q = nil
    S.q_idx = nil
end

local function q_flush()
    local list = S.q
    if not list or #list == 0 then
        q_clear()
        return
    end
    S.q = nil
    S.q_idx = nil
    for i = 1, #list do
        local r = list[i]
        local ok1, err1 = pcall(on_damaged, r)
        if not ok1 then
            S.q_err = (S.q_err or 0) + 1
            if S.q_err <= 3 then log('q: on_damaged ' .. tostring(err1)) end
        end
        local ok2, err2 = pcall(on_enemy_damaged, r)
        if not ok2 then
            S.q_err = (S.q_err or 0) + 1
            if S.q_err <= 3 then log('q: on_enemy_damaged ' .. tostring(err2)) end
        end
    end
end

function M.q_push(rec)
    if not rec then return end
    S.q = S.q or {}
    S.q_idx = S.q_idx or {}
    -- 归属不同不能合并：我的伤害和别人的伤害混在一起会把数字算错
    local k = tostring(rec.entity_id or 0) .. (rec.local_attacker and '|m' or '|x')
    local slot = S.q_idx[k]
    if slot then
        slot.damage = (slot.damage or 0) + (rec.damage or 0)
        slot.health = rec.health or slot.health
        if rec.max_health then
            slot.max_health = math.max(slot.max_health or 0, rec.max_health)
        end
        -- 合并窗口里可能先来部件、后来主目标：保留能归因到玩家的字段。
        if rec.local_attacker then slot.local_attacker = true end
        if rec.attacker_local then slot.attacker_local = true end
        slot.attacker_entity = rec.attacker_entity or slot.attacker_entity
        slot.attacker_name = rec.attacker_name or slot.attacker_name
        slot.attacker_semantic_id = rec.attacker_semantic_id or slot.attacker_semantic_id
        slot.attacker_type = rec.attacker_type or slot.attacker_type
        slot.kind = rec.kind or slot.kind
        slot.faction = rec.faction or slot.faction
        slot.name = rec.name or slot.name
        slot.display_name = rec.display_name or slot.display_name
        slot.semantic_id = rec.semantic_id or slot.semantic_id
        if rec.position then
            slot.position = rec.position
            slot.pos = rec.position
            if slot.entity then slot.entity.pos = rec.position end
        end
        slot.merged = (slot.merged or 1) + 1
    else
        rec.t = S.now or 0
        S.q[#S.q + 1] = rec
        S.q_idx[k] = rec
        if #S.q > Q_MAX then q_flush() end
    end
end

function M.on_damage_any(e)
    if type(e) ~= 'table' then return end
    local rec = snap_event(e)
    tp_damage(rec)
    M.q_push(rec)
end

function M.on_death_any(e)
    if type(e) ~= 'table' then return end
    q_flush()          -- 先冲掉挂起伤害：on_died 要用 hp_seen 推算击杀数字
    local rec = snap_event(e)
    if not rec then return end
    tp_death(rec)
    local ok1, err1 = pcall(on_died, rec)
    if not ok1 then log('q: on_died ' .. tostring(err1)) end
    local ok2, err2 = pcall(on_enemy_died, rec)
    if not ok2 then log('q: on_enemy_died ' .. tostring(err2)) end
end

local function unsub_one(sub)
    if not sub then return end
    pcall(function()
        if type(sub.unsubscribe) == 'function' then sub:unsubscribe() end
    end)
end

function M.detach_subs()
    unsub_one(S.sub);            S.sub = nil
    unsub_one(S.sub_died);       S.sub_died = nil
    unsub_one(S.sub_blast);      S.sub_blast = nil
    unsub_one(S.sub_names);      S.sub_names = nil
    unsub_one(S.sub_call);       S.sub_call = nil
    unsub_one(S.sub_mstart);     S.sub_mstart = nil
    unsub_one(S.sub_bughole);    S.sub_bughole = nil
    unsub_one(S.sub_kattr);      S.sub_kattr = nil
    unsub_one(S.sub_zdmg);       S.sub_zdmg = nil
    unsub_one(S.sub_mend);       S.sub_mend = nil
    unsub_one(S.sub_enemy);      S.sub_enemy = nil
    unsub_one(S.sub_enemy_died); S.sub_enemy_died = nil
end

-- [1.0.64] 任务级状态统一清理：进出任务 / 换图 / 停用都走这里。
-- 旧版只在 Hub 复位时清，弹药识别表、伤害数字、血量记忆会跨任务留着（审查 M3）。
function M.reset_mission_state(preserve_ending)
    Cue.reset_mission(preserve_ending)
    Places.reset()
    S.voice_players, S.voice_marks, S.voice_host_is_local, S.voice_t = nil, nil, nil, nil
    S.in_jammer, S.in_cog = false, false
    S.hitm, S.hitm_killed = nil, {}
    M3.poi_land_at, M3.warn_key, M3.warn_t0 = nil, nil, nil
    S.hud_avatar=nil
    S.incoming,S.call_ids,S.pips={},{},{}
    M3.effects,M3.waist_health=nil,nil
    M.reset_multiplayer()
    S.strat_catalog, S.strat_catalog_at = nil, nil
    M._clear_cam_cache()
    q_clear()
    S.dmg = {}
    S.dmg_pending = {}
    S.dmg_pk = 0
    S.hp_seen = {}
    S.hp_seen_t = {}
    S.hp_seen_n = 0
    S.hp_seen_at = 0
    AMMO.rec = {}
    AMMO.names = {}
    S.cam_dbg_t = 0
    if enemy_clear then pcall(enemy_clear) end
end

-- Hub 交回 ready 时的完整复位：清掉所有可能过期的状态
function M.hub_reset_state()
    Cue.reset_mission()
    Places.reset()
    S.voice_players, S.voice_marks, S.voice_host_is_local, S.voice_t = nil, nil, nil, nil
    S.in_jammer, S.in_cog = false, false
    S.hitm, S.hitm_killed = nil, {}
    M3.poi_land_at, M3.warn_key, M3.warn_t0 = nil, nil, nil
    S.hud_avatar=nil
    S.incoming,S.call_ids,S.pips={},{},{}
    M3.effects,M3.waist_health=nil,nil
    S.strat_catalog, S.strat_catalog_at = nil, nil
    q_clear()
    S.dmg = {}
    S.hp_seen = {}
    S.hp_seen_t = {}
    S.hp_seen_n = 0
    S.hp_seen_at = 0
    S.dmg_pending = {}
    S.dmg_pk = 0
    S.players = nil
    S.boosters = nil
    S.next_refresh = 0
    S.next_players = 0
    S.mt_last = nil
    S.mt_same = 0
    S.flow_bad = false
    S.flow_warn = false
    S.budget_mark = nil
    M.reset_multiplayer()
    if enemy_clear then pcall(enemy_clear) end
end

-- 带退避的重订阅：Hub 刚恢复时预算可能还是满的，连着猛订会把 failed/ready 打成乒乓
local function hub_try_attach()
    if S.sub then return true end
    local now = S.now or 0
    if now < (S.hub_retry_at or 0) then return false end
    local ok = M.attach()
    if ok then
        S.hub_gen = (S.hub_gen or 0) + 1
        S.hub_backoff = 0.5
        S.hub_retry_at = 0
        log(string.format('hub: resubscribed gen=%d', S.hub_gen))
        return true
    end
    S.hub_backoff = math.min((S.hub_backoff or 0.5) * 2, 8)
    S.hub_retry_at = now + S.hub_backoff
    log(string.format('hub: resubscribe failed, retry in %.1fs', S.hub_backoff))
    return false
end

-- 断流检测：state 说 ready 但 mission.now 不前进，才是真正的假 ready
local FLOW_LIMIT = 1.0
function M.flow_check()
    if S.in_mission ~= true or S.ui_open or S.locked or S.hud_off then
        S.mt_last = S.m_now
        S.mt_same = 0
        if S.flow_bad then S.flow_bad = false; log('flow: clear (not in mission)') end
        return
    end
    local mt = tonumber(S.m_now)
    if not mt then
        S.mt_same = 0
        return
    end
    if S.mt_last == nil or mt ~= S.mt_last then
        S.mt_last = mt
        S.mt_same = 0
        S.flow_warn = false
        S.budget_mark = nil
        if S.flow_bad then
            S.flow_bad = false
            log('flow: recovered mt=' .. tostring(mt))
        end
        return
    end
    S.mt_same = (S.mt_same or 0) + 1
    local d = rawget(_G, 'HD2Data')
    local function diag()
        if type(d) ~= 'table' or type(d.diagnostics) ~= 'function' then return nil end
        local okd, dg = pcall(d.diagnostics)
        if okd and type(dg) == 'table' then return dg end
        return nil
    end
    -- 阶段一（1 秒）：只记录，不隐藏。
    -- 0.6.5 起 Hub 遇到 E_BUDGET 会把事件顺延到下一拍，mission.now 短暂停走是正常的，
    -- 这时候隐藏 HUD 就是误伤。所以先取证。
    if not S.flow_warn and S.mt_same >= math.floor(FLOW_LIMIT * 10) then
        S.flow_warn = true
        local dg = diag()
        S.budget_mark = dg and tonumber(dg.budget_steps) or nil
        log('flow: STALL(1s) mt=' .. tostring(mt) .. ' 先观察，不隐藏'
            .. (dg and string.format(' state=%s step_failures=%s budget_steps=%s step_ms=%s',
                tostring(dg.state), tostring(dg.step_failures),
                tostring(dg.budget_steps), tostring(dg.step_ms)) or ''))
    end
    -- 阶段二（3 秒）：还不动才算真断流，这时才隐藏并留下完整快照。
    if not S.flow_bad and S.mt_same >= math.floor(FLOW_LIMIT * 30) then
        S.flow_bad = true
        local dg = diag()
        local grew = 0
        if dg and S.budget_mark and tonumber(dg.budget_steps) then
            grew = tonumber(dg.budget_steps) - S.budget_mark
        end
        log('flow: HIDE mt=' .. tostring(mt) .. ' 数据 3s 未前进，budget_steps 增长=' .. tostring(grew))
        if dg then
            log(string.format('flow: diag state=%s step_failures=%s restarts=%s budget_steps=%s aborted=%s',
                tostring(dg.state), tostring(dg.step_failures), tostring(dg.restarts),
                tostring(dg.budget_steps), tostring(dg.aborted_steps)))
        end
    end
end

-- 血条双卡：主卡 = 当前锁定目标，副卡 = 最近受伤的另一个目标。
-- 只影响绘制，不改锁定逻辑（enemy_pick / enemy_close_best 原样）。
-- [0.15.23] 复用列表，避免每帧建表；数量用 n 记，不依赖 # 对空洞的判定。
local CARDS = {}
function M.enemy_cards()
    local now = S.now or 0
    local E = CFG.enemy_hp or {}
    local hold = tonumber(E.hold) or 8
    local dead_hold = tonumber(E.dead_hold) or 1.5
    -- 副卡取消：其它目标统一走 overhead（同一张卡），否则同一个单位会被画两次
    local max_cards = 1
    local n = 0
    local cur = ENEMY.current
    if cur and (not cur.dead or (now - (cur.dead_t or 0)) <= dead_hold) then
        n = 1
        CARDS[1] = cur
    else
        CARDS[1] = nil
    end
    CARDS[2] = nil
    if max_cards >= 2 then
        local best, best_t = nil, -1
        for _, r in pairs(ENEMY.pool) do
            local tier = math.floor((r.size or 0) / 1000000)
            if r ~= cur and r.key and (tier >= enemy_min_tier() or enemy_forced(r, now) or enemy_heavy_type(r)) then
                local fresh = (now - (r.last or 0)) <= hold
                local dying = r.dead and (now - (r.dead_t or 0)) <= dead_hold
                if fresh and (not r.dead or dying) and (r.last or 0) > best_t then
                    best, best_t = r, r.last or 0
                end
            end
        end
        if best then
            if n > 0 then
                CARDS[2] = best
                n = 2
            else
                CARDS[1] = best
                n = 1
            end
        end
    end
    S.enemies = (n > 0) and CARDS or nil
    S.enemy = CARDS[1]
end

-- 官方准星：hub 的 aim() 已经告诉我们准星下是谁，直接用它，不再靠角度锥猜
function M.enemy_from_aim(a)
    if type(a) ~= 'table' then return nil end
    local sem = a.sem
    if type(sem) ~= 'string' or sem == '' then return nil end
    local hp = tonumber(a.hp)
    local max = tonumber(a.max)
    if not hp and not max then return nil end
    local pt = a.target or a.impact or a.camera_point
    local x = type(pt) == 'table' and tonumber(pt.x) or nil
    local y = type(pt) == 'table' and tonumber(pt.y) or nil
    local z = type(pt) == 'table' and tonumber(pt.z) or nil
    if not (x and y and z) then
        local c, f = a.camera, a.forward
        local dd = tonumber(a.distance) or 20
        if type(c) == 'table' and type(f) == 'table' then
            local cx, cy, cz = tonumber(c.x), tonumber(c.y), tonumber(c.z)
            local fx, fy, fz = tonumber(f.x), tonumber(f.y), tonumber(f.z)
            if cx and cy and cz and fx and fy and fz then
                x, y, z = cx + fx * dd, cy + fy * dd, cz + fz * dd
            end
        end
    end
    local key = 'aim:' .. sem
    local r = ENEMY.pool[key]
    if not r then
        if (ENEMY.n or 0) >= 64 then enemy_evict_one() end
        r = { key = key }
        ENEMY.pool[key] = r
        ENEMY.n = (ENEMY.n or 0) + 1
    end
    r.sem = sem
    r.name = enemy_name({ sem = sem })
    r.hp = hp or r.hp
    r.max = max or r.max
    r.frac = (r.max and r.max > 0 and r.hp) and (r.hp / r.max) or r.frac
    if x and y and z then r.x, r.y, r.z = x, y, z end
    r.last = S.now or 0
    r.size = enemy_size(r)
    r.dead = (hp ~= nil and hp <= 0) or false
    return r
end

-- 准星指着建筑：取最近 2 秒内挨过打的结构（建筑不会动，用命中点坐标即可）
function M.enemy_struct_aim()
    local ar = S.aim_raw
    if type(ar) ~= 'table' or ar.camera_hit ~= true then return nil end
    local now = S.now or 0
    local best, bestt = nil, -1
    for _, r in pairs(ENEMY.pool) do
        if r.kind == 'structure' and not r.dead and (now - (r.last or 0)) <= 2
            and (r.last or 0) > bestt and r.x and r.y and r.z then
            best, bestt = r, r.last or 0
        end
    end
    return best
end

-- 一个目标在屏幕上的"最近点"：按多个身高采样投影，取离准星最近的那个。
-- 单点投影对建筑（原点在地基）和小体积单位都太苛刻，准星明明在它身上却差几十像素。
local function enemy_screen_best(r, cx, cy)
    local rx = (RenderM3 and RenderM3.px) or 1
    local ry = (RenderM3 and RenderM3.py) or 1
    local h = enemy_height(r)
    -- 用"身体下沿 → 上沿"这条屏幕线段，算准星到线段的距离。
    -- 原来按 0.15/0.45/0.75/0.95 四点采样：越高的单位相邻采样点隔得越开
    -- （泰坦 8m 在 30m 外大约 2.4m 一档），准星落在两档中间就永远选不中。
    local bx, by = enemy_bar_screen(r.x, r.y, r.z + h * 0.05, true)
    if not bx then return nil end
    local tx, ty = enemy_bar_screen(r.x, r.y, r.z + h * 0.95, true)
    if not tx then tx, ty = bx, by end
    local vx, vy = (tx - bx) * rx, (ty - by) * ry
    local px, py = (cx - bx) * rx, (cy - by) * ry
    local len2 = vx * vx + vy * vy
    local t = 0
    if len2 > 0 then
        t = (px * vx + py * vy) / len2
        if t < 0 then t = 0 elseif t > 1 then t = 1 end
    end
    local qx, qy = bx + (tx - bx) * t, by + (ty - by) * t
    local dx, dy = (qx - cx) * rx, (qy - cy) * ry
    return math.sqrt(dx * dx + dy * dy), qx, qy
end

-- 屏幕空间选敌：把候选单位投到屏幕，谁离准星最近就是谁（接近官方准星手感）
local function enemy_screen_pick()
    -- 圆心就是 HUD 跟踪的准星锚点（和屏幕上的准星一致），半径 = 实际着弹范围
    -- 圆心必须是屏幕上的准星位置。S.anchor_* 是玩家本体的投影（第三人称在画面底部中间），
    -- 拿它当圆心等于在脚底画一个判定圈：准星指着怪反而选不中，背后的怪却会被选中。
    local cx = tonumber(S.cross_sx) or tonumber(S.cross_x) or tonumber(S.anchor_x)
    local cy = tonumber(S.cross_sy) or tonumber(S.cross_y) or tonumber(S.anchor_y)
    if not (cx and cy) then return enemy_aim_pick() end
    local now = S.now or 0
    local hold = tonumber(CFG.enemy_hp and CFG.enemy_hp.hold) or 8
    local tol = tonumber(CFG.enemy_hp and CFG.enemy_hp.aim_radius_px) or 36
    local best, bestd, bsx, bsy
    for _, r in pairs(ENEMY.pool) do
        local fresh = (now - (r.last or 0)) <= hold
        if not r.dead and fresh and enemy_mine_fresh(r, now) and r.x and r.y and r.z then
            -- 建筑的体积判定放宽一点：地基原点投影本来就比模型中心偏
            local lim = enemy_struct_kind(r.kind) and tol * 1.8 or tol
            local d, sx, sy = enemy_screen_best(r, cx, cy)
            if d and d < lim and (best == nil or d < bestd) then
                best, bestd, bsx, bsy = r, d, sx, sy
            end
        end
    end
    -- 建筑兜底：准星射线确实打在东西上，而命中点就在这个建筑身边 → 就是它。
    -- 不再依赖"投影点恰好落进判定圈"（大建筑几乎永远对不上）。
    -- 粘滞：当前目标还在放宽后的圈里，就别因为一帧抖动把它换掉/丢掉。
    -- 以前是硬切 36 像素：目标在边缘来回挪一点，卡片就"闪一下没了"。
    local cur = ENEMY.current
    if cur and not cur.dead and enemy_mine_fresh(cur, now) and cur.x and cur.y and cur.z then
        local keep_lim = enemy_struct_kind(cur.kind) and tol * 3.0 or tol * 1.75
        local kd = enemy_screen_best(cur, cx, cy)
        if kd and kd <= keep_lim and (not best or bestd > kd - 8) then
            return cur
        end
    end

    if not best then
        local ar = S.aim_raw
        local pt = (type(ar) == 'table' and ar.camera_hit == true)
            and (ar.impact or ar.camera_point) or nil
        if type(pt) == 'table' and tonumber(pt.x) and tonumber(pt.y) and tonumber(pt.z) then
            local bd
            for _, r in pairs(ENEMY.pool) do
                if enemy_struct_kind(r.kind) and not r.dead and r.x and r.y and r.z
                    and enemy_mine_fresh(r, now) and (now - (r.last or 0)) <= 2 then
                    local dx, dy, dz = r.x - pt.x, (r.y + 2.5) - pt.y, r.z - pt.z
                    local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                    if d <= 4.0 and (not bd or d < bd) then best, bd = r, d end
                end
            end
            if best then
                bsx, bsy = project_player({ position = { x = best.x, y = best.y + 2.5, z = best.z } })
            end
        end
    end
    if best then
        -- 选敌成功就写一次锚点：命中点的 30Hz 更新在 enemy_tick 之后跑，会把它修正成实时值
        -- 选敌只决定"选谁"；锚点统一取模型中点
        local cxs, cys = enemy_bar_screen(best.x, best.y, best.z + enemy_height(best) * enemy_anchor_frac(best), true)
        if cxs then bsx, bsy = cxs, cys end
        if bsx and bsy then
            best.sx, best.sy = bsx, bsy
        end
        log_throttled('pick', string.format('pick: %s kind=%s d=%s',
            tostring(best.name), tostring(best.kind), tostring(math.floor((bestd or 0) + 0.5))), 1.5)
    end
    return best
end

-- ============================================================
-- 实时跟随（只给"不是准星目标"的重型单位）：参考 Enemy HP HUD 的做法 ——
-- 按类型在引擎里找到那只怪、绑一个单位句柄，之后每帧读它的真实坐标。
-- 准星目标不用这套（我们用准星命中点，更稳、零滞后）；建筑永不绑定
-- （原生访问器对结构体是空指针解引用，pcall 拦不住，实测 0xC0000005）。
-- ============================================================
local LIVE = { ok = 0, miss = 0, fail = 0, log_at = 0 }

local function live_world()
    local sr = rawget(_G, 'stingray') or rawget(_G, 's3d')
    if type(sr) ~= 'table' or type(sr.World) ~= 'table' or type(sr.Unit) ~= 'table' then return nil end
    local okw, w = pcall(sr.Application.main_world)
    if not okw or not w then return nil end
    if hud_world_paused(w) then return nil end
    return sr, w
end

local function live_bind(r, sr, w)
    local ty = tostring(r.type or ''):lower()
    if #ty ~= 16 then return false end
    local id = ty
    if type(sr.IdString64) == 'table' and type(sr.IdString64.from_hex) == 'function' then
        local okv, v = pcall(sr.IdString64.from_hex, ty)
        if okv and v ~= nil then id = v end
    end
    local oku, list = pcall(sr.World.units_by_resource, w, id)
    if not oku or type(list) ~= 'table' then return false end
    local best, bd
    for _, u in pairs(list) do
        local okp, p = pcall(sr.Unit.world_position, u)
        -- [1.0.64] 这里不能写 `okp and vec3_xyz(...) or nil`：Lua 的 and/or 只保留第一个返回值，
        -- 三轴会只剩 X，后面 py - r.y 直接报错、整帧 HUD 被跳过（审查 P1-01）。
        local px, py, pz = nil, nil, nil
        if okp then px, py, pz = vec3_xyz(sr, p) end
        if px and py and pz and r.x and r.y and r.z then
            local dx, dy, dz = px - r.x, py - r.y, pz - r.z
            local d = dx * dx + dy * dy + dz * dz
            if not bd or d < bd then best, bd = u, d end
        elseif not best then
            best = u
        end
    end
    if not best then return false end
    r.unit = best
    return true
end

local function enemy_live_update(now)
    -- 同上：场景切换期间不读引擎单位坐标。
    if not (S.in_mission and S.landed and not S.ui_open and not S.frozen) then return end
    local sr, w = live_world()
    if not sr then return end
    local budget = 2      -- 一帧最多新绑两个，别把引擎查询堆在一帧
    local bound = 0
    for _, r in pairs(ENEMY.pool) do
        if r ~= ENEMY.current and not enemy_struct_kind(r.kind) then
            -- 2.8.10 (A-2 fix): Strict userdata guard + fail-closed Unit.alive check.
            if r.unit ~= nil and type(r.unit) ~= 'userdata' then
                r.unit = nil
            end
            if r.unit then
                local alive = false
                if type(sr.Unit.alive) == 'function' then
                    local oka, a = pcall(sr.Unit.alive, r.unit)
                    alive = (oka and a == true)
                end
                local okp, p = false, nil
                if alive then okp, p = pcall(sr.Unit.world_position, r.unit) end
                local px, py, pz = nil
                if okp then px, py, pz = vec3_xyz(sr, p) end
                if px then
                    r.x, r.y, r.z = px, py, pz
                    LIVE.ok = LIVE.ok + 1
                    bound = bound + 1
                else
                    r.unit = nil
                    LIVE.miss = LIVE.miss + 1
                end
            elseif budget > 0 and (r.live_next or 0) <= now and (now - (r.last or 0)) <= 6
                and (enemy_heavy_type(r) or (tonumber(r.max) or 0) >= enemy_heavy_hp()) then
                budget = budget - 1
                if live_bind(r, sr, w) then
                    bound = bound + 1
                else
                    r.live_next = now + 2
                    LIVE.fail = LIVE.fail + 1
                end
            end
        end
    end
    if now >= (LIVE.log_at or 0) then
        LIVE.log_at = now + 6
        log(string.format('live: bound=%d read=%d lost=%d fail=%d', bound, LIVE.ok, LIVE.miss, LIVE.fail))
    end
end

local function enemy_tick()
    if not (CFG.enemy_hp and CFG.enemy_hp.enabled ~= false) then
        if ENEMY.current or ENEMY.hit then enemy_clear() end
        return
    end
    local hit_hold = tonumber(CFG.enemy_hp.hit_pct_hold) or 2.0
    if ENEMY.hit and (S.now or 0) - (ENEMY.hit.t0 or 0) > hit_hold then ENEMY.hit = nil end
    -- 1 秒清一次过期记录；上限 64 条，避免 forced 杂兵把池子撑大。
    if (S.now or 0) >= (ENEMY.prune_at or 0) then
        ENEMY.prune_at = (S.now or 0) + 1
        local hold2 = (tonumber(CFG.enemy_hp.hold) or 8) * 2
        local n = 0
        for k, r in pairs(ENEMY.pool) do
            if r ~= ENEMY.current and ((S.now or 0) - (r.last or 0)) > hold2 then
                ENEMY.pool[k] = nil
            else
                n = n + 1
            end
        end
        ENEMY.n = n
    end
    -- Slice 1 (P0): Q-mark 0.45s prewarm + withdrawnMark instant withdraw
    local mark_list = S.voice_marks or S.marks
    local active_mark_id = nil
    if type(mark_list) == 'table' and #mark_list > 0 then
        local m = mark_list[1]
        if type(m) == 'table' and m.enemy ~= false and m.entity ~= nil then
            active_mark_id = tostring(m.entity)
        end
    end
    if ENEMY.last_mark_id and ENEMY.last_mark_id ~= active_mark_id then
        ENEMY.withdrawn_mark = ENEMY.last_mark_id
    else
        ENEMY.withdrawn_mark = nil
    end
    ENEMY.last_mark_id = active_mark_id
    if ENEMY.withdrawn_mark and ENEMY.current and ENEMY.current.from_mark
        and tostring(ENEMY.current.mark_id or '') == ENEMY.withdrawn_mark then
        ENEMY.current = nil
        S.enemy = nil
    end
    if active_mark_id and ENEMY.mark_prewarm_id ~= active_mark_id then
        ENEMY.mark_prewarm_id = active_mark_id
        ENEMY.mark_prewarm = mark_list[1]
    elseif not active_mark_id then
        ENEMY.mark_prewarm_id, ENEMY.mark_prewarm = nil, nil
    end

    -- 目标完全由准星射线决定；没有命中锥内目标时立即隐藏卡片，命中即将到期 <=0.45s 时预热 Q 标记平滑交接。
    if (S.now or 0) >= (ENEMY.aim_at or 0) then
        ENEMY.aim_at = (S.now or 0) + 0.08
        local aim = enemy_screen_pick()
        local now_m = S.now or 0
        local hold_m = tonumber(CFG.enemy_hp.hold) or 8
        local prewarm_due = (not aim) or (aim.last and (hold_m - (now_m - aim.last)) <= 0.45)
        if prewarm_due and ENEMY.mark_prewarm and (not aim or (aim.last and (hold_m - (now_m - aim.last)) <= 0)) then
            local mk = ENEMY.mark_prewarm
            local mp = mk.position
            local mkey = 'mark:' .. tostring(mk.entity)
            local mr = ENEMY.pool[mkey]
            if not mr then
                mr = { key = mkey, from_mark = true, mark_id = tostring(mk.entity) }
                ENEMY.pool[mkey] = mr
            end
            mr.sem = tostring(mk.name or '')
            mr.name = enemy_name({ name = mk.name, semantic_id = mk.name, sem = mk.name })
            mr.hp = tonumber(mk.health) or mr.hp or 0
            mr.max = tonumber(mk.health_max) or mr.max or mr.hp
            mr.frac = (mr.max and mr.max > 0) and (mr.hp / mr.max) or 1
            if type(mp) == 'table' and tonumber(mp.x) then mr.x, mr.y, mr.z = tonumber(mp.x), tonumber(mp.y), tonumber(mp.z) end
            mr.last = now_m
            aim = mr
        end
        if (S.now or 0) >= (ENEMY.rawlog_at or 0) then
            ENEMY.rawlog_at = (S.now or 0) + 1
            local ar = S.aim_raw
            if type(ar) == 'table' then
                local ip = ar.impact or ar.camera_point or ar.target
                log(string.format('aimraw: sem=%s hp=%s max=%s hit=%s dist=%s pos=%s,%s,%s',
                    tostring(ar.sem), tostring(ar.hp), tostring(ar.max), tostring(ar.camera_hit),
                    tostring(ar.distance),
                    tostring(type(ip) == 'table' and ip.x), tostring(type(ip) == 'table' and ip.y),
                    tostring(type(ip) == 'table' and ip.z)))
            else
                log('aimraw: nil')
            end
            if ENEMY.current then
                local r = ENEMY.current
                log(string.format('card: name=%s key=%s hp=%s max=%s pos=%s,%s,%s sx=%s sy=%s',
                    tostring(r.name), tostring(r.key), tostring(r.hp), tostring(r.max),
                    tostring(r.x), tostring(r.y), tostring(r.z), tostring(r.sx), tostring(r.sy)))
            end
        end
        -- 目标没有位置时，用准星命中点当临时位置（否则卡片/头顶条都投影不出来）
        if aim and (aim.x == nil or aim.y == nil or aim.z == nil) and S.aim_raw then
            local pt = S.aim_raw.impact or S.aim_raw.camera_point
            if type(pt) == 'table' and pt.x and pt.y and pt.z then
                aim.x, aim.y, aim.z = pt.x, pt.y, pt.z
                if not aim.nopos_log then
                    aim.nopos_log = true
                    log('nopos: filled from aim ' .. tostring(aim.sem))
                end
            end
        end
        if aim then
            if ENEMY.current ~= aim then
                log_throttled('enemy: aim', string.format('enemy: aim %s hp=%s/%s sem=%s',
                    tostring(aim.name), tostring(aim.hp), tostring(aim.max), tostring(aim.sem)), 1.0)
            end
            ENEMY.current = aim
            S.enemy = aim
        else
            if ENEMY.current then log_throttled('enemy: aim lost', 'enemy: aim lost', 1.0) end
            ENEMY.current = nil
            S.enemy = nil
        end
    end
    -- [0.15.23] 卡片列表限到 20Hz：draw 只有 10Hz，原先 60Hz 重建纯浪费。
    if (S.now or 0) >= (ENEMY.cards_at or 0) then
        ENEMY.cards_at = (S.now or 0) + 0.05
        M.enemy_cards()
    end
end

local function on_spawned(e)
    if type(e) ~= 'table' then return end
    tp_spawn(e)
    -- 诊断：把任务目标实体打出来（用来分析主线/支线的判定依据）
    if e.kind == 'objective' then
        S.obj_seen = S.obj_seen or {}
        local key = tostring(e.semantic_id or e.name or e.entity_id)
        if not S.obj_seen[key] then
            S.obj_seen[key] = true
            log(string.format('objective: sid=%s name=%s display=%s',
                tostring(e.semantic_id), tostring(e.name), tostring(e.display_name)))
        end
    end
    if e.kind ~= 'weapon' then return end
    local id = e.entity_id
    if not id then return end
    local nm = e.display_name or e.name or e.semantic_id
    if type(nm) == 'string' and nm ~= '' then
        AMMO.names[id] = nm
        local r = AMMO.rec[id]
        if r and not r.name then r.name = nm end
    end
end

-- [HD2Data] 任务开始、任务结束与虫洞摧毁事件（SHD 联合战术频道触发）
local function on_mission_started(e)
    pcall(Cue.on_mission_started, e)
end

local function on_bughole_destroyed(e)
    pcall(Cue.on_bughole_destroyed, e, S.now)
end

-- [HD2Data 0.7] 击杀归因与部位伤害去重（友伤 P0 抢占 + 击杀反馈 + 重型击杀）
local function on_kill_attributed(e)
    if type(e) ~= 'table' or S.ui_open or not S.in_mission then return end
    local now = S.now or 0
    if e.enemy == false and not e.killer_self
        and (e.local_killer or e.killer ~= nil or e.killer_peer ~= nil) then
        local victim = e.victim
        local vid = type(victim) == 'table' and (victim.entity or victim.id) or victim
        local v_is_player = e.victim_is_player and true or false
        if not v_is_player and type(victim) == 'table' and (victim.is_player or victim.peer ~= nil or victim.slot ~= nil) then
            v_is_player = true
        end
        if not v_is_player then
            local vname = tostring(e.victim_name or (type(victim) == 'table' and (victim.name or victim.semantic_id)) or ''):lower()
            if vname:find('helldiver', 1, true) then v_is_player = true end
        end
        if not v_is_player and vid ~= nil then
            local plist = S.players or S.voice_players
            if type(plist) == 'table' then
                for i = 1, #plist do
                    local p = plist[i]
                    if type(p) == 'table' and (p.entity == vid or p.avatar == vid or p.id == vid) then
                        v_is_player = true
                        break
                    end
                end
            end
        end
        if v_is_player then
            -- HOTFIX 2.8.0 (Bug 2): Cue.on_friendly_fire is hard-disabled in src/cue.lua
            -- because victim.peer is missing in kill_attributed and outer guard is not local_killer-only.
            local vpeer = type(victim) == 'table' and victim.peer or nil
            local same_peer = (vpeer ~= nil and e.killer_peer ~= nil and tostring(vpeer) == tostring(e.killer_peer))
            local same_ent = (vid ~= nil and e.killer_entity ~= nil and vid == e.killer_entity)
            if not same_peer and not same_ent then
                pcall(Cue.on_friendly_fire, e, now)
            end
            return
        end
    end
    if not e.local_killer or e.enemy == false then return end
    S.hitm_killed = S.hitm_killed or {}
    local victim = e.victim
    local eid = type(victim) == 'table' and victim.id or victim
    if eid and (S.hitm_killed[eid] or -99) > now - 3 then return end
    if eid then S.hitm_killed[eid] = now end
    local armor = (S.hitm and (S.hitm.kind == 'armor' or S.hitm.kind == 'weakspot') and (now - S.hitm.t0) < 0.35)
    S.hitm = { kind = 'kill', t0 = now, armor = armor }
    pcall(Cue.play_hit_sfx, 'kill', now)
    if type(victim) == 'table' then
        local nm = tostring(victim.name or victim.semantic_id or ''):lower()
        local max_hp = tonumber(victim.max_hp or victim.health_max or 0) or 0
        if max_hp >= 1500
            or nm:find('tank', 1, true) or nm:find('titan', 1, true) or nm:find('strider', 1, true)
            or nm:find('impaler', 1, true) or nm:find('hulk', 1, true) or nm:find('charger', 1, true)
            or nm:find('harvester', 1, true) or nm:find('factory', 1, true) or nm:find('leviathan', 1, true)
            or nm:find('bunker', 1, true) or nm:find('cannon', 1, true) or nm:find('spawner', 1, true) then
            pcall(Cue.on_heavy_kill, victim, now)
        end
    end
end

local function on_zone_damaged(e)
    if type(e) ~= 'table' or S.ui_open or not S.in_mission then return end
    if not e.local_attacker then return end
    local now = S.now or 0
    pcall(Cue.on_zone_damaged, e, now)
    if S.hitm and (S.hitm.kind == 'kill' or S.hitm.kind == 'head') and (now - S.hitm.t0) < 0.24 then return end
    local has_head, has_weak = false, false
    if type(e.zones) == 'table' then
        for zi = 1, #e.zones do
            local z = e.zones[zi]
            if type(z) == 'table' then
                local zk = M3.classify_zone(z)
                if zk == 'head' and (tonumber(z.damage) or 0) > 0 then has_head = true
                elseif zk == 'weakspot' or z.destroyed == true then has_weak = true end
            end
        end
    else
        has_weak = true
    end
    local hk = has_head and 'head' or (has_weak and 'weakspot' or 'armor')
    S.hitm = { kind = hk, t0 = now }
    pcall(Cue.play_hit_sfx, hk, now)
end

-- [HD2Data] 战备呼叫事件：用来区分"空投进场/落地动画"阶段（官方这时图标还是彩色的）
local function on_stratagem_called(e)
    if type(e) ~= 'table' or not e.local_player then return end
    pcall(Cue.on_stratagem_called, e, S.strat_catalog, S.now, S.in_jammer)
    local t = tonumber(e.stratagem)
    if not t then return end
    local dur
    if e.entity_id and S.call_ids and S.call_ids[t]==e.entity_id then return end
    if S.stratagems then
        for i = 1, #S.stratagems do
            local st = S.stratagems[i]
            if st and st.type == t and st.call_in then dur = st.call_in end
        end
    end
    S.call_ids = S.call_ids or {}
    S.call_ids[t]=e.entity_id
    if not dur or dur~=dur or dur <= 0 or dur > 60 then
        if CFG.immersive then
            S.incoming[t]=nil
            S.pips=S.pips or {}
            S.pips[t]=S.now+0.32
            return
        end
        dur=8
    end
    S.incoming[t] = S.now + dur
end

function M.attach()
    if S.sub then return true end
    local d = rawget(_G, 'HD2Data')
    if type(d) ~= 'table' or type(d.on) ~= 'function' then return false end
    local owner = 'mods/local/division_hud'

    -- 0.14.94：damage / death 只订阅一次，回调里再分发给两条消费路径。
    -- 原来这两条各自 d.on() 一次，Hub 每来一个伤害事件要分发两次。
    local ok, sub = pcall(d.on, 'entity_damaged', M.on_damage_any,
        { owner = owner, id = 'dmg_all' })
    if not (ok and sub) then
        log('attach: entity_damaged 订阅失败 ' .. tostring(sub))
        return false
    end
    S.sub = sub

    local okd, subd = pcall(d.on, 'entity_died', M.on_death_any,
        { owner = owner, id = 'death_all' })
    if okd and subd then S.sub_died = subd else log('attach: entity_died 订阅失败') end

    local oke, sube = pcall(d.on, 'explosion', M.on_explosion,
        { owner = owner, id = 'blast' })
    if oke and sube then S.sub_blast = sube end

    local okn, subn = pcall(d.on, 'entity_spawned', on_spawned,
        { owner = owner, id = 'weapon_names' })
    if okn and subn then S.sub_names = subn end

    local okc, subc = pcall(d.on, 'stratagem_called', on_stratagem_called,
        { owner = owner, id = 'strat_call' })
    if okc and subc then S.sub_call = subc end

    local okms, subms = pcall(d.on, 'mission_started', on_mission_started,
        { owner = owner, id = 'mission_start' })
    if okms and subms then S.sub_mstart = subms end

    local okme, subme = pcall(d.on, 'mission_ended', function(e) pcall(Cue.on_mission_ended, e, S.now) end,
        { owner = owner, id = 'mission_end' })
    if okme and subme then S.sub_mend = subme end

    local okbh, subbh = pcall(d.on, 'bughole_destroyed', on_bughole_destroyed,
        { owner = owner, id = 'bughole_dead' })
    if okbh and subbh then S.sub_bughole = subbh end

    local okka, subka = pcall(d.on, 'kill_attributed', on_kill_attributed,
        { owner = owner, id = 'kill_attr' })
    if okka and subka then S.sub_kattr = subka end

    local okzd, subzd = pcall(d.on, 'entity_zone_damaged', on_zone_damaged,
        { owner = owner, id = 'zone_dmg' })
    if okzd and subzd then S.sub_zdmg = subzd end

    log('attach: damage/death/explosion/spawned/stratagem/mission_started/mission_ended/bughole_destroyed/kill_attributed/entity_zone_damaged 共 10 个')
    return true
end

-- ============================================================
-- 绘制
-- ============================================================
-- 0.14.0：raw 后端已删除，这里只剩「MDL3.gui 能不能用」一个判断。
-- 保留 failed 后的 0.25s→4s 退避重试：MDL3.gui 偶发失败时画布还能自己恢复。
local function pick_renderer()
    if not (RenderM3 and RenderM3.available and RenderM3.available()) then return nil end
    if not RenderM3.failed then return RenderM3 end
    local now = S.now or 0
    if not OPT.m3_retry_at then
        OPT.m3_retry_delay = OPT.m3_retry_delay or 0.25
        OPT.m3_retry_at = now + OPT.m3_retry_delay
    end
    if now >= OPT.m3_retry_at then
        OPT.m3_retry_at = nil
        OPT.m3_retry_delay = math.min((OPT.m3_retry_delay or 0.25) * 2, 4)
        pcall(RenderM3.reset)
        log(string.format('M3: retry after failure (next delay %.2fs)', OPT.m3_retry_delay))
        if not RenderM3.failed then
            OPT.m3_retry_delay = 0.25
            return RenderM3
        end
    end
    return nil
end

local function draw_why(msg)
    -- 0.13.10：改成按「每种原因每 5 秒一条」限流，不再总共只打 4 条——
    -- 之前打成 4 条以后就静音，导致看不出「一直在跳过」到底是哪种原因。
    local now = S.now or 0
    S.why_t = S.why_t or {}
    if (S.why_t[msg] or -99) > now - 5 then return end
    S.why_t[msg] = now
    log('draw skip: ' .. msg)
end

-- 0.14.0：可见性判定收敛到**一个**函数。
-- 历史教训：原来 draw() 里有 6 个提前 return，判据分散在 tick 里，
-- 「整块 HUD 不显示」时没人知道卡在哪一条（0.13.8 为此专门加过打点）。
-- 现在 draw() 只问一次「画不画 / 为什么不画 / 画哪个世界」，心跳直接打这个原因。
local function visibility()
    if not (RenderM3 and RenderM3.available and RenderM3.available()) then
        return false, 'no_mdl3_gui'
    end
    -- 0.14.3：画布一旦 failed（MDL3.gui 抛 "x must be a number"），
    -- 以前只能等 pick_renderer 的重试逻辑，而 0.14.0 重构后 draw() 不再调它 →
    -- 一失败就永久黑屏。这里自己按 1 秒退避重建画布，能自愈。
    if RenderM3.failed then
        local now = S.now or 0
        if (S.m3_retry_at or 0) <= now then
            S.m3_retry_at = now + 1.0
            pcall(RenderM3.reset)
            log('M3: canvas failed -> reset and retry')
        end
        if RenderM3.failed then return false, 'm3_failed' end
    end
    if S.ui_open then return false, 'ui_open' end
    -- Data Hub 被打停时不再画最后一帧，避免「画面残留、数据不更新」
    if S.hub_down then return false, 'hub_down' end
    -- 0.14.94：Hub 说 ready、但 mission.now 一秒没前进 —— 这才是"假 ready"
    if S.flow_bad then return false, 'mt_stall' end
    -- 0.14.9：手动总开关（热键）关掉时，整套 HUD 都不画
    if S.hud_off then return false, 'manual_off' end
    -- 0.14.5：操作被锁定（落地空降 / 撤离结算动画）→ 整块 HUD 不画
    if S.locked then return false, 'input_locked' end
    local p = S.player
    if type(p) ~= 'table' then return false, 'no_player' end
    if p.alive==false or (p.life and p.life~='alive') or (type(p.health_frac)=='number' and p.health_frac<=0)
        or (type(p.health)=='number' and p.health<=0 and (tonumber(p.health_max) or 0)>0) then
        return false,'life=dead'
    end
    if CFG.hide_outside_mission ~= false and (S.in_mission == false or S.landed ~= true) then
        return false, string.format('mission=%s landed=%s', tostring(S.in_mission), tostring(S.landed))
    end
    local sr = rawget(_G, 'stingray') or rawget(_G, 's3d')
    if type(sr) ~= 'table' or type(sr.Application) ~= 'table' then
        return false, 'no_stingray'
    end
    local okw, w = pcall(sr.Application.main_world)
    if not okw or not w then
        return false, 'main_world ok=' .. tostring(okw) .. ' w=' .. type(w)
    end
    return true, 'ok', w
end

-- 心跳：每 5 秒一行，把「为什么没画」直接写出来（0.13.10 起，0.14.0 简化）
local function draw_trace(vis, why)
    local now = S.now or 0
    S.hb_t = S.hb_t or -99
    if now - S.hb_t < 5 then return end
    S.hb_t = now
    log(string.format(
        'hb: vis=%s why=%s p=%s life=%s mission=%s landed=%s canvas=%s m3fail=%s sq=%s/%s scr=%s cur=%s frz=%s mt=%s',
        tostring(vis), tostring(why), tostring(type(S.player)),
        tostring(type(S.player) == 'table' and S.player.life or nil),
        tostring(S.in_mission), tostring(S.landed),
        tostring(RenderM3 and RenderM3.canvas ~= nil),
        tostring(RenderM3 and RenderM3.failed),
        tostring(type(S.players) == 'table' and #S.players or 'nil'),
        tostring(CFG.squad and CFG.squad.enabled),
        tostring(S.aim_scr), tostring(S.cur_now),
        tostring(S.locked), tostring(S.m_now)))
end

-- [0.15.23] 状态表复用：draw() 不再每帧新建 35 字段表 + 内联闭包。
-- 所有字段每次显式赋值（含 nil），避免上一帧的值残留。
local HUD_STATE = {}

-- [0.15.23] 伤害数字列表复用：避免每帧新建数组和元素表。
local DMG_OUT = {}
-- TD2 分级跳字色板：常规纯白 / 重创亮橙 / 致命绯红（零每帧分配）
-- 4-color TD2 damage column palette:
--   [1] white #F4F4F2 (normal) / [2] cyan #73AFAD (armor/zone)
--   [3] orange #E28A2B (high dmg/weakspot break) / [4] deep red #DF433D (headshot/kill)
local DMG_COL = {
    { 244, 244, 242 },
    { 115, 175, 173 },
    { 226, 138, 43 },
    { 223, 67, 61 },
}
local DMG_NUM = { n = 0 }
local function dmg_text(v)
    local s = DMG_NUM[v]
    if not s then
        s = tostring(v)
        if DMG_NUM.n < 512 then
            DMG_NUM.n = DMG_NUM.n + 1
            DMG_NUM[v] = s
        end
    end
    return s
end

local function build_damage()
    local DC = CFG.damage
    if not (DC and DC.on ~= false and S.dmg and #S.dmg > 0) then
        for i = #DMG_OUT, 1, -1 do DMG_OUT[i] = nil end
        return nil
    end
    local layout = DC.layout or 'column'
    local life = DC.life or 1.05
    local rise = DC.rise or 32
    local base = DC.size or 22
    local big_sz = DC.big_size or 27
    local now = S.now or 0
    local n = 0

    if layout == 'column' then
        local s = (RenderM3 and RenderM3.s) or 1
        local sw = (RenderM3 and RenderM3.sw) or 1920
        local sh = (RenderM3 and RenderM3.sh) or 1080
        local col_max = math.max(1, math.min(10, tonumber(DC.col_max) or 9))
        -- 2.8.8: Place floating damage column in the upper-right safe zone, clear of both:
        --   (a) the mid-right main waist panel & threat banner, and
        --   (b) the top-right native objective tracker / FPS overlay (top-left yt < 150*s).
        -- Note: damage() treats `y` as bottom-left origin (yt = sh - y - size).
        local pitch = base + 5 * s
        local col_x = math.min(sw - 108 * s, math.floor(sw * 0.80 + 0.5))
        local lay = RenderM3 and RenderM3.LAY
        if lay and lay.x and (lay.total_w or lay.rw) then
            local waist_r = lay.x + (lay.total_w or (lay.ammo_w + lay.rw)) + 20 * s
            if col_x < waist_r and waist_r < sw - 96 * s then col_x = waist_r end
        end
        local base_y = math.floor(sh * 0.54 + 0.5)
        -- Prune expired entries in place
        for i = #S.dmg, 1, -1 do
            if now - S.dmg[i].t0 > life then table.remove(S.dmg, i) end
        end
        local start_i = math.max(1, #S.dmg - col_max + 1)
        local max_y = sh - 152 * s - big_sz
        for i = #S.dmg, start_i, -1 do
            local f = S.dmg[i]
            local age = now - f.t0
            local p_age = math.max(0, math.min(1, age / life))
            local pop_age = now - (f.pop_t or f.t0)
            local pop = 1 + 0.25 * math.max(0, 1 - pop_age * 7)
            local tier = f.tier or (f.kill and 4 or ((f.d >= (DC.big or 150)) and 3 or 1))
            local sz = math.floor((((tier >= 3) and big_sz or base) * pop) + 0.5)
            n = n + 1
            local o = DMG_OUT[n]
            if not o then o = {}; DMG_OUT[n] = o end
            local row = n - 1
            o.x = col_x
            o.y = math.min(max_y, base_y + row * pitch + rise * p_age)
            o.a = math.floor(255 * (1 - p_age * p_age))
            o.s = sz
            o.t = dmg_text(math.floor(f.d + 0.5))
            o.c = DMG_COL[tier] or DMG_COL[1]
            o.glyph = true
        end
        for i = #DMG_OUT, n + 1, -1 do DMG_OUT[i] = nil end
        return n > 0 and DMG_OUT or nil
    end

    local cam, sr2 = M.get_camera()
    if not cam then
        for i = #DMG_OUT, 1, -1 do DMG_OUT[i] = nil end
        return nil
    end
    local stack_count = {}
    for i = #S.dmg, 1, -1 do
        local f = S.dmg[i]
        local age = now - f.t0
        if age > life then
            table.remove(S.dmg, i)
        else
            local sx, sy = M.project_pos(cam, sr2, f.x, f.y, f.z)
            if sx then
                local p_age = age / life
                local popAge = now - (f.pop_t or f.t0)
                local pop = 1 + 0.25 * math.max(0, 1 - popAge * 7)
                local tier = f.tier or (f.kill and 4 or ((f.d >= (DC.big or 150)) and 3 or 1))
                local ek = f.key or 0
                local slot_i = stack_count[ek] or 0
                stack_count[ek] = slot_i + 1
                n = n + 1
                local o = DMG_OUT[n]
                if not o then o = {}; DMG_OUT[n] = o end
                local sz = math.floor((((tier >= 3) and big_sz or base) * pop) + 0.5)
                o.x = sx + (DC.dx or 10)
                o.y = sy + rise * p_age + slot_i * (sz + 3)
                o.a = math.floor(255 * (1 - p_age * p_age))
                o.s = sz
                o.t = dmg_text(math.floor(f.d + 0.5))
                o.c = DMG_COL[tier] or DMG_COL[1]
                o.glyph = true
            end
        end
    end
    for i = #DMG_OUT, n + 1, -1 do DMG_OUT[i] = nil end
    if n == 0 then return nil end
    return DMG_OUT
end


local function draw()
    for id,deadline in pairs(S.incoming) do if deadline <= S.now then S.incoming[id]=nil end end
    if S.pips then for id,deadline in pairs(S.pips) do if deadline<=S.now then S.pips[id]=nil end end end
    local vis, why, w = visibility()
    draw_trace(vis, why)
    if not vis then
        Places.pause()
        M3.effects=nil
        if why=='no_player' or why=='hub_down' or why:match('^life=') then
            M3.waist_health,S.hud_avatar,S.health_show=nil,nil,nil
            S.flash_until=0
            S.incoming,S.call_ids,S.pips={},{},{}
        end
        draw_why(why)
        if RenderM3 and RenderM3.clear then pcall(RenderM3.clear) end
        return
    end
    local R = RenderM3
    local sw, sh = R.begin(w)
    if not sw then
        draw_why('canvas begin failed')
        return
    end

    local flash = 0
    local remain = S.flash_until - S.now
    if remain > 0 then flash = math.min(1, remain / CFG.flash.duration) end

    local ST = HUD_STATE
    ST.avatar   = S.player and (S.player.entity or S.player.unit)
    local _life_chg, _life_ok = M3.guard.life(ST.avatar, S.hud_world, S.in_mission, S.now)
    S.settled = _life_ok
    ST.settled = _life_ok
    if ST.avatar~=S.hud_avatar then
        if S.hud_avatar then S.incoming,S.pips,S.call_ids={},{},{} end
        S.hud_avatar=ST.avatar
        M3.effects,M3.waist_health=nil,nil
        Places.pause()
    end
    ST.position = S.player and S.player.position
    ST.forward  = S.aim_fwd
    ST.weapon   = S.last_weapon
    ST.rounds   = S.rounds
    ST.capacity = S.capacity
    ST.mags     = S.mags
    ST.mags_max = S.mags_max
    ST.mode     = S.ammo_mode
    ST.reserve  = S.reserve
    ST.ammo_type = S.ammo_type
    ST.heat      = S.heat
    ST.backpack  = S.backpack
    ST.pack_bar  = S.pack_bar
    ST.strikes   = S.strikes
    ST.enemy_name_fn = M3.enemy_name
    ST.aim_raw   = S.aim_raw
    ST.project_fn = M3.project_fn
    ST.avatar_unit = S.player and S.player.unit or nil
    ST.world = w or S.hud_world
    ST.me_pos = S.player and S.player.position or S.aim_cam or nil
    ST.jammers = Places and Places.cache and Places.cache.jammers or nil
    ST.ui_open = S.ui_open and true or false
    if not M3.scan3d_log then M3.scan3d_log = function(msg) log(msg, true) end end
    ST.ammo_fed  = S.ammo_fed
    ST.ammo_fed_kind = S.ammo_fed_kind
    ST.backpack_ammo = S.backpack_ammo
    ST.backpack_max = S.backpack_max
    ST.buffs     = S.buffs
    ST.boosters  = S.boosters
    ST.vehicle   = VEH
    ST.players   = S.players
    ST.latency   = S.latency
    ST.squad_strats = S.squad_strats
    ST.squad_strat_ready = S.squad_strat_ready
    ST.backpacks = S.backpacks
    ST.now       = S.now
    ST.enemy     = S.enemy
    ST.enemies   = S.enemies
    ST.overhead  = S.overhead
    ST.hit_pct   = ENEMY.hit
    ST.squad_hide = S.squad_hide
    ST.grenades = S.grenades
    ST.stims    = S.stims
    local fraction=S.player.health_frac
    local current,maximum=tonumber(S.player.health),tonumber(S.player.health_max)
    if current and maximum and maximum>0 and current>=0 and current<=maximum then
        fraction=current/maximum
    end
    ST.valid_hp=type(fraction)=='number' and fraction==fraction and fraction>=0 and fraction<=1
    ST.health=ST.valid_hp and fraction or S.health_show or S.health
    ST.health_hp = current or S.health_hp
    ST.health_max = maximum or S.health_max
    ST.aiming   = S.aiming
    ST.anchor_x = math.floor((S.anchor_x or 0) + 0.5)
    ST.anchor_y = math.floor((S.anchor_y or 0) + 0.5)
    ST.cross_x  = S.cross_sx or S.cross_x
    ST.cross_y  = S.cross_sy or S.cross_y
    ST.ret_kind = S.ret_kind
    ST.ret_on   = S.ret_on
    -- 武器状态卡（射击模式 / 弹种 / 归零）
    ST.wm_mode  = S.wm_mode
    ST.wm_ammo  = S.wm_ammo
    ST.wm_zero  = S.wm_zero
    -- [1.0.37] 准星位置逐帧插值：数据 30Hz、渲染逐帧，不插值会一顿一顿
    do
        local nowd = S.now or 0
        local ddt = nowd - (S.ret_dt_t or nowd)
        if ddt > 0.2 then ddt = 0.2 elseif ddt < 0 then ddt = 0 end
        S.ret_dt_t = nowd
        if S.ret_x and S.ret_y then
            if not S.ret_sx then
                S.ret_sx, S.ret_sy = S.ret_x, S.ret_y
            else
                local R = CFG.ret or {}
                local rate = tonumber(R.smooth) or 150
                local k = 1 - math.exp(-rate * ddt)
                S.ret_sx = S.ret_sx + (S.ret_x - S.ret_sx) * k
                S.ret_sy = S.ret_sy + (S.ret_y - S.ret_sy) * k
            end
        else
            S.ret_sx, S.ret_sy = nil, nil
        end
    end
    ST.ret_x    = S.ret_sx
    ST.ret_y    = S.ret_sy
    ST.stratagems = S.stratagems
    ST.incoming   = S.incoming
    ST.damage     = build_damage()
    RenderM3.build_damage = build_damage
    ST.reinforce  = S.reinforce
    ST.reinforce_unlimited = S.reinforce_unlimited
    ST.stamina  = CFG.show_stamina and S.stamina or nil
    ST.flash    = flash
    ST.pips=S.pips
    ST.place,ST.body_x,ST.body_y=nil,nil,nil
    ST.zone_events,ST.in_jammer,ST.in_cog=nil,false,false
    ST.nearest_places=nil
    ST.caption=nil
    ST.jam_denied=false
    ST.hitm=S.hitm
    ST.in_mission=S.in_mission and true or false
    ST.landed=S.landed and true or false
    ST.voice_players=S.voice_players
    ST.voice_host_is_local=S.voice_host_is_local
    ST.voice_marks=S.voice_marks
    if S.in_mission and S.landed and not S.ui_open and not S.frozen then
        local sr=rawget(_G,'stingray') or rawget(_G,'s3d')
        local ok,pt=pcall(Places.tick,w,sr,ST)
        if ok then ST.place=pt else Places.pause() end
        local okn,nlist=pcall(Places.nearest,ST.position,3,ST.now)
        if okn and type(nlist)=='table' then ST.nearest_places=nlist end
        if CFG.jammer_alert~=false then
            local okz,zev,in_jam,in_cog=pcall(Places.zones,ST.position,ST.now,sr)
            if okz then
                ST.zone_events=zev
                ST.in_jammer=in_jam and true or false
                ST.in_cog=in_cog and true or false
                S.in_jammer=ST.in_jammer
                S.in_cog=ST.in_cog
            end
        else
            S.in_jammer,S.in_cog=false,false
        end
        local pos=ST.position
        ST.world_anchor_x, ST.world_anchor_y = nil, nil
        -- 2.8.4 (P0 crash fix): HD2Data `player.unit` is an integer ID, NOT a Stingray Unit userdata!
        -- Only query Unit.node/world_pose when `u` is a live userdata with has_node(); otherwise use
        -- safe HD2Data `ST.position` + `S.aim_fwd` right offset so world-anchor follow never crashes.
        if (CFG.follow_mode or 'world') == 'world' and not CFG.reduce_motion and CFG.waist_motion
            and not VEH.active and sr and type(sr.Unit) == 'table' then
            local cam_w, sr_w = M.get_camera()
            if cam_w and sr_w then
                local ok_wa, wx_s, wy_s = pcall(function()
                    local u = ST.avatar_unit
                    local wx, wy, wz
                    if type(u) == 'userdata' and type(sr.Unit.alive) == 'function'
                        and type(sr.Unit.has_node) == 'function' and type(sr.Unit.node) == 'function'
                        and type(sr.Unit.world_pose) == 'function' then
                        local oka, alive = pcall(sr.Unit.alive, u)
                        if oka and alive == true then
                            local bones = { 'backpack', 'spine3', 'spine2', 'torso' }
                            for bi = 1, #bones do
                                local okh, has_b = pcall(sr.Unit.has_node, u, bones[bi])
                                if okh and has_b == true then
                                    local ok_n, ni = pcall(sr.Unit.node, u, bones[bi])
                                    if ok_n and type(ni) == 'number' and ni >= 1 then
                                        local ok_p, pose = pcall(sr.Unit.world_pose, u, ni)
                                        if ok_p and pose ~= nil then
                                            local wp = type(sr.Matrix4x4) == 'table' and type(sr.Matrix4x4.translation) == 'function'
                                                and sr.Matrix4x4.translation(pose) or pose
                                            wx, wy, wz = vec3_xyz(sr, wp)
                                        end
                                        break
                                    end
                                end
                            end
                        end
                    end
                    if not (wx and wy and wz) and pos then
                        wx, wy, wz = tonumber(pos.x), tonumber(pos.y), (tonumber(pos.z) or 0) + 1.25
                    end
                    if not (wx and wy and wz) then return nil end
                    local fwd = S.aim_fwd
                    if type(fwd) == 'table' and tonumber(fwd.x) and tonumber(fwd.y) then
                        local rx, ry = tonumber(fwd.y), -tonumber(fwd.x)
                        local rlen = math.sqrt(rx * rx + ry * ry)
                        if rlen > 1e-4 then
                            wx = wx + (rx / rlen) * 0.48
                            wy = wy + (ry / rlen) * 0.48
                        end
                    end
                    wz = wz + 0.08
                    return M.project_pos(cam_w, sr_w, wx, wy, wz)
                end)
                if ok_wa and wx_s and wy_s then
                    ST.world_anchor_x, ST.world_anchor_y = wx_s, wy_s
                end
            end
        end
        if CFG.immersive and CFG.anchor_assist and not CFG.reduce_motion and CFG.waist_motion
            and pos and S.aim_cam and S.aim_fwd and not ST.aiming and not VEH.active then
            local good,x,y=pcall(enemy_bar_screen,pos.x,pos.y,pos.z)
            if good and x and y then ST.body_x,ST.body_y=x,y end
        end
    else Places.pause() end
    local okjd,jd=pcall(Cue.jam_denied_active,ST.now)
    if okjd then ST.jam_denied=jd and true or false end
    local okcp,cap=pcall(Cue.caption,ST.now)
    if okcp then ST.caption=cap end
    R.hud(ST, R.s)
    if not R.failed then Cue.update(ST) end
    if CFG.debug_swatches and R.swatches then R.swatches() end
    R.finish()

    -- 性能统计仅在打开诊断时计算和写盘。
    if CFG.debug_log then
        local now = S.now or 0
        local dtm = 0
        if S.perf_t then dtm = now - S.perf_t end
        S.perf_t = now
        if dtm > 0 and dtm < 1 then
            S.perf_acc = (S.perf_acc or 0) + dtm
            S.perf_n = (S.perf_n or 0) + 1
            if S.perf_acc >= 5 then
                local avg = S.perf_acc / S.perf_n
                -- 0.14.0：只剩 M3 一条渲染路径，性能探针直接读 RenderM3 的计数
                log(string.format('perf: avg_ms=%.2f fps=%.1f rects=%d texts=%d prims=%d rfail=%d bmp=%d slots=%d',
                    avg * 1000, 1 / avg, R.ri or 0, R.ti or 0, R.pri or 0, R.rfail or 0,
                    R.bi or 0, R.strat_shown or 0))
                R.rfail = 0
                S.perf_acc, S.perf_n = 0, 0
            end
        end
    end
end

-- ============================================================
-- 武器模式（WM）：射击模式 / 弹种 / 归零量程
-- 链路移植自 DS2 Combat HUD 1.0.0（其 WM 段源自 Integrated-HUD 0.8.21，
-- 字段语义与混淆名种子源自 NarrowHUD 2.1.0 by luka189 —— 不得售卖、保留署名、
-- 随附许可全文）。只读：Data Hub 不给射击模式，这里走 stingray.GameSession 反射
-- 读同步字段；绑定必须唯一命中，任何一环不成立就整段不画（宁缺毋滥）。
-- ============================================================
M.WM_SLOT_OF = { primary = 1, secondary = 2, support = 3 }
M.WM_CHECK = { 'options', 'fire_mode', 'rpm', 'selected', 'guide', 'carry', 'owner',
                   'floor', 'rounds', 'slot0', 'slot1', 'chamber', 'heat' }
-- 字段角色：混淆名 + 类型字母 + 字段 id 校验值（Build 26251122 种子）
M.WM_ROLES = {
    options  = { 'ozvglfc', 'x', '31f86165' },
    fire_mode= { 'if5_pz', 'f', '49c250a6' },
    rpm      = { 'v7xdy8', 'q', '4cbcc2a2' },
    selected = { 'x97c5fa', 's', 'a74ef0d5' },
    guide    = { 'vnbwh6a', 'v', 'f8d23bd2' },
    carry    = { 'n5jmvf', 'k', '788b9753' },
    owner    = { 'g5g7b9d', 'n', '3ccffa7f' },
    floor    = { 'dvpupm', 'j', 'c3a3f66c' },
    rounds   = { 'hhrfiqc', 'r', 'd7a5d63e' },
    slot0    = { 'ip47m3', 'a', '04ec5b95' },
    slot1    = { 'agg1dab', 'b', 'e525fa9c' },
    chamber  = { 'q6nx6da', 'c', '4a893e74' },
    heat     = { 'v0zaf3', 'h', 'a5023836' },
}
-- 武器 id → { 除数, 选项 A, 选项 B }
M.WM_OPTIONS = {
    c920c2d3 = { 4, 'GUIDED', 'UNGUIDED' }, fd585726 = { 4, 'GUIDED', 'UNGUIDED' },
    ['7bfb2e06'] = { 4, 'APHET', 'FLAK' }, b2bfd847 = { 4, 'HEAT', 'HE' },
    ['8a3c6fee'] = { 4, 'FLAK', 'CLUSTER' }, ['6b2c3bed'] = { 256, 'DEPLOY', 'DETONATE' },
    ['656d507b'] = { 4, 'BURST', 'ARTILLERY' },
}
-- 枪挂 / 特殊：fire_mode bit3 取另一侧
M.WM_UB = { ['cd0e4b4a'] = { '12MM', 'FLAME' }, ['8fcdd35c'] = { '4MM', '10G' },
                ['3244dc49'] = { '8MM', '40MM HE' } }
M.WM_LABEL = {
    -- 术语按游戏内官方中文（wiki.gg 中文站）对齐：
    --   开火模式 = 自动 / 半自动 / 三连发（磁轨炮是 安全 / 不安全）
    --   机炮 = 穿甲弹 / 高射弹；SG-20 止息 = 飞镖弹 / 眩晕弹
    GUIDED = '制导', UNGUIDED = '无制导', APHET = '穿甲', FLAK = '高射',
    HEAT = '破甲', HE = '高爆', DEPLOY = '投掷', DETONATE = '引爆',
    CLUSTER = '集束', BURST = '三连发', ARTILLERY = '炮击',
    AUTO = '自动', SEMI = '半自动', VOLLEY = '齐射', TOTAL = '全弹',
    FLECHETTE = '飞镖', STUN = '眩晕', SAFE = '安全', UNSAFE = '不安全',
    LASER = '激光', ['NO LASER'] = '无激光', ['12MM'] = '12毫米', FLAME = '火焰',
    ['4MM'] = '4毫米', ['10G'] = '10号', ['40MM HE'] = '40毫米高爆',
}
M.WM_FM_LABEL = { [1] = 'AUTO', [2] = 'SEMI', [3] = 'BURST' }
M.WM_ZERO_LABEL = { [0] = '50M', [1] = '100M', [2] = '200M' }
-- 只有多模式武器才解读 fire_mode 原始枚举（固定模式武器也有默认值）
M.WM_FM_VALUES = {
    ['11d8c98b'] = '1,2,3', ['1962a5a9'] = '1,2', ['26acc614'] = '5,6',
    ['30b55bbc'] = '1,2,3', ['3244dc49'] = '1,2,3', ['3bf357e5'] = '1,2',
    ['3e51c09b'] = '1,2', ['3f87a7e8'] = '2,4', ['437d9eed'] = '2,4',
    ['5590232e'] = '1,2,3', ['56e55184'] = '1,2', ['5f3517bf'] = '1,2,3',
    ['6876b30a'] = '1,2', ['69971ef9'] = '1,2,3', ['7bfb2e06'] = '1,2',
    ['82a8d3c2'] = '2,3', ['8583e435'] = '1,2,3', ['8c0aee6e'] = '1,2',
    ['8fcdd35c'] = '1,3', ['967a3fed'] = '1,2', ['96c8cffd'] = '1,2,3',
    ['a41ddfcd'] = '1,2', ['b30f446f'] = '2,3', ['e1f10066'] = '1,2',
    ['e42d5902'] = '1,2,3', ['fbc7f2e1'] = '1,2,3', ['fe760204'] = '1,2',
}
-- 静态确认有归零档的枪（其它枪的 options 位有原始默认值，不能一概当量程）
M.WM_ZERO_CAPABLE = { ['15ae0889'] = true, ['30294946'] = true,
                          ['a4eff4fa'] = true, ['b697955d'] = true }
-- 槽位（1=primary 2=secondary 3=support）
M.WM_SLOTS = {
    ['0fe87029'] = 2, ['104184f7'] = 1, ['15ae0889'] = 1, ['15f1a9f0'] = 3,
    ['17783758'] = 3, ['17b02218'] = 1, ['193ffddf'] = 1, ['1d3b01d7'] = 2,
    ['26acc614'] = 3, ['2ac9b588'] = 2, ['2df95dfe'] = 3, ['30294946'] = 1,
    ['303d2220'] = 1, ['314a1bf5'] = 3, ['3244dc49'] = 1, ['3622f8dc'] = 1,
    ['362577f7'] = 2, ['366d3622'] = 3, ['36fcbd00'] = 2, ['3b60cae4'] = 2,
    ['3d538455'] = 3, ['3e51c09b'] = 2, ['437d9eed'] = 2, ['4e87d68d'] = 2,
    ['603f3825'] = 3, ['656d507b'] = 3, ['6b2c3bed'] = 3, ['6b47e064'] = 3,
    ['6cc38f79'] = 1, ['6ec2a850'] = 3, ['7bfb2e06'] = 3, ['83d1036e'] = 3,
    ['8a3c6fee'] = 3, ['8c0aee6e'] = 3, ['8fcdd35c'] = 1, ['960653cb'] = 1,
    ['9c06f074'] = 1, ['a4eff4fa'] = 3, ['aca565f4'] = 1, ['b2bfd847'] = 3,
    ['bd5f17dd'] = 1, ['c0ff5282'] = 3, ['c7dfd9eb'] = 2, ['c920c2d3'] = 2,
    ['cd0e4b4a'] = 1, ['cfaa9ddc'] = 1, ['d100e0c8'] = 3, ['d724a2f9'] = 3,
    ['e1f10066'] = 3, ['eb38d34e'] = 1, ['f2c595ea'] = 3, ['f94a73b3'] = 2,
    ['fd585726'] = 2, ['feae4480'] = 2,
}
-- 候选武器类型：id → { 混淆短名, 字段字母串[, 白名单] }
M.WM_TYPES = {
    ['0fe87029'] = { 'baj_bt', 'cflmnrtuxy' },
    ['104184f7'] = { 'xtkwjc', 'cfklmnrtuxy' },
    ['15ae0889'] = { 'zoaemkb', 'cfklmnqrtuxy' },
    ['15f1a9f0'] = { 'hsiotza', 'fjklntuxy' },
    ['17783758'] = { 'h9cayib', 'fghjkmnoqtuxy' },
    ['17b02218'] = { 'pyo51wa', 'abcfklnpqstuxy' },
    ['193ffddf'] = { 'fhqmg0a', 'abcfklnpqstuxy' },
    ['1d3b01d7'] = { 'vygkbwa', 'cflmnqrtuxy' },
    ['26acc614'] = { 'bhy750', 'cfjklmnqrtuxy' },
    ['2ac9b588'] = { 'zjqdu0', 'abcfklnpqstuxy' },
    ['2df95dfe'] = { 'jq39fx', 'cfjklmnqrtuxy' },
    ['30294946'] = { 'h2zhqia', 'cfklmnqrtuxy' },
    ['303d2220'] = { 'cltj79b', 'cfklmnqrtuxy' },
    ['314a1bf5'] = { 'hg8xdoa', 'cfjklmnqrtuxy' },
    ['3244dc49'] = { 'na3ik9', 'cfjklmnqrtuxy' },
    ['3622f8dc'] = { 'khs7fa', 'fghklmnoqtuxy' },
    ['362577f7'] = { 'vqjgpra', 'abcflnpqstuxy' },
    ['366d3622'] = { 'q3otzqb', 'fghjkmnoqtuxy' },
    ['36fcbd00'] = { 'rl1ken', 'cflmnqrtuxy' },
    ['3b60cae4'] = { 'o_fyw1b', 'abcflnpqstuxy' },
    ['3d538455'] = { 'nu2o21a', 'cfjkmnqrtuvwxyz' },
    ['3e51c09b'] = { 'j8kw9_', 'cflmnqrtuxy' },
    ['437d9eed'] = { 'cf635_f', 'abcflnpqstuxy' },
    ['4e87d68d'] = { 'dtkk1fb', 'fghlmnoqtuxy' },
    ['603f3825'] = { 'xwyv6va', 'cfkmnqrtxy' },
    ['656d507b'] = { 'v_6isba', 'cfjklmnqrtuwxyz' },
    ['6b2c3bed'] = { 'kbv6zx', 'abcfjklnpstuxy' },
    ['6b47e064'] = { 'yl2gysa', 'fjklnqtuxy' },
    ['6cc38f79'] = { 'kur75r', 'cfklmnqrtuxy' },
    ['6ec2a850'] = { 'lh9psp', 'cfjkmnqrtuxy' },
    ['7bfb2e06'] = { 'wg3mv1a', 'abcfjklnpqstuxy', 1 },
    ['83d1036e'] = { 't2a5_nb', 'cfjklmnqrtuwxyz' },
    ['8a3c6fee'] = { 'atz1va', 'cfjklmnqrtuxy' },
    ['8c0aee6e'] = { 'pcdv3w', 'cfjklmnqrtuxy' },
    ['8fcdd35c'] = { 'vqgjhhc', 'cfklmnqrtuxy' },
    ['960653cb'] = { 'kzxaipa', 'fghklmnoqtuxy' },
    ['9c06f074'] = { 'ub3mcka', 'abcfklnpqstuxy', 1 },
    ['a4eff4fa'] = { 'gqvwvd', 'cfjklmnqrtuxy' },
    ['aca565f4'] = { 'n4vziwa', 'abcfklnpqstuxy' },
    ['b2bfd847'] = { 'mxfr0g', 'cfjklmnqrtuxy' },
    ['bd5f17dd'] = { 'k04_p7e', 'abcfklnpqstuxy' },
    ['c0ff5282'] = { 'xbn9pc', 'cfjkmnqrtuxy' },
    ['c7dfd9eb'] = { 'vdvv_d', 'cfklmnqrtuxy' },
    ['c920c2d3'] = { 'v7fgk0b', 'cfklmnqrtuwxyz' },
    ['cd0e4b4a'] = { 'ptqxg5', 'cfklmnqrtuxy' },
    ['cfaa9ddc'] = { 'mbahpjb', 'cfklmnqrtuxy' },
    ['d100e0c8'] = { 'rdl422a', 'fghjklmnotuxy' },
    ['d724a2f9'] = { 'v9tes', 'cfjkmnqrtuxy' },
    ['e1f10066'] = { 'x4eez5', 'abcfjklnpqstuxy' },
    ['eb38d34e'] = { 'zshdarb', 'cfklmnqrtuxy' },
    ['f2c595ea'] = { 'so5lnk', 'cfjklmnrtuxy' },
    ['f94a73b3'] = { 'iw3a4hj', 'cflmnqrtuxy' },
    ['fd585726'] = { 'e5j54r', 'cfklmnqrtuwxyz' },
    ['feae4480'] = { 'jnqcrdc', 'fghlmnotuxy' },
}
-- 按槽位分组的绑定候选（带 r=弹数 / h=热量 角色，或白名单弹仓型）

-- 补登的 20 把手持武器（槽位未知 → 三个槽位都垫在本槽候选之后）
M.WM_EXTRA = {
    ['1220e497'] = { 'fy1w9ra', 'cflmnqrtuxy' },
    ['2166c7a1'] = { 'yqgkp5b', 'cflmnrtuxy' },
    ['2ddd091d'] = { 'tnc2nwa', 'cfjklmnrtuxy' },
    ['42a6b5ba'] = { 't24vbr', 'fghklmnotuxy' },
    ['4e64c4dc'] = { 'cioda4', 'cfmnqruxy' },
    ['521229d8'] = { 'o6pa72', 'cfjklmnqrtuxy' },
    ['5590232e'] = { 'a1nulw', 'cfklmnqrtuxy' },
    ['56e55184'] = { 'l6t3hub', 'cflmnqrtuxy' },
    ['61e573c5'] = { 'xq431j', 'cflmnqrtuxy' },
    ['7dce85e3'] = { 'mfjhk7', 'fghklmnotuxy' },
    ['82a8d3c2'] = { 'en4ydjb', 'cfklmnqrtuxy' },
    ['9e18f0cf'] = { 'znvy6p', 'cfjklmnqrtuxy' },
    ['9f16a5a2'] = { 'ia44ole', 'cfklmnqrtuxy' },
    ['ab38cade'] = { 'bhd28qa', 'cfklmnqrtuxy' },
    ['b3246bb7'] = { 'sv_6kpa', 'fjklnqtuxy' },
    ['ba161726'] = { 'w6vav9', 'cfklmnqrtuxy' },
    ['c4235b66'] = { 'nqeyoda', 'cfklmnqrtuxy' },
    ['d496b132'] = { 'tt8fmz', 'fghklmnoqtuxy' },
    ['e645b6ee'] = { 'htx7gy', 'cfjklmnqrtuxy' },
    ['f18d75e5'] = { 'utnls5a', 'abcfklnpqstuxy' },
}

-- [1.0.71/1.0.72] 只认「有特殊弹种 / 特殊射击方式」的那几把（AC-8 机炮这类）。
-- 普通枪的射击方式固定，卡片本来也没东西可显示，却要陪着一起试型：
-- 每槽候选 33/30/39 把，配 64 次预算 → 一轮永远扫不完，日志里就只有一行 classifying。
-- 1.0.72 按用户要求进一步收窄：**自动/半自动/单发这类普通射击方式不显示**，
-- 所以 WM_FM_VALUES 那 27 条（基本都是 AUTO/SEMI/BURST 开关）整张表不再参与；
-- 只留：特殊弹种（穿甲/高射、破甲/高爆、高射/集束、布设/引爆）、
-- 主武器下挂（12毫米/火焰、4毫米/10号、8毫米/40毫米高爆）、
-- 特殊模式（齐射/全弹、安全/不安全、激光/无激光）、以及有归零档的枪。
M.WM_BY_SLOT = { {}, {}, {} }
-- [1.0.75] 弹容表（数字来自 wiki 武器页的 capacity，并用实机日志核对过：AC-8 弹容 10、P-92 13、P-33 1）。
-- 用途：手上武器的弹容 Hub 直接给，拿它先把候选压到 1~4 把，再逐个对象试型 —— 试型次数直接降一个数量级。
M.WM_CAP = {
    ['7bfb2e06'] = 10,   -- AC-8 机炮
    ['26acc614'] = 1,    -- RS-422 磁轨炮
    ['8a3c6fee'] = 1,    -- RL-77 空爆火箭
    ['b2bfd847'] = 1,    -- GR-8 无后坐力
    ['656d507b'] = 7,    -- StA-X3 W.A.S.P.
    ['6b2c3bed'] = 1,    -- B/MD C4 背包（引爆器弹容 1）
    ['3244dc49'] = 40,   -- AR/GL-21 幺二
    ['8fcdd35c'] = 45,   -- AR-11 Arbitrator（4mm）
    ['cd0e4b4a'] = 45,   -- SMG/FLAM-34 Stoker（12mm）
    ['cfaa9ddc'] = 49,   -- VG-70 Variable
    ['c920c2d3'] = 13,   -- P-92 Warrant
    ['fd585726'] = 1,    -- P-33 导弹手枪
}
M.WM_SPECIAL = {}
do
    for _, tbl in ipairs({ M.WM_OPTIONS, M.WM_UB, M.WM_ZERO_CAPABLE }) do
        for id in pairs(tbl) do M.WM_SPECIAL[id] = true end
    end
    -- 齐射/全弹（cfaa9ddc）、安全/不安全（26acc614）、激光/无激光（3d538455）不走上面三张表
    for _, id in ipairs({ 'cfaa9ddc', '26acc614', '3d538455' }) do M.WM_SPECIAL[id] = true end
end
do
    for tid, row in pairs(M.WM_TYPES) do
        local slot = M.WM_SLOTS[tid]
        -- 特殊武器不要求角色里带 r/h：它们多数靠「手持实体直连试型」绑定（如 C4 背包只有布设/引爆）
        if M.WM_SPECIAL[tid] and slot and M.WM_BY_SLOT[slot] then
            local lst = M.WM_BY_SLOT[slot]
            lst[#lst + 1] = { id = tid, name = row[1], roles = row[2] }
        end
    end
    for tid, row in pairs(M.WM_EXTRA) do
        if M.WM_SPECIAL[tid] then
            for slot2 = 1, 3 do
                local lst = M.WM_BY_SLOT[slot2]
                lst[#lst + 1] = { id = tid, name = row[1], roles = row[2] }
            end
        end
    end
end

M.WM = { state = 'off', out = nil, bound = nil, last_id = nil, last_result = nil,
             next_read = 0, direct_next = 0, verified = {}, session = nil,
             log_at = 0, last_log = nil, slot_last = nil, settle = 0,
             objects = {}, ids = {}, refresh = 0, hub_id = nil, diag_at = 0 }

function M.wm_call(f, ...)
    if type(f) ~= 'function' then return nil end
    local ok, a = pcall(f, ...)
    if ok then return a end
end

function M.wm_finite(v)
    return type(v) == 'number' and v == v and math.abs(v) < 1e9
end

function M.wm_norm(v)
    if type(v) == 'number' then v = string.format('%x', v) end
    if type(v) ~= 'string' then return nil end
    return (v:lower():gsub('^0x', ''):gsub('^0+', ''))
end

function M.wm_peer(v)
    if type(v) ~= 'string' then return nil end
    return (v:lower():gsub('^0+', ''))
end

M.WMG, M.WMN = nil, nil
function M.wm_env()
    if not M.WMG then
        local sr = rawget(_G, 'stingray')
        if type(sr) == 'table' and type(sr.GameSession) == 'table'
           and type(sr.Network) == 'table' then
            M.WMG, M.WMN = sr.GameSession, sr.Network
        end
    end
    return M.WMG
end

-- 状态只在变化时打一行（诊断用；稳定后不影响帧）
function M.wm_log(msg)
    if M.WM.last_log == msg then return end
    M.WM.last_log = msg
    log('wm: ' .. msg)
end

function M.wm_reset()
    M.WM.bound = nil
    M.WM.last_result = nil
    M.WM.out = nil
    M.WM.session = nil
    M.WM.direct_next = 0
    M.WM.state = 'off'
end

function M.wm_has(t, role)
    local row = M.WM_ROLES[role]
    return row ~= nil and string.find(t.roles, row[2], 1, true) ~= nil
end

function M.wm_field(s, id, t, role)
    local row = M.WM_ROLES[role]
    if row and string.find(t.roles, row[2], 1, true)
       and M.wm_call(M.WMG.game_object_exists, s, id) == true then
        return M.wm_call(M.WMG.game_object_field, s, id, row[1])
    end
end

-- 种子校验：类型声明的字段 id 集合应覆盖种子标出的角色（结果按类型名缓存）
function M.wm_valid(t)
    local v = M.WM.verified[t.name]
    if v ~= nil then return v end
    local info = M.wm_call(M.WMN.object_info, t.name)
    if type(info) ~= 'table' or type(info.fields) ~= 'table' then
        M.WM.verified[t.name] = false
        return false
    end
    local found = {}
    for _, r in pairs(info.fields) do
        local fid = type(r) == 'table' and M.wm_norm(r.id)
        if fid then found[fid] = true end
    end
    local good = true
    for _, role in ipairs(M.WM_CHECK) do
        if M.wm_has(t, role) and not found[M.wm_norm(M.WM_ROLES[role][3])] then
            good = false
            break
        end
    end
    M.WM.verified[t.name] = good
    if not good then M.wm_log('seed mismatch ' .. t.name) end
    return good
end

-- 绑定：先按 Hub 的 held.entity 直接试型；不中再枚举本机 owned 对象逐个试型
-- （移植 DS2 Combat HUD 的完整 wm_resolve：三闸 carry/owner/floor + 弹量对账，唯一命中才认）
function M.wm_resolve(s, entity, now, w)
    -- [1.0.73] 同 wm_update：held_item + 类别 3（支援武器）时按支援槽处理（C4 引爆器就属于这种）
    local slot = M.WM_SLOT_OF[w.slot] or ((tonumber(w.category) == 3) and 3 or nil)
    if not slot or w.entity ~= entity then
        M.wm_log('no hub slot')
        return nil
    end
    if M.WM.hub_id ~= entity then
        M.WM.hub_id = entity
        M.WM.refresh = 0
        M.WM.bound = nil
        M.WM.direct_next = 0
    end
    -- [1.0.75] 用弹容先把候选压一遍：命中就用短表，短表为空再退回全表。
    local cand_slot = M.WM_BY_SLOT[slot]
    do
        local wcap = tonumber(w.capacity)
        if wcap then
            local sel = nil
            for i = 1, #cand_slot do
                if M.WM_CAP[cand_slot[i].id] == wcap then
                    sel = sel or {}
                    sel[#sel + 1] = cand_slot[i]
                end
            end
            if sel then cand_slot = sel end
        end
    end
    local local_peer = M.wm_call(M.WMN.peer_id)
    if not M.wm_peer(local_peer) then return nil end
    if w.peer ~= nil and M.wm_peer(w.peer) ~= M.wm_peer(local_peer) then return nil end

    -- ① 直接对 Hub 实体试型
    local b0 = M.WM.bound
    if b0 and b0.direct and b0.id == entity
       and M.wm_call(M.WMG.game_object_exists, s, entity) == true
       and M.wm_call(M.WMG.game_object_is_type, s, entity, b0.t.name) == true then
        return entity, b0.t
    end
    if now >= (M.WM.direct_next or 0) then
        M.WM.direct_next = now + 0.5
        if M.wm_call(M.WMG.game_object_exists, s, entity) == true then
            local direct_t, multiple = nil, false
            local cand = cand_slot
            for i = 1, #cand do
                local t = cand[i]
                if M.wm_call(M.WMG.game_object_is_type, s, entity, t.name) == true then
                    if direct_t then multiple = true break end
                    direct_t = t
                end
            end
            if direct_t and not multiple and M.wm_valid(direct_t) then
                M.WM.objects[entity] = { t = direct_t, tried = {} }
                M.WM.bound = { id = entity, t = direct_t, miss = 0, direct = true }
                M.wm_log('bound by hub entity ' .. tostring(entity))
                return entity, direct_t
            end
        end
    end

    -- ② 枚举本机 owned 对象（0.5s 一次）
    if now >= M.WM.refresh then
        M.WM.refresh = now + 2.0   -- 1.0.60：0.5→2.0 秒，减少建表+排序造成的 GC 抖动
        local owned = M.wm_call(M.WMG.objects_owned_by, s, local_peer)
        if type(owned) ~= 'table' then
            M.WM.ids = {}
            M.WM.bound = nil
            M.wm_log('wait local objects')
            return nil
        end
        local next_ids, seen = {}, {}
        for _, id in pairs(owned) do
            if M.wm_finite(id) and id >= 0 and id < 32767 and id == math.floor(id) and not seen[id] then
                seen[id] = true
                next_ids[#next_ids + 1] = id
                if #next_ids > 1024 then M.wm_log('local object limit') return nil end
            end
        end
        for id in pairs(M.WM.objects) do if not seen[id] then M.WM.objects[id] = nil end end
        -- [1.0.72] 手持武器的对象编号通常挨着 Hub 给的手持实体编号。
        -- 换枪/换图后按"离手持实体由近到远"排，前几次试型就能命中，
        -- 不用把本机名下几百个对象从头扫到尾（实测一局 600 多个）。
        table.sort(next_ids, function(x, y)
            local dx, dy = math.abs(x - entity), math.abs(y - entity)
            if dx ~= dy then return dx < dy end
            return x > y
        end)
        M.WM.ids = next_ids
    end

    -- ③ 旧绑定快路：还活着就沿用，连续 16 次 miss 才放弃
    local b = M.WM.bound
    if b and M.WM.objects[b.id] and M.wm_call(M.WMG.game_object_exists, s, b.id) == true
       and M.wm_call(M.WMG.game_object_is_type, s, b.id, b.t.name) == true then
        local carry = M.wm_field(s, b.id, b.t, 'carry')
        local owner = M.wm_field(s, b.id, b.t, 'owner')
        local floor = M.wm_field(s, b.id, b.t, 'floor')
        if M.wm_finite(carry) and carry % 4 == 0 and M.wm_peer(owner) == M.wm_peer(local_peer)
           and (not M.wm_finite(floor) or floor == 32767) then
            b.miss = 0
            return b.id, b.t
        end
    end
    if b and M.WM.objects[b.id] then
        b.miss = (b.miss or 0) + 1
        if b.miss < 16 then M.WM.bound = b end
    else
        M.WM.bound = nil
    end

    -- ④ 逐个 owned 对象试型 + 三闸 + 弹量对账
    local prev_bound = M.WM.bound
    -- [1.0.75] 预算 64→128：实测本机名下 300~670 个对象，64 次一轮根本走不完；
    -- 而且走不完时旧代码直接 return，**永远轮不到判断结果**，卡片自然一直不出。
    local budget, pending, matches = 128, false, {}
    for _, id in ipairs(M.WM.ids) do
        if M.wm_call(M.WMG.game_object_exists, s, id) == true then
            local o = M.WM.objects[id] or { tried = {} }
            M.WM.objects[id] = o
            if o.t and M.wm_call(M.WMG.game_object_is_type, s, id, o.t.name) ~= true then
                o.t = nil
                o.tried = {}
            end
            if not o.t then
                local cand = cand_slot
                for i = 1, #cand do
                    local t = cand[i]
                    if not o.tried[t.name] then
                        if budget <= 0 then pending = true break end
                        budget = budget - 1
                        o.tried[t.name] = true
                        if M.wm_call(M.WMG.game_object_is_type, s, id, t.name) == true then
                            o.t = t
                            break
                        end
                    end
                end
            end
            local t = o.t
            if t and M.wm_valid(t) then
                local carry = M.wm_field(s, id, t, 'carry')
                local owner = M.wm_field(s, id, t, 'owner')
                local floor = M.wm_field(s, id, t, 'floor')
                if M.wm_finite(carry) and carry % 4 == 0 and M.wm_peer(owner) == M.wm_peer(local_peer)
                   and (not M.wm_finite(floor) or floor == 32767) then
                    local same = false
                    if w.ammo_type == 'heat' and M.wm_has(t, 'heat') then
                        local h = M.wm_field(s, id, t, 'heat')
                        local hv = type(w.heat) == 'table' and w.heat.value
                        same = M.wm_finite(h) and M.wm_finite(hv) and math.abs(h - hv) <= 16
                    elseif w.ammo_type ~= 'heat' and not M.wm_has(t, 'heat') and M.wm_finite(w.rounds) then
                        local n = M.wm_field(s, id, t, 'rounds')
                        if not M.wm_finite(n) then
                            local sel = M.wm_field(s, id, t, 'selected')
                            n = M.wm_field(s, id, t, sel == 1 and 'slot1' or 'slot0')
                        end
                        if not M.wm_finite(n) then n = M.wm_field(s, id, t, 'slot0') end
                        if not M.wm_finite(n) then
                            local a2, b2 = M.wm_field(s, id, t, 'slot0'), M.wm_field(s, id, t, 'slot1')
                            if M.wm_finite(a2) and M.wm_finite(b2) then n = a2 + b2 end
                        end
                        if not M.wm_finite(n) then n = M.wm_field(s, id, t, 'slot1') end
                        if M.wm_finite(n) then
                            if M.wm_field(s, id, t, 'chamber') == false then n = n + 1 end
                            same = (n == w.rounds)
                        end
                    elseif w.slot == 'support' and w.ammo_type == nil and not M.wm_has(t, 'heat') then
                        same = true
                    end
                    if same then matches[#matches + 1] = { id = id, t = t } end
                end
            end
        else
            M.WM.objects[id] = nil
        end
    end

    -- [1.0.75] 关键修正：预算用光**不再无条件放弃**。
    -- 只要已经找到唯一命中，就直接认下来（否则 600+ 对象时永远 pending，卡片永远不出）。
    if pending and #matches ~= 1 then M.wm_log('classifying') return nil end
    if pending and #matches == 1 then
        M.WM.bound = matches[1]
        M.wm_log('bound* ' .. tostring(matches[1].t.id))
        return matches[1].id, matches[1].t
    end
    if #matches == 0 then
        if now - (M.WM.diag_at or -99) > 10 then
            M.WM.diag_at = now
            M.wm_log('no match slot=' .. tostring(w.slot) .. ' rounds=' .. tostring(w.rounds)
                     .. ' cap=' .. tostring(w.capacity)
                     .. ' ids=' .. tostring(#M.WM.ids) .. ' cand=' .. tostring(#cand_slot))
        end
    elseif #matches > 1 then
        M.wm_log('ambiguous ' .. tostring(#matches))
    end
    if #matches ~= 1 then
        if prev_bound then
            M.WM.bound = prev_bound
            return prev_bound.id, prev_bound.t
        end
        return nil
    end
    if prev_bound and prev_bound.id == matches[1].id then matches[1].miss = 0 end
    M.WM.bound = matches[1]
    M.wm_log('bound ' .. tostring(matches[1].t.id))
    return matches[1].id, matches[1].t
end

-- 解码：按武器能力表解读同步字段；不存在/无效的段留 nil（不画）
function M.wm_decode(s, id, t)
    local options = M.wm_field(s, id, t, 'options')
    local fm = M.wm_field(s, id, t, 'fire_mode')
    local selected = M.wm_field(s, id, t, 'selected')
    local guide = M.wm_field(s, id, t, 'guide')
    local out = {}
    local names = M.WM_OPTIONS[t.id]
    if names and M.wm_finite(options) then
        out.ammo = names[math.floor(options / names[1]) % 4 + 2]
    end
    if t.id == '9c06f074' and M.wm_finite(selected) then
        out.ammo = ({ [0] = 'FLECHETTE', [1] = 'STUN' })[selected]
    end
    local main = M.wm_finite(fm) and math.floor(fm / 8) % 2 == 0
    if M.WM_UB[t.id] then
        out.ammo = M.WM_UB[t.id][(M.wm_finite(fm) and not main) and 2 or 1]
    end
    if main and M.wm_finite(fm) then
        local v = fm % 8
        if t.id == 'cfaa9ddc' then
            out.mode = ({ [1] = 'AUTO', [4] = 'VOLLEY', [7] = 'TOTAL' })[v]
        elseif t.id == '26acc614' then
            out.mode = ({ [5] = 'SAFE', [6] = 'UNSAFE' })[v]
        else
            local modes = M.WM_FM_VALUES[t.id]
            if modes and string.find(',' .. modes .. ',', ',' .. tostring(v) .. ',', 1, true) then
                out.mode = M.WM_FM_LABEL[v] or (v == 4 and 'VOLLEY' or nil)
            end
        end
    end
    if not out.mode and (guide == true or guide == false) then
        out.mode = guide and 'LASER' or 'NO LASER'
    end
    if M.wm_finite(options) then
        local z = math.floor(options / 16) % 4
        if z <= 2 and M.WM_ZERO_CAPABLE[t.id] then out.zero = M.WM_ZERO_LABEL[z] end
    end
    return out
end

-- 每帧入口（tick 里 pcall 调用）：0.1s 节流，读不到就保持上一份结果，换场清零
function M.wm_update(now)
    local p = S.player
    local w = type(p) == 'table' and p.weapon or nil
    if type(w) ~= 'table' or type(w.entity) ~= 'number' then
        if M.WM.state ~= 'off' then
            M.wm_reset()
            S.wm_text, S.wm_zero = nil, nil
            S.wm_mode, S.wm_ammo = nil, nil
        end
        return
    end
    if CFG.wm_card == false then
        if S.wm_mode or S.wm_ammo or S.wm_zero then
            S.wm_text, S.wm_mode, S.wm_ammo, S.wm_zero = nil, nil, nil, nil
        end
        return
    end
    -- 1.0.61：换图 / 换队长（主机迁移）后 3 秒内不做任何引擎直读。
    -- 迁移时旧 session / 旧世界对象正在销毁，此时 game_object_exists / objects_owned_by
    -- 这类原生调用踩到半销毁对象会直接崩（pcall 拦不住原生 AV）。
    -- 2.8.10 (A-7 fix): Never touch Network/GameSession outside mission, while UI open,
    -- or when live main_world() differs from S.hud_world or is still settling (<3s).
    if not (S.in_mission == true and S.landed == true and not S.ui_open) then
        M.wm_reset()
        S.wm_text, S.wm_mode, S.wm_ammo, S.wm_zero = nil, nil, nil, nil
        return
    end
    do
        local sr_wm = rawget(_G, 'stingray') or rawget(_G, 's3d')
        local w_now = nil
        if sr_wm and type(sr_wm.Application) == 'table' and type(sr_wm.Application.main_world) == 'function' then
            local okw, wv = pcall(sr_wm.Application.main_world)
            if okw then w_now = wv end
        end
        if not w_now or w_now ~= S.hud_world then
            M.wm_reset()
            S.wm_text, S.wm_mode, S.wm_ammo, S.wm_zero = nil, nil, nil, nil
            return
        end
    end
    local wt = S.hud_world_t
    if wt ~= nil and (S.now - wt) < 3.0 then
        if S.wm_mode or S.wm_ammo or S.wm_zero then
            S.wm_text, S.wm_mode, S.wm_ammo, S.wm_zero = nil, nil, nil, nil
        end
        M.WM.bound = nil
        M.WM.last_result = nil
        M.WM.session = nil
        M.WM.next_read = S.now + 1.0
        return
    end
    -- [1.0.73] C4 这类"背包 + 手持引爆器"的装备，手持那件可能被 Hub 报成 held_item（不在三个槽位里）。
    -- 用类别兜一下：类别 3 = 支援武器，那就按支援槽处理；别的类别不动，避免拿手雷乱扫。
    local slot = M.WM_SLOT_OF[w.slot] or ((tonumber(w.category) == 3) and 3 or nil)
    if not slot then
        S.wm_text, S.wm_zero = nil, nil
            S.wm_mode, S.wm_ammo = nil, nil
        return
    end
    -- [1.0.76] 换枪 / 换槽位后先安静 0.4 秒再认。
    -- 实机（21:39:06）换枪那几帧，Hub 给的还是上一把枪的快照：先 `bound fd585726`，
    -- 紧接着 `slot mismatch want=3 got=2` —— 卡片会闪一下上一把枪的内容。
    -- 等 Hub 的快照稳定下来再试型，闪卡和"串枪"一起消掉。
    if w.entity ~= M.WM.last_id or slot ~= M.WM.slot_last then
        M.WM.last_id, M.WM.slot_last = w.entity, slot
        M.WM.settle = now + 0.4
        M.WM.next_read = 0
        M.WM.bound = nil
        M.WM.last_result = nil
        M.WM.out = nil
        S.wm_text, S.wm_zero = nil, nil
            S.wm_mode, S.wm_ammo = nil, nil
    end
    if now < (M.WM.settle or 0) then
        M.WM.out = M.WM.last_result
        return
    end
    if now < M.WM.next_read then
        M.WM.out = M.WM.last_result
        return
    end
    M.WM.next_read = now + 0.1
    if not M.wm_env() then
        M.wm_log('no stingray')
        return
    end
    local s = M.wm_call(M.WMN.game_session)
    if not s or M.wm_call(M.WMG.in_session, s) ~= true then
        if M.WM.session ~= nil then M.wm_reset() end
        return
    end
    if s ~= M.WM.session then
        M.wm_reset()
        M.WM.session = s
    end
    local me = p
    if me.peer ~= nil then
        local lp = M.wm_peer(M.wm_call(M.WMN.peer_id))
        if not lp or M.wm_peer(me.peer) ~= lp then return end
    end
    local id, t = M.wm_resolve(s, w.entity, now, w)
    if not id or not t then
        -- 1.0.60：没认出来就退避 1.2 秒（原来每 0.1 秒全量再试，未收录武器会一直空转）
        M.WM.next_read = now + 1.2
        M.WM.out = M.WM.last_result
        return
    end
    -- 1.0.55：认出来的枪必须和当前手持槽位一致，否则丢掉绑定（防「拿主武器时冒出机炮的卡」）
    local tslot = M.WM_SLOTS[t.id]
    if tslot and tslot ~= slot then
        if M.WM.slot_bad ~= t.id then
            M.WM.slot_bad = t.id
            log('wm: slot mismatch ' .. tostring(t.id) .. ' want=' .. tostring(slot) .. ' got=' .. tostring(tslot))
        end
        M.WM.bound = nil
        M.WM.last_result = nil
        M.WM.out = nil
        S.wm_text, S.wm_mode, S.wm_ammo, S.wm_zero = nil, nil, nil, nil
        return
    end
    local dec = M.wm_decode(s, id, t)
    M.WM.last_result = dec or {}
    M.WM.out = M.WM.last_result
    local tag = tostring(t.id) .. '|' .. tostring(dec and dec.mode) .. '|'
             .. tostring(dec and dec.ammo) .. '|' .. tostring(dec and dec.zero)
    if M.WM.dec_tag ~= tag then
        M.WM.dec_tag = tag
        log('wm: decode ' .. tag)
    end
    local parts = {}
    local use_en = (CFG.ui_lang == 'en')
    if dec.mode then parts[#parts + 1] = use_en and dec.mode or (M.WM_LABEL[dec.mode] or dec.mode) end
    if dec.ammo then parts[#parts + 1] = use_en and dec.ammo or (M.WM_LABEL[dec.ammo] or dec.ammo) end
    S.wm_text = (#parts > 0) and table.concat(parts, ' ') or nil
    S.wm_mode = dec.mode and (use_en and dec.mode or (M.WM_LABEL[dec.mode] or dec.mode)) or nil
    S.wm_ammo = dec.ammo and (use_en and dec.ammo or (M.WM_LABEL[dec.ammo] or dec.ammo)) or nil
    S.wm_zero = dec.zero
end

-- ============================================================
-- 每帧循环
-- ============================================================
local function tick(dt)
    if not S.enabled then return end

    dt = tonumber(dt)
    if not dt or dt <= 0 or dt > 0.5 then dt = 1 / 60 end
    S.now = S.now + dt

    -- 2.8.10 (P0 Mission Gate + A-4): Sample mission() up front (2Hz in ship, 10Hz in mission).
    -- Outside mission: freeze all audio/camera/enemy/aim/player/wm/window/draw/GC work.
    local d0 = rawget(_G, 'HD2Data')
    if S.mission_t_check == nil or S.now >= S.mission_t_check then
        S.mission_t_check = S.now + ((S.in_mission == true) and 0.1 or 0.5)
        if type(d0) == 'table' and type(d0.mission) == 'function' then
            local okm, mg = pcall(d0.mission)
            if okm and type(mg) == 'table' then
                S.mission_fail_n = 0
                local inside = (mg.in_mission == true)
                S.m_now = tonumber(mg.now)
                if inside ~= S.in_mission then
                    local was_in = (S.in_mission == true)
                    S.landed, S.settle, S.mission_t, S.lastpos = false, 0, 0, nil
                    M.reset_mission_state(was_in)
                    M._clear_cam_cache()
                    if not inside then
                        S.squad_strats, S.squad_strat_ready, S.squad_tab_seen = nil, nil, nil
                        S.backpacks, S.backpacks_at = nil, nil
                    else
                        S.next_refresh = 0
                    end
                    S.in_mission = inside
                end
            else
                S.mission_fail_n = (S.mission_fail_n or 0) + 1
                if S.mission_fail_n >= 30 and S.in_mission == true then
                    S.in_mission, S.landed = false, false
                    S.settle, S.mission_t, S.lastpos = 0, 0, nil
                    M.reset_mission_state(true)
                    M._clear_cam_cache()
                end
            end
        else
            S.mission_fail_n = (S.mission_fail_n or 0) + 1
            if S.mission_fail_n >= 30 and S.in_mission == true then
                S.in_mission, S.landed = false, false
                M.reset_mission_state(true)
                M._clear_cam_cache()
            end
        end
    end
    if S.in_mission ~= true then
        if type(Cue.set_mission_active) == 'function' then Cue.set_mission_active(false, false) end
        if not S._ship_gate_cleared then
            S._ship_gate_cleared = true
            M._clear_cam_cache()
            S.hud_world, S.hud_world_t = nil, nil
            if RenderM3 and RenderM3.clear then pcall(RenderM3.clear) end
        end
        return
    end
    S._ship_gate_cleared = false
    if type(Cue.set_mission_active) == 'function' then Cue.set_mission_active(true, S.landed == true) end

    -- 音频队列推进：仅在任务中执行（飞船期由 Mission Gate 冻结）
    M3.guard.run('cue_tick', Cue.tick_queue, S.now)

    -- Slice 1 (P0): Adaptive 120 <-> 30 Hz fx gate (decoupled from Hub data sampling rate)
    local fx_due, fx_hz = M3.guard.fx_step(dt, CFG.fx_rate or 'auto', S.last_frame_ms)
    S.fx_due, S.fx_hz = fx_due, fx_hz

    -- [0.15.23] 绘图暂停期间整帧跳过，等退避结束自动恢复（原来会永久关闭 HUD）。
    if S.hud_off_until then
        if S.now < S.hud_off_until then return end
        S.hud_off_until = nil
        S.errors = 0
        S.next_draw = 0
        if RenderM3 then pcall(RenderM3.reset) end
        log('hud: 退避结束，恢复绘制')
    end

    -- Data Hub 看门狗：失败/重启期间不再每帧请求，清掉旧画面；恢复后强制刷新。
    if S.now >= (S.hub_next or 0) then
        S.hub_next = S.now + 0.5
        local down, why = false, nil
        if type(d0) == 'table' and type(d0.state) == 'function' then
            local oks, st, sr = pcall(d0.state)
            if oks and st ~= nil and st ~= 'ready' then
                down = true
                why = tostring(sr or st)
            end
        end
        if down ~= (S.hub_down == true) then
            S.hub_down = down
            if down then
                M.reset_multiplayer()
                log('hub: DOWN state=' .. tostring(why))
                if type(d0.diagnostics) == 'function' then
                    local okd, dg = pcall(d0.diagnostics)
                    if okd and type(dg) == 'table' then
                        log(string.format('hub: diag state=%s step_failures=%s restarts=%s',
                            tostring(dg.state), tostring(dg.step_failures), tostring(dg.restarts)))
                    end
                end
            else
                log('hub: READY, resume HUD refresh')
                -- 0.14.94：不只重置计时器 —— 清掉过期状态，然后重新订阅
                M.hub_reset_state()
                S.hub_down_since = nil
            end
        end
    end
    -- Hub 正常时也定期尝试补订阅（失败会按退避重试，不会猛订）
    if not S.hub_down then hub_try_attach() end
    if S.hub_down then
        -- 只按绘制上限清画布，不再刷新 Data Hub，给 Hub 恢复留预算
        if S.now >= (S.next_draw or 0) then
            local hz = tonumber(CFG.draw_hz) or 30
            if hz < 5 then hz = 5 elseif hz > 120 then hz = 120 end
            S.next_draw = S.now + 1 / hz
            pcall(draw)
        end
        return
    end

    M3.guard.run('enemy_tick', enemy_tick)

    -- [1.0.37] 瞄准数据 30Hz 采样：Hub 的 aim() 租约本来就是逐帧更新，
    -- 原来只在 10Hz 块里读，是「切镜慢半拍、准星一顿一顿」的根源。
    -- [1.0.39] 玩家位置也提到 30Hz：开镜判别用的是「相机↔角色」距离，
    -- 角色坐标还用 10Hz 的旧值会让判据抖动（这就是「时好时坏」的来源）。
    do
        local now30 = S.now or 0
        if not S.ui_open and now30 >= (S.aim_t or 0) then
            S.aim_t = now30 + 1 / 30
            M.refresh_player()
            M.refresh_aim()
        end
    end

    -- 非准星目标的重型单位：15Hz 读引擎里的真实坐标（准星目标走命中点，见上）
    do
        local now = S.now or 0
        if now >= (S.live_at or 0) then
            S.live_at = now + 1 / 15
            enemy_live_update(now)
        end
    end

    -- 卡片显示时把瞄准数据提到 30Hz：卡片锚点用"当前命中点"，不再用上次受击坐标。
    -- 受击坐标是事件快照（伤害事件才更新），怪在跑就会滞后一大截；命中点每帧都在动。
    do
        local now = S.now or 0
        if (S.enemy or S.overhead) and now >= (S.aim_fast_at or 0) then
            S.aim_fast_at = now + 1 / 30
            -- 不在这里额外调一次 hub 的 aim()：10Hz 主刷新已经拿到最新命中点，
            -- 这里只是用"当前相机"把那个点重新投影一次（相机每帧都在动）。
            -- 少掉的这部分调用，正是 1.0.2 让选敌生效后新增的负载。
            local cur = ENEMY.current
            local ar = S.aim_raw
            if cur and type(ar) == 'table' and ar.camera_hit == true then
                local ip = ar.impact or ar.camera_point
                if type(ip) == 'table' and tonumber(ip.x) and tonumber(ip.y) and tonumber(ip.z) then
                    -- 只接受"落在这个目标身上"的命中点：准星飘到墙/别的单位时不能把卡带走
                    local cx, cy, cz = tonumber(cur.x), tonumber(cur.y), tonumber(cur.z)
                    local near = true
                    if cx and cy and cz then
                        local dx, dy, dz = ip.x - cx, ip.y - cy, ip.z - cz
                        local lim = math.max(4, enemy_height(cur) * 1.8)
                        near = (dx * dx + dy * dy + dz * dz) <= lim * lim
                    end
                    if near then
                        -- 命中点可能打在它脚下的地面：至少抬到半身高，卡片才不会掉到脚底
                        local hh = enemy_height(cur)
                        local base_z = tonumber(cur.z) or ip.z
                        local az = base_z + hh * enemy_anchor_frac(cur)
                        local sx, sy = enemy_bar_screen(ip.x, ip.y, az)
                        -- 只更新屏幕锚点；不要用命中点覆盖目标坐标：那是射到它身上的点，
                        -- 不是它站的位置；写回去会让下一帧的多高度投影整体偏移，选敌立刻把它判丢
                        if sx and sy then
                            cur.sx, cur.sy = sx, sy
                            cur.anchor_t = S.now
                        end
                    end
                end
            end
        end
    end


    -- 0.14.94：100ms 冲一次合并队列（不再重复调用 hub_try_attach）
    if S.now >= (S.q_next or 0) then
        S.q_next = S.now + FLUSH_DT
        q_flush()
    end

    -- [1.0.63] 血量记忆表兜底清理：30 秒没再挨打就丢，超过 256 条按最早淘汰。
    -- 旧版只靠死亡事件删除，打伤没打死的实体会一直留在表里。
    if S.now >= (S.hp_seen_at or 0) then
        S.hp_seen_at = S.now + 1
        local seen, times = S.hp_seen, S.hp_seen_t
        local n = 0
        if seen and times then
            for id, t in pairs(times) do
                if S.now - t > HP_SEEN_TTL then
                    seen[id], times[id] = nil, nil
                else
                    n = n + 1
                end
            end
            if n > HP_SEEN_MAX then
                local rows = {}
                for id, t in pairs(times) do rows[#rows + 1] = { id, t } end
                table.sort(rows, function(a, b) return a[2] < b[2] end)
                for i = 1, n - HP_SEEN_MAX do
                    local id = rows[i][1]
                    seen[id], times[id] = nil, nil
                end
                n = HP_SEEN_MAX
            end
        end
        S.hp_seen_n = n
    end

    -- 10Hz 刷新数据
    if S.now >= S.next_refresh then
        -- d0 已在 tick 开头取过，S.in_mission 由顶部 Mission Gate 唯一维护（不重复调用 d0.mission()）
        local p = S.player
        M.flow_check()
        -- ESC 菜单 / TAB 地图：光标可见或输入被冻结时隐藏 HUD；关闭后重建画布
        local sr0 = rawget(_G, 'stingray') or rawget(_G, 's3d')
        local win = type(sr0) == 'table' and sr0.Window or nil
        local cur = false
        if type(win) == 'table' and type(win.show_cursor) == 'function' then
            local okc, v = pcall(win.show_cursor)
            if okc and type(v) == 'boolean' then cur = v end
        end
        S.cur_now = cur
        -- 0.14.7：光标检查（零闭包，仅在菜单判断期间运行）。
        if type(win) == 'table' and type(win.get_main_window) == 'function' then
            local okmw, mw = pcall(win.get_main_window)
            if okmw and mw ~= nil and type(win.show_cursor) == 'function' then
                local ok2, v2 = pcall(win.show_cursor, mw)
                if ok2 and type(v2) == 'boolean' and v2 ~= S.cur_main then
                    S.cur_main = v2
                    log('cursor: main_window=' .. tostring(v2) .. ' class=' .. tostring(cur))
                end
            end
        end
        -- 0.14.6：TAB 状态记录（只写日志）。上一版探针证实 Keyboard.pressed 存在且返回
        -- boolean，这里把三种取值都打出来，确认按下 TAB 时到底哪个会变。
        if UI_PROBE and type(sr0) == 'table' and type(sr0.Keyboard) == 'table' then
            local kb = sr0.Keyboard
            local v1, v2, v3
            if type(kb.pressed) == 'function' then
                v1 = select(2, pcall(kb.pressed, 0, 'tab'))
                if kb.TAB ~= nil then v2 = select(2, pcall(kb.pressed, 0, kb.TAB)) end
            end
            if type(kb.button) == 'function' then
                v3 = select(2, pcall(kb.button, 0, 'tab'))
            end
            local sig = tostring(v1) .. '|' .. tostring(v2) .. '|' .. tostring(v3)
            if sig ~= S.tab_sig then
                S.tab_sig = sig
                log(string.format('tab probe: pressed_named=%s pressed_const=%s button=%s',
                    tostring(v1), tostring(v2), tostring(v3)))
            end
        end
        -- 0.14.8：只在 keystrokes 真的有内容时记录内容（不再打表地址）
        if UI_PROBE and (S.ks_n or 0) < 30 then
            pcall(function()
                local kb2 = type(sr0) == 'table' and sr0.Keyboard or nil
                if type(kb2) ~= 'table' or type(kb2.keystrokes) ~= 'function' then return end
                local ok3, ks = pcall(kb2.keystrokes)
                if not ok3 or type(ks) ~= 'table' then return end
                local n = #ks
                if n > 0 then
                    S.ks_n = (S.ks_n or 0) + 1
                    local parts = {}
                    for i = 1, math.min(n, 3) do
                        local e = ks[i]
                        if type(e) == 'table' then
                            local f = {}
                            for k, v in pairs(e) do f[#f + 1] = tostring(k) .. '=' .. tostring(v) end
                            parts[#parts + 1] = '[' .. i .. ']{' .. table.concat(f, ',') .. '}'
                        else
                            parts[#parts + 1] = '[' .. i .. ']' .. tostring(e)
                        end
                    end
                    log('ks n=' .. n .. ' ' .. table.concat(parts, ' '))
                end
            end)
        end
        -- 0.14.4 探针：想知道 TAB 键能不能读（地图开 = 官方队友栏收起）。
        -- 只探测一次、只写日志，不改变任何行为。
        if UI_PROBE and not S.kbd_done then
            S.kbd_done = true
            pcall(function()
                local kb = type(sr0) == 'table' and sr0.Keyboard or nil
                if type(kb) ~= 'table' then log('kbd: no Keyboard table'); return end
                local out = {}
                for _, fn in ipairs({ 'button', 'is_down', 'pressed', 'key_down', 'down', 'state', 'is_pressed' }) do
                    if type(kb[fn]) == 'function' then
                        local ok1, v1 = pcall(kb[fn], 0, 'tab')
                        local ok2, v2 = pcall(kb[fn], 'tab')
                        out[#out + 1] = string.format('%s(0,tab)=%s/%s (%s)(tab)=%s/%s',
                            fn, tostring(ok1), tostring(v1), fn, tostring(ok2), tostring(v2))
                    end
                end
                if #out == 0 then out[1] = 'no candidate fn' end
                log('kbd probe: ' .. table.concat(out, ' | '))
            end)
        end
        -- 光标信号会卡死：开过一次地图/菜单后 show_cursor() 可能一直是 true，
        -- 那样整块 HUD 会被永久隐藏。这里加个兜底：光标连续 4 秒可见但输入没冻结，
        -- 就当成假信号忽略（真在菜单里时输入是冻结的）。
        if cur then
            if not S.cur_since then S.cur_since = S.now end
        else
            S.cur_since = nil
        end
        local cur_stuck = cur and S.frozen ~= true
            and (S.now - (S.cur_since or S.now)) > 4
        local cur_ok = cur and not cur_stuck

        -- 队友框专用隐藏判定（0.13.9 修 / 0.14.1 补 TAB 地图）
        -- 旧判据「队友战备在同步 = 地图开着」在满编队伍里恒为真（strat_sync_at
        -- 每 10Hz 被重写），落地后队友血条会被永久隐藏，已废弃。
        -- 0.14.1：TAB 地图 / ESC 菜单期间 HD2Data.aim() 拿不到数据 → aim_nil_at，
        -- 用它当「地图开着」的信号；光标可见（未卡死）或输入冻结同样算 UI 打开。
        local map_open = S.aim_nil_at ~= nil and (S.now - S.aim_nil_at) < 0.6
        local squad_hide = (cur_ok or S.frozen == true or S.locked or S.hud_off or map_open) and S.landed == true
        if squad_hide ~= S.squad_hide then
            S.squad_hide = squad_hide
            log(string.format('squad: %s (map_open=%s cursor_ok=%s frozen=%s)',
                squad_hide and 'hidden' or 'shown', tostring(map_open),
                tostring(cur_ok), tostring(S.frozen)))
        end

        local hidden = cur_ok or (S.frozen == true and S.landed == true)
        if hidden ~= S.ui_open then
            S.ui_open = hidden
            -- 2.8.10 (P0 crash fix): ESC open/close during "Return to Ship Alone" (worlds 7->8)
            -- MUST NOT call RenderM3.reset() / destroy GPU buffers. Clear caches & mark dirty instead!
            M._clear_cam_cache()
            if hidden then
                if RenderM3 and RenderM3.clear then pcall(RenderM3.clear) end
                pcall(refresh_stratagems)
                S.squad_tab_seen = true
                if S.squad_strats and next(S.squad_strats) ~= nil then
                    S.squad_strat_ready = true
                end
                log(string.format('ui: menu open (cursor=%s frozen=%s stuck=%s)',
                    tostring(cur), tostring(S.frozen), tostring(cur_stuck)))
            else
                if RenderM3 then
                    if RenderM3.failed or not RenderM3.canvas then
                        pcall(RenderM3.reset)
                    else
                        RenderM3.dirty = true
                        RenderM3.waist_sig = nil
                    end
                end
                pcall(refresh_stratagems)
                S.squad_strat_ready = false
                log('ui: menu close; cache cleared & dirty marked')
            end
            S.ui_log_t = S.now
        end
        if S.ui_open and (S.now - (S.ui_log_t or 0)) > 5 then            S.ui_log_t = S.now
            log(string.format('ui: still hidden  cur=%s frozen=%s cur_stuck=%s since=%.1fs',
                tostring(cur), tostring(S.frozen), tostring(cur_stuck),
                S.now - (S.cur_since or S.now)))
        end
        -- 0.14.11：用 MDL3 的 register_binding + is_down 查 TAB（不会吞键）
        if S.bind_handle ~= nil then
            local B2 = rawget(_G, 'ModBindingsMenu')
            if type(B2) == 'table' and type(B2.is_down) == 'function' then
                local okd, d = pcall(B2.is_down, S.bind_handle)
                if okd and type(d) == 'boolean' and d ~= S.tab_down then
                    S.tab_down = d
                    log('bind is_down(TAB)=' .. tostring(d))
                    if d then
                        S.hud_off = not S.hud_off
                        log('bind: hud_off=' .. tostring(S.hud_off))
                    end
                end
            end
        end
        -- ESC 菜单一开，地图必然是关的 → 解除"开图致盲"
        if S.ui_open then S.hud_off = false end
        M.refresh_ammo()
        -- 武器模式（射击模式 / 弹种 / 归零）：独立故障域，炸了只丢这一段
        pcall(M.wm_update, S.now)
        if CFG.show_buffs then M.refresh_buffs() else S.buffs = nil end
        -- 0.14.14：载具血量（原生读，4Hz）
        if not (CFG.vehicle and CFG.vehicle.enabled == false) then pcall(M.refresh_vehicle, S.now) end
        if CFG.debug_log and CFG.squad and CFG.squad.enabled ~= false then
            -- 0.14.75：20Hz 块已经拉过 players，这里复用，不再重复调 Data Hub。
            local pl = S.players
            if type(pl) == 'table' then
                -- 0.13.11：原来是「整局只打一次」，开机那会儿列表还是空的，
                -- 结果日志写着 0 人、实际是满编。改成人数变化时才打，并带字段。
                local np = #pl
                if S.squad_n ~= np then
                    S.squad_n = np
                    local names = {}
                    for i = 1, math.min(np, 4) do
                        local q = pl[i] or {}
                        names[#names + 1] = string.format('%s(slot=%s loc=%s hp=%s)',
                            tostring(q.name), tostring(q.slot),
                            tostring(q.is_local), tostring(q.health))
                    end
                    log(string.format('squad players: %d | %s', np, table.concat(names, ' | ')))
                end
            end
        end
        if not S.ui_open and type(d0.backpacks) == 'function'
            and ((S.backpacks_at or -1) == -1 or (S.now or 0) - (S.backpacks_at or -1) >= 0.5) then
            S.backpacks_at = S.now or 0
            local okb, bp = pcall(d0.backpacks)
            if okb and type(bp) == 'table' then S.backpacks = bp end
        end
        if S.in_mission and S.landed and not S.ui_open and CFG.pulse_scan ~= false and M3.pulse and M3.pulse.poll then
            local pp = S.player
            local pos = (type(pp) == 'table' and pp.position) or S.aim_cam
            M3.guard.run('pulse_poll', M3.pulse.poll, d0, pos, S.now, false)
        end
        if S.in_mission and S.landed and not S.ui_open and CFG.throw_arc ~= false and type(d0.strikes) == 'function' then
            local oks, stk = pcall(d0.strikes)
            if oks and type(stk) == 'table' then S.strikes = stk else S.strikes = nil end
        else
            S.strikes = nil
        end
        refresh_stratagems()

        -- 2.8.1 (Bug #1 fix): Land promptly whether player stands still (0.3s) OR sprints immediately (0.2s)
        if S.in_mission and not S.landed then
            S.mission_t = (S.mission_t or 0) + 0.1
            local pp = S.player
            local pos = type(pp) == 'table' and pp.position or nil
            if type(pos) == 'table' and tonumber(pos.x) then
                local lp = S.lastpos
                local moved = 1e9
                if lp then
                    local dx, dy, dz = pos.x - lp[1], pos.y - lp[2], pos.z - lp[3]
                    moved = math.sqrt(dx * dx + dy * dy + dz * dz)
                end
                S.lastpos = { pos.x, pos.y, pos.z }
                if lp and not S.frozen then
                    if moved < 0.05 then
                        S.settle = (S.settle or 0) + 1
                    elseif moved < 18 then
                        -- Ground walking/running/diving right out of hellpod -> already landed!
                        S.move_ok = (S.move_ok or 0) + 1
                    else
                        S.settle, S.move_ok = 0, 0
                    end
                else
                    S.settle, S.move_ok = 0, 0
                end
            end
            if (S.settle or 0) >= 3 or (S.move_ok or 0) >= 2 or (not S.frozen and S.mission_t >= 2.0) or S.mission_t > 5.0 then
                S.landed = true
                S.move_ok = 0
                log(string.format('hud shown: landed after %.1fs (settle=%d frozen=%s)', S.mission_t, S.settle or 0, tostring(S.frozen)))
            end
        end
        if p then
            M.update_health(p)
            local sx, sy = project_player(p)
            if sx then
                S.target_x = sx + CFG.shoulder_dx
                S.target_y = sy + CFG.shoulder_dy + (S.aiming and CFG.aim_drop or 0)
            end
        end        S.next_refresh = S.now + 0.1
        -- [1.0.69] 数据刷新了：让渲染器把慢层（血条/战备）立刻重画一帧，不用等 30Hz 的节拍
        if RenderM3 then RenderM3.dirty = true end
    end

    -- 敌人血条位置：主卡的锚点由 30Hz 的准星命中点更新（见上面 aim_fast 块）。
    -- 这里只在锚点过期时用世界坐标补投一次。旧代码每帧都用"挨打那时的旧坐标"
    -- 覆盖锚点，怪一跑卡片就脱在后面；相机背后/画面外也不再画。
    local ecards = S.enemies or (S.enemy and { S.enemy })
    if ecards then
        for i = 1, #ecards do
            local e = ecards[i]
            if e and e.x and e.y and e.z then
                local fresh = ((S.now or 0) - (tonumber(e.anchor_t) or -1e9)) <= 0.1
                if not fresh then
                    -- 锚点 = 模型中点（不再用固定的 +1.25m）
                    local ex, ey = enemy_bar_screen(e.x, e.y, e.z + enemy_height(e) * enemy_anchor_frac(e))
                    if ex then
                        e.sx, e.sy = ex, ey
                        e.bar_off_t = nil
                    else
                        -- 出画面/在背后：给 0.25 秒宽限，避免在屏幕边缘一帧出一帧没
                        if not e.bar_off_t then e.bar_off_t = S.now or 0 end
                        if (S.now or 0) - e.bar_off_t > 0.25 then
                            e.sx, e.sy = nil, nil
                        end
                    end
                end
                if not e.proj_log then
                    e.proj_log = true
                    log(string.format('enemy[%d]: project %s at %s,%s world=%s,%s,%s',
                        i, tostring(e.name), tostring(e.sx), tostring(e.sy),
                        tostring(e.x), tostring(e.y), tostring(e.z)))
                end
            end
        end
    end

    -- 其它被打过的敌人：和准星目标同一张血条卡（统一美术）
    do
        local mcur = ENEMY.current
        -- [1.0.63] 瞄准时只留主卡：头顶条本来就要清空，先退出，省掉整轮遍历 / 投影 / 排序。
        -- 旧版要算完候选、排完序，最后一行才把 S.overhead 丢成 nil。
        if (CFG.enemy_hp and CFG.enemy_hp.aim_only_one ~= false) and mcur then
            S.overhead = nil
        else
            local list = M3._oh_list; if not list then list = {}; M3._oh_list = list end
            local cand = M3._oh_cand; if not cand then cand = {}; M3._oh_cand = cand end
            for i = #list, 1, -1 do list[i] = nil end
            for i = #cand, 1, -1 do cand[i] = nil end
            local n, cn = 0, 0
            local now = S.now or 0
            local hold = tonumber(CFG.enemy_hp and CFG.enemy_hp.overhead_hold) or 2.0
            local maxn = math.min(8, tonumber(CFG.enemy_hp and CFG.enemy_hp.overhead_max) or 4)
            -- 2.8.10 (P1 horde throttle): Cap overhead cards aggressively when >= 16 enemies are active.
            local ps = M3.pulse and type(M3.pulse.state) == 'function' and M3.pulse.state() or nil
            local horde = (tonumber(ENEMY.n) or 0) >= 16 or (ps and (tonumber(ps.ent_n) or 0) >= 16)
            if horde then
                local cap = (CFG.perf_preset == 'low') and 1 or 2
                if maxn > cap then maxn = cap end
            end
            local cross_x = tonumber(S.cross_sx) or tonumber(S.cross_x)
            local cross_y = tonumber(S.cross_sy) or tonumber(S.cross_y)
            -- 同一只的部件/根会各建一条记录，主卡已经画了它，头顶条就别再画一遍
            for _, r in pairs(ENEMY.pool) do
                -- 准星目标自己由主卡显示，这里不重复；建筑只走"指哪打哪"，不挂常驻卡
                local struct = enemy_struct_kind(r.kind)
                local heavy_ok = (not struct)
                    and (enemy_heavy_type(r) or (tonumber(r.max) or 0) >= enemy_heavy_hp())
                if not struct and not heavy_ok then
                    local sem = tostring(r.sem or ''):lower()
                    heavy_ok = sem:find('charger', 1, true) or sem:find('strider', 1, true)
                        or sem:find('impaler', 1, true) or sem:find('spike', 1, true)
                        or sem:find('titan', 1, true) or sem:find('ultra', 1, true)
                end
                local same_as_main = false
                if mcur and r ~= mcur and mcur.x and r.x and mcur.y and r.y and mcur.z and r.z then
                    local dx, dy, dz = r.x - mcur.x, r.y - mcur.y, r.z - mcur.z
                    same_as_main = (dx * dx + dy * dy + dz * dz) <= 6.25   -- 2.5 米内视为同一只
                end
                if not struct and r ~= mcur and not same_as_main and heavy_ok and not r.dead and r.x and r.y and r.z
                    and enemy_mine_fresh(r, now) and (now - (r.last or 0)) <= hold then
                    local md = tonumber(CFG.enemy_hp and CFG.enemy_hp.max_dist) or 0
                    local rd = enemy_dist(r)
                    local near_ok = (md <= 0) or (rd == nil) or (rd <= md)
                    -- [1.0.63] 先判距离再投影：超距离的候选不用算屏幕坐标。
                    if near_ok then
                        local h = enemy_height(r)
                        -- 投影 + 可见性：相机背后 / 画面外一律不画。旧代码没有深度判定，
                        -- 背后目标会被引擎镜像到画面底部，看起来就是"血条掉在脚下"。
                        local no_bounds = ((CFG.enemy_hp and CFG.enemy_hp.on_screen_only) == false)
                        local sx, sy = enemy_bar_screen(r.x, r.y, r.z + h * enemy_anchor_frac(r), no_bounds)
                        -- 同一只的根/部件会各建一条记录：2.5 米内只留先到的那条
                        local dup_world = false
                        if sx and sy then
                            for k = 1, cn do
                                local o = cand[k].r
                                if o and o ~= r and o.x and r.x then
                                    local ax, ay2, az = r.x - o.x, r.y - o.y, r.z - o.z
                                    if (ax * ax + ay2 * ay2 + az * az) <= 6.25 then
                                        dup_world = true
                                        break
                                    end
                                end
                            end
                        end
                        if sx and sy and not dup_world then
                            local d2 = 0
                            if cross_x and cross_y then
                                local dx, dy = sx - cross_x, sy - cross_y
                                d2 = dx * dx + dy * dy
                            end
                            cn = cn + 1
                            cand[cn] = { r = r, sx = sx, sy = sy, d2 = d2 }
                        end
                    end
                end
            end
            -- 优先级：离准星越近越先留；再做一遍"锚点不重叠"筛选，最后截到上限。
            -- 怪多的时候就不会一圈血条把本体全盖住。
            if cn > 1 then
                if not M3._oh_cmp then M3._oh_cmp = function(a, b) return a.d2 < b.d2 end end
                table.sort(cand, M3._oh_cmp)
            end
            local gap_x = tonumber(CFG.enemy_hp and CFG.enemy_hp.overhead_declutter_x) or 40
            local gap_y = tonumber(CFG.enemy_hp and CFG.enemy_hp.overhead_declutter_y) or 52
            for i = 1, cn do
                local c = cand[i]
                local dup = false
                for j = 1, n do
                    local p = list[j]
                    if math.abs(p.sx - c.sx) < gap_x and math.abs(p.sy - c.sy) < gap_y then
                        dup = true
                        break
                    end
                end
                if not dup then
                    local rr = c.r
                    n = n + 1
                    list[n] = {
                        sx = c.sx, sy = c.sy, key = rr.key,
                        name = rr.name, hp = rr.hp, max = rr.max,
                        frac = tonumber(rr.frac) or 0, dead_t = rr.dead_t,
                    }
                    if n >= maxn then break end
                end
            end
            S.overhead = n > 0 and list or nil
        end
    end

    M.refresh_multiplayer(d0)

    -- 独立 4Hz 语音环境采集：即便队友框架关闭，也采集精简队友状态、房主与 Q 标，且不污染 S.players
    if S.in_mission and S.landed and CFG.voice_mode == 'td2' and (tonumber(CFG.voice_volume) or 0) > 0
        and S.now >= (S.voice_t or 0) then
        S.voice_t = S.now + 0.25
        if type(S.players) == 'table' then
            S.voice_players = S.players
        elseif type(d0) == 'table' and type(d0.players) == 'function' then
            local okp, pl = pcall(d0.players, false)
            S.voice_players = (okp and type(pl) == 'table') and pl or nil
        else
            S.voice_players = nil
        end
        if S.team_scope and S.team_scope.host and S.team_scope.mine then
            S.voice_host_is_local = (S.team_scope.host == S.team_scope.mine)
        else
            local scope = TeamNet.capture()
            if scope and scope.host and scope.mine then
                S.voice_host_is_local = (scope.host == scope.mine)
            elseif type(d0) == 'table' and type(d0.lobby) == 'function' then
                local okl, lb = pcall(d0.lobby)
                if okl and type(lb) == 'table' and type(lb.host_is_local) == 'boolean' then
                    S.voice_host_is_local = lb.host_is_local
                end
            end
        end
        -- Reuse pulse.lua marks when available to avoid duplicate D.marks() calls.
        local pm = (CFG.pulse_scan ~= false and M3.pulse and type(M3.pulse.state) == 'function')
            and M3.pulse.state() or nil
        if pm and type(pm.marks) == 'table' then
            S.voice_marks = pm.marks
        elseif type(d0) == 'table' and type(d0.marks) == 'function' then
            local okm, mk = pcall(d0.marks)
            S.voice_marks = (okm and type(mk) == 'table') and mk or nil
        else
            S.voice_marks = nil
        end
    elseif not (S.in_mission and S.landed) then
        S.voice_players, S.voice_marks, S.voice_host_is_local = nil, nil, nil
    end

    -- 准星坐标平滑：aim().screen 是 10Hz 采样，直接量化到整像素会一顿一顿的
    if S.cross_x then
        if not S.cross_sx then
            S.cross_sx, S.cross_sy = S.cross_x, S.cross_y
        else
            local kc = math.min(1, dt * CFG.smooth)
            S.cross_sx = S.cross_sx + (S.cross_x - S.cross_sx) * kc
            S.cross_sy = S.cross_sy + (S.cross_y - S.cross_sy) * kc
        end
    end
    -- 平滑跟随，避免画面抖动
    if S.target_x and S.target_y then
        if not S.anchor_x then
            S.anchor_x, S.anchor_y = S.target_x, S.target_y
        else
            local k = math.min(1, dt * CFG.smooth)
            S.anchor_x = S.anchor_x + (S.target_x - S.anchor_x) * k
            S.anchor_y = S.anchor_y + (S.target_y - S.anchor_y) * k
        end
    end

    -- 血条平滑：数据是 10Hz 采样的，原生回血是一点点涨，所以显示值每帧追赶目标值
    -- 掉血瞬间生效；回血改成"匀速上涨"（heal_speed 血/秒），比指数收敛更接近原生的匀速感
    if S.health_show == nil then S.health_show = S.health or 1 end
    local htarget = S.health or 1
    if htarget < S.health_show then
        S.health_show = htarget
    else
        local diff = htarget - S.health_show
        if diff > 0 then
            local step = (CFG.health.heal_speed or 0.75) * dt
            if step > diff then step = diff end
            S.health_show = S.health_show + step
        end
    end

    local ok, err = pcall(draw)
    if not ok then
        S.errors = (S.errors or 0) + 1
        if S.errors == 1 or (CFG.debug_log and (S.errors <= 3 or S.errors % 20 == 0)) then
            log('draw error: ' .. tostring(err), S.errors == 1)
        end
        if S.errors >= 20 then
            -- 0.15.23：不再永久关闭。退避从 10s 起，连续失败翻倍，上限 120s。
            local gap = math.min(120, (S.retry_gap or 5) * 2)
            S.retry_gap = gap
            S.hud_off_until = (S.now or 0) + gap
            S.errors = 0
            S.next_draw = 0
            if RenderM3 then pcall(RenderM3.reset) end
            log(string.format('hud: draw 连续报错，暂停 %ds 后自动重试', gap))
        end
    else
        S.errors = 0
        S.retry_gap = nil
    end
end

-- ============================================================
-- MDL3 生命周期
-- ============================================================
function M.on_enable()
    S.enabled = true
    S.errors = 0
    S.now = 0
    S.next_refresh = 0
    S.next_draw = 0
    S.hub_next = 0
    S.hub_down = false
    S.q = nil
    S.q_idx = nil
    S.q_next = 0
    S.q_err = 0
    S.hub_gen = 0
    S.hub_backoff = 0.5
    S.hub_retry_at = 0
    S.mt_last = nil
    S.mt_same = 0
    S.flow_bad = false
    S.flow_warn = false
    S.budget_mark = nil
    S.anchor_x, S.anchor_y = nil, nil
    S.target_x, S.target_y = nil, nil
    S.health_show = nil
    S.autoq_good = 0
    S.boosters = nil
    S.hud_world, S.hud_world_t = nil, nil
    S.mission_t_check, S.mission_fail_n, S._ship_gate_cleared = nil, 0, false
    S.backpacks, S.backpacks_at = nil, nil
    M._clear_cam_cache()
    -- [1.0.64] 启用时也从干净的任务级状态开始（原先只清渲染，弹药/伤害/血量表还留着上一局）
    M.reset_mission_state()
    if RenderM3 then pcall(RenderM3.reset) end

    -- 诊断：确认 Color 构造函数的真实语义和分辨率（一次启动的日志就能定位颜色问题）
    pcall(function()
        local sr = rawget(_G, 'stingray') or rawget(_G, 's3d')
        log('stingray=' .. type(sr))
        if type(sr) == 'table' then
            log('Color type=' .. type(sr.Color) .. '  V3=' .. type(sr.Vector3) .. '  V2=' .. type(sr.Vector2))
            if type(sr.Color) == 'function' then
                local c = sr.Color(255, 140, 0, 255)
                log('C(255,140,0,255) -> ' .. tostring(c))
                pcall(function()
                    log('  fields r=' .. tostring(c.r) .. ' g=' .. tostring(c.g) ..
                        ' b=' .. tostring(c.b) .. ' a=' .. tostring(c.a))
                end)
                local c2 = sr.Color(1.0, 0.55, 0.0, 1.0)
                log('C(1,0.55,0,1) -> ' .. tostring(c2))
                -- 官方文档：Color(a,r,g,b)，第一个是 alpha。用 Vector4.to_elements 验证真实通道顺序
                pcall(function()
                    if type(sr.Vector4) ~= 'table' or type(sr.Vector4.to_elements) ~= 'function' then
                        log('  Vector4.to_elements 不可用，无法验证通道顺序')
                        return
                    end
                    local a, r, g, b = sr.Vector4.to_elements(sr.Color(11, 22, 33, 44))
                    log(string.format('  to_elements(Color(11,22,33,44)) -> a=%s r=%s g=%s b=%s',
                        tostring(a), tostring(r), tostring(g), tostring(b)))
                    local a2, r2, g2, b2 = sr.Vector4.to_elements(sr.Color(200, 10, 20, 30))
                    log(string.format('  to_elements(Color(200,10,20,30)) -> a=%s r=%s g=%s b=%s',
                        tostring(a2), tostring(r2), tostring(g2), tostring(b2)))
                end)
            end
        end
        if type(sr) == 'table' and type(sr.Gui) == 'table' and type(sr.Gui.resolution) == 'function' then
            local ok, w, h = pcall(sr.Gui.resolution)
            log('resolution -> ' .. tostring(ok) .. '  w=' .. tostring(w) .. '  h=' .. tostring(h))
        end
        -- 把 Gui 暴露的函数名列出来：确认有没有 bitmap / sprite 之类的贴图接口
        pcall(function()
            local g = sr.Gui
            if type(g) ~= 'table' then return end
            local names = {}
            for k, v in pairs(g) do
                if type(v) == 'function' then names[#names + 1] = tostring(k) end
            end
            table.sort(names)
            log('Gui functions: ' .. table.concat(names, ', '))
        end)
        -- 残影根治要靠 World.destroy_gui，先确认它存在
        pcall(function()
            log('World.destroy_gui=' .. type(sr.World and sr.World.destroy_gui)
                .. '  World.create_screen_gui=' .. type(sr.World and sr.World.create_screen_gui)
                .. '  Gui.destroy_rect=' .. type(sr.Gui and sr.Gui.destroy_rect)
                .. '  Gui.destroy_text=' .. type(sr.Gui and sr.Gui.destroy_text))
        end)
        if UI_PROBE then
        -- 0.14.4 探针：官方队友栏「收起」= 开地图时整块 HUD 隐藏。
        -- 我们读不到游戏的图元，只能找「地图开着」的状态信号。这里把可能相关的
        -- 表全部 dump 一遍（只打一次），下一次启动就能确定该用哪个接口。
        pcall(function()
            local function dump(name, t)
                if type(t) ~= 'table' then log('api ' .. name .. ' = ' .. type(t)); return end
                local parts = {}
                for k, v in pairs(t) do
                    parts[#parts + 1] = tostring(k) .. ':' .. type(v)
                end
                table.sort(parts)
                log('api ' .. name .. ' = {' .. table.concat(parts, ', ') .. '}')
            end
            dump('Window', sr.Window)
            dump('Keyboard', sr.Keyboard)
            dump('Application', sr.Application)
            local mdl = rawget(_G, 'MDL')
            if type(mdl) == 'table' then
                dump('MDL.panel', mdl.panel)
            end
            -- 0.14.7：键盘到底能不能读 —— 列出按钮表 + 原始 keystrokes
            local kb = sr.Keyboard
            if type(kb) == 'table' then
                log('kbd: TAB const=' .. tostring(kb.TAB)
                    .. ' name(0,TAB)=' .. tostring(select(2, pcall(kb.button_name, 0, kb.TAB)))
                    .. ' name(0,1)=' .. tostring(select(2, pcall(kb.button_name, 0, 1))))
                local okk, ks = pcall(kb.keystrokes)
                if okk then
                    log('kbd: keystrokes first type=' .. type(ks)
                        .. ' n=' .. tostring(type(ks) == 'table' and #ks or '?'))
                    if type(ks) == 'table' then
                        local c = 0
                        for _ in pairs(ks) do c = c + 1 end
                        log('kbd: keystrokes pairs=' .. c)
                    end
                end
            end
        end)
        end

        if UI_PROBE then
        -- 0.14.10：改用 MDL3 的绑定接口**旁听 TAB**（不再用 F8）。
        -- 目标：按 TAB 开图的那一瞬间把 HUD 收掉，关图再恢复，全程不需要额外按键。
        -- 先 dump 接口形状；再按几种签名把 TAB 注册成观察者，结果全部写日志。
        pcall(function()
            local names = {}
            for k, v in pairs(_G) do
                if type(k) == 'string' and k:lower():find('bind', 1, true) then
                    names[#names + 1] = k .. ':' .. type(v)
                end
            end
            table.sort(names)
            log('bind globals: ' .. (#names > 0 and table.concat(names, ', ') or '(none)'))

            local B = rawget(_G, 'ModBindingsMenu')
            if type(B) ~= 'table' then log('bind: no ModBindingsMenu'); return end
            local fns = {}
            for k, v in pairs(B) do fns[#fns + 1] = tostring(k) .. ':' .. type(v) end
            table.sort(fns)
            log('bind: ModBindingsMenu = {' .. table.concat(fns, ', ') .. '}')
            log(string.format('bind: api=%s version=%s capacity=%s provider=%s ready=%s',
                tostring(B.api), tostring(B.version), tostring(B.capacity),
                tostring(B.provider), tostring(select(2, pcall(B.ready)))))

            -- 真实接口是 register_binding + is_down（0.14.10 的 dump 证实）
            -- 0.14.12：按 ModOptionsMenu 的 spec 风格补 type/mod/mod_id，批量试形状
            local MOD, MID = 'DIVIhud', 'local.division_hud'
            local ID = 'local.division_hud.maplook'
            local variants = {
                { tag = 'key/TAB', spec = { type = 'key', default = 'TAB' } },
                { tag = 'binding/TAB', spec = { type = 'binding', default = 'TAB' } },
                { tag = 'key/{key=TAB}', spec = { type = 'key', default = { key = 'TAB' } } },
                { tag = 'key/15', spec = { type = 'key', default = 15 } },
                { tag = 'hotkey/TAB', spec = { type = 'hotkey', default = 'TAB' } },
                { tag = 'no-type/key=TAB', spec = { key = 'TAB' } },
                { tag = 'no-type/default=TAB', spec = { default = 'TAB' } },
            }
            local handle = nil
            for _, v in ipairs(variants) do
                local spec = v.spec
                spec.label = spec.label or '开图时收起 HUD'
                spec.mod = spec.mod or MOD
                spec.mod_id = spec.mod_id or MID
                spec.description = spec.description or '打开战术地图时把 HUD 收起，关掉后恢复'
                local ok, a, b = pcall(B.register_binding, ID, spec)
                log(string.format('bind %s -> ok=%s a=%s b=%s',
                    v.tag, tostring(ok), tostring(a), tostring(b)))
                if ok and a ~= nil and a ~= false then handle = a; break end
            end
            S.bind_handle = handle
            log('bind: handle=' .. tostring(handle))

            -- is_down 是不是也能直接吃键名？试一次，结果只写日志
            local okn, vn = pcall(B.is_down, 'TAB')
            log(string.format('bind: is_down("TAB") -> ok=%s v=%s', tostring(okn), tostring(vn)))
        end)
        end
    end)

    M.attach()
    log('enabled', true)
end

function M.on_update(_, dt)
    S.on_update_seen = true
    -- 2.8.10 (A-6 fix): Only run gentle incremental GC while enabled, in mission, and UI closed.
    -- Never trigger full STW collectgarbage('collect') during ship idle or scene transitions.
    if S.enabled and S.in_mission == true and not S.ui_open and type(collectgarbage) == 'function' then
        local now = S.now or 0
        if (S.gc_t or 0) <= now then
            S.gc_t = now + 0.5
            pcall(collectgarbage, 'step', 600)
        end
    end
    maybe_register()
    -- 0.14.0：不再静默吞异常。以前 pcall(tick, dt) 连错误都丢掉，
    -- 表现是「日志看着正常，但一帧都没画」，只能靠猜。
    local ok, err = pcall(tick, dt)
    if not ok then
        S.tick_err = (S.tick_err or 0) + 1
        if S.tick_err <= 3 or (S.tick_err % 600) == 0 then
            log(string.format('tick error #%d: %s', S.tick_err, tostring(err)), S.tick_err == 1)
        end
    end
end

function M.on_disable()
    if type(Cue.set_mission_active) == 'function' then Cue.set_mission_active(false, false) end
    Cue.release()
    S.enabled = false
    S.in_mission, S.landed = false, false
    S.hud_world, S.hud_world_t = nil, nil
    S.mission_t_check, S.mission_fail_n, S._ship_gate_cleared = nil, 0, false
    M._clear_cam_cache()
    M.reset_mission_state()
    if RenderM3 then pcall(RenderM3.reset) end
    M.detach_subs()
    if type(M.wm_reset) == 'function' then pcall(M.wm_reset) end
    S.q = nil
    S.q_idx = nil
    S.incoming = {}
    S.boosters = nil
    log('disabled', true)
end

-- 兼容：MDL3 没有调用 on_update 时走游戏 update
local prev_update = rawget(_G, 'update')
rawset(_G, 'update', function(dt, ...)
    local a, b, c, d = nil, nil, nil, nil
    if type(prev_update) == 'function' then
        a, b, c, d = prev_update(dt, ...)
    end
    if S.enabled and not S.on_update_seen then
        maybe_register()
        pcall(tick, dt)
    end
    return a, b, c, d
end)

pcall(register_settings)
log('Division HUD ' .. M.version .. ' loaded')

return M

