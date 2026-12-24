-- DIVIhud 2.6.3: Restrained etched frosted glass waist panel, crisp 5|5|5 15-seg 150HP bar,
-- 3 nearest POI distances, 2 nearest POI icons, TD2 grenade/stim tiles, big centered ready icons.
local Waist = {}
do
    local glyphs = --[[glyph_metrics]] {}
    local image_root = 'mods/local/division_hud/img/'

    -- Sampled TD2 palette tokens
    local TD2_BG_SLATE = { 36, 38, 38 }
    local TD2_HAIRLINE = { 228, 232, 234 }
    local TD2_ORANGE = { 242, 142, 23 }
    local TD2_ORANGE_LINE = { 239, 154, 45 }
    local TD2_WHITE = { 255, 255, 255 }
    local TD2_STIM_BLUE = { 100, 200, 240 }
    local TD2_SQUAD_CYAN = { 154, 221, 235 }
    local TD2_BREAK_RED = { 208, 48, 38 }
    local INK = TD2_WHITE
    local SILVER = { 196, 202, 204 }
    local DIM = { 148, 154, 156 }
    local EDGE = TD2_HAIRLINE
    local DARK = { 14, 16, 16 }
    local ORANGE = TD2_ORANGE
    local AMBER = { 255, 207, 103 }
    local RED = TD2_BREAK_RED
    local SPACE, TRACKING = 0.27, 0.012
    local floor, min, max, abs, exp = math.floor, math.min, math.max, math.abs, math.exp

    local function clamp(value, low, high)
        return max(low, min(high, value))
    end

    local function number(value)
        local n = tonumber(value)
        if n and n == n and abs(n) < math.huge then return n end
    end

    local function round(value)
        return floor(value + 0.5)
    end

    local function tint(a, b, mix)
        mix = clamp(mix, 0, 1)
        return { round(a[1] + (b[1] - a[1]) * mix),
            round(a[2] + (b[2] - a[2]) * mix), round(a[3] + (b[3] - a[3]) * mix) }
    end

    local function image(canvas, name, x, y, w, h, color, alpha)
        canvas:image(image_root .. name, x, y, w, h, { color = col(color or INK, alpha) })
        M3.ri, M3.pri = M3.ri + 1, M3.pri + 1
    end

    local function glyph_at(str, i)
        local id = str:byte(i)
        if id == 194 and str:byte(i + 1) == 176 then return glyphs[176], 2 end
        return glyphs[id], 1
    end

    local function glyph_width(str)
        local width, i = 0, 1
        while i <= #str do
            local g, step = glyph_at(str, i)
            if not g and str:byte(i) ~= 32 then return nil end
            width = width + (g and g[1] or SPACE) + TRACKING
            i = i + step
        end
        return max(0, width - TRACKING)
    end

    local SHADOW_INK = { 8, 10, 14 }
    local function draw_glyph_text(canvas, str, x, y, height, color, align, alpha, max_width, shadow)
        str = tostring(str or '')
        local width = glyph_width(str)
        if not width then
            local size = max_width and fit_size(str, height, max_width, height) or height
            text(str, x, y, size, color, alpha, align)
            return
        end
        if width == 0 then return end
        if max_width then height = min(height, max_width / width) end
        if align == 'center' then x = x - width * height * 0.5
        elseif align == 'right' then x = x - width * height end
        local sx0 = x
        local sa = shadow and floor((alpha or 255) * 0.72) or 0
        local i = 1
        while i <= #str do
            local g, step = glyph_at(str, i)
            if g then
                if sa > 0 then
                    image(canvas, g[2], sx0 + 1, y + 1, g[1] * height, height, SHADOW_INK, sa)
                end
                image(canvas, g[2], sx0, y, g[1] * height, height, color, alpha)
            end
            sx0 = sx0 + ((g and g[1] or SPACE) + TRACKING) * height
            i = i + step
        end
    end

    function Waist.glyph(str, x, y, height, color, alpha, align, max_width, shadow)
        draw_glyph_text(M3.canvas, str, x, y, height, color, align, alpha, max_width, shadow)
    end

    function Waist.glyph_width(str, height)
        return (glyph_width(str) or 0) * height
    end

    local function fill(x, y, w, h, color, alpha)
        rect(x, y, max(1, w), h, color, w > 0 and alpha or 0)
    end

    -- 2.8.2: Ultra-smooth feathered glass sheen across continuous white backpack rail (zero hard-edged grey brick).
    local function pack_shimmer(x, y, w, h, start_at, now, recharging, fill_w)
        local active_w = fill_w or 0
        if CFG.reduce_motion or active_w < 14 then
            Materials.paint('td2_pack_sheen', x, y, 1, h, TD2_WHITE, 0)
            return
        end
        local age, dur
        if start_at and now >= start_at and (now - start_at) < 0.72 then
            age, dur = now - start_at, 0.72
        elseif recharging then
            age, dur = now % 2.10, 0.72
        else
            age, dur = now % 4.20, 0.72
        end
        if age >= dur then
            Materials.paint('td2_pack_sheen', x, y, 1, h, TD2_WHITE, 0)
            return
        end
        local k = age / dur
        local ease_k = k < 0.5 and (2 * k * k) or (1 - (-2 * k + 2) ^ 2 / 2)
        local band_w = clamp(w * 0.28, 36 * M3.s, 84 * M3.s)
        local sx = x + (active_w + band_w) * ease_k - band_w
        local env = 1 - abs(k * 2 - 1) ^ 1.7
        local lx = max(x, sx)
        local rx = min(x + active_w, sx + band_w)
        if rx > lx then
            Materials.paint('td2_pack_sheen', lx, y - 0.5 * M3.s, max(1, rx - lx), h + M3.s,
                { 226, 244, 255 }, floor(225 * env))
        else
            Materials.paint('td2_pack_sheen', x, y, 1, h, TD2_WHITE, 0)
        end
    end

    local function shimmer(x, y, w, h, start_at, now, color)
        if not start_at or (CFG.reduce_motion) then return end
        local age = now - start_at
        if age < 0 or age >= 0.30 then return end
        local k = age / 0.30
        local tail = min(w * 0.65, 36 * M3.s)
        local sx = x + (w + tail) * k - tail
        local lx = max(x, sx)
        local rx = min(x + w, sx + tail)
        if rx > lx then
            local a = (1 - abs(k * 2 - 1)) * 185
            Materials.paint('etch_sweep', lx, y, rx - lx, h, color or TD2_WHITE, a)
        end
    end

    local function motion(state, now, base_x, base_y)
        local fmode = CFG.follow_mode or 'world'
        if CFG.reduce_motion or fmode == 'locked' then return 0, 0, 0, 0 end
        local m = M3.waist_motion
        if not m or m.avatar ~= state.avatar or now < m.time or now - m.time > 0.35 then
            m = { time = now, avatar = state.avatar, x = 0, y = 0, recoil = 0,
                aim = 0, px_off = 0, py_off = 0,
                wx_a = 0, wy_a = 0, sx_a = 0, sy_a = 0,
                sample_x = 0, sample_y = 0, sample_at = -math.huge }
            M3.waist_motion = m
        end
        local dt = max(0, min(0.25, now - m.time))
        m.time = now
        local pos, forward = state.position, state.forward
        local px, py, pz, fx, fy, fz
        if type(pos) == 'table' then px, py, pz = number(pos.x), number(pos.y), number(pos.z) end
        if type(forward) == 'table' then fx, fy, fz = number(forward.x), number(forward.y), number(forward.z) end
        local tx, ty = 0, 0
        if dt > 0 then
            if fx and fy and fz and m.fx then
                -- Livelier turning & pitch inertia (time-independent damping)
                tx = clamp((m.fx * fy - m.fy * fx) / dt * 11.5, -24, 24)
                ty = clamp((fz - m.fz) / dt * -12.0, -16, 16)
            end
            if px and py and pz and m.px then
                local dx, dy = (px - m.px) / dt, (py - m.py) / dt
                local speed = math.sqrt(dx * dx + dy * dy)
                if speed < 18 then
                    if fx and fy then tx = tx + clamp((fx * dy - fy * dx) * -2.8, -16, 16) end
                    ty = ty + clamp((m.pz - pz) / dt * 2.8, -10, 10)
                    ty = ty + math.sin(now * 11.5) * min(speed * 0.65, 5.0)
                end
            end
        end
        m.px, m.py, m.pz, m.fx, m.fy, m.fz = px, py, pz, fx, fy, fz
        local mode, amount = 'rounds', number(state.rounds)
        if state.ammo_type == 'heat' and type(state.heat) == 'table' then
            mode, amount = 'heat', number(state.heat.frac)
        elseif state.ammo_fed_kind == 'belt' or state.ammo_fed_kind == 'pack' then
            mode, amount = state.ammo_fed_kind, number(state.backpack_ammo)
        end
        m.recoil = m.recoil * exp(-15 * dt)
        if amount and m.amount and state.weapon and m.weapon == state.weapon and mode == m.mode then
            local shot = mode == 'heat' and amount > m.amount + 0.012
                or mode ~= 'heat' and amount < m.amount
            if shot then m.recoil = min(8.5, m.recoil + 4.0) end
        end
        m.weapon, m.mode, m.amount = state.weapon, mode, amount
        if state.body_x and state.body_y then
            local bx, by = state.body_x * M3.px, state.body_y * M3.py
            m.bx, m.by = m.bx or bx, m.by or by
            tx = tx + clamp((bx - m.bx) * 0.30, -24, 24)
            ty = ty + clamp((by - m.by) * 0.22, -16, 16)
            local k = 1 - exp(-dt * 3.2)
            m.bx, m.by = m.bx + (bx - m.bx) * k, m.by + (by - m.by) * k
        else
            m.bx, m.by = nil, nil
        end
        -- Crisp ADS/aiming ease shift (AIM_EASE = 0.12)
        local aim_target = state.aiming and 1 or 0
        local aim_k = 1 - exp(-dt / 0.12)
        m.aim = m.aim + (aim_target - m.aim) * aim_k
        tx = tx - m.aim * 12
        ty = ty + m.aim * 5

        -- World-anchor bone follow (backpack / spine3 / spine2) with steady anti-jitter damping.
        local world_dx, world_dy = 0, 0
        if fmode == 'world' and base_x and base_y then
            local wax, way = number(state.world_anchor_x), number(state.world_anchor_y)
            if wax and way then
                local raw_dx = clamp(wax * M3.px - base_x, -110 * M3.s, 110 * M3.s)
                local raw_dy = clamp(way * M3.py - base_y, -78 * M3.s, 78 * M3.s)
                local steady_k = 1 - exp(-dt / 0.30)
                m.sx_a = m.sx_a + (raw_dx - m.sx_a) * steady_k
                m.sy_a = m.sy_a + (raw_dy - m.sy_a) * steady_k
                local follow_k = 1 - exp(-dt / 0.055)
                m.wx_a = m.wx_a + (m.sx_a - m.wx_a) * follow_k
                m.wy_a = m.wy_a + (m.sy_a - m.wy_a) * follow_k
                world_dx, world_dy = m.wx_a * (1 - m.aim * 0.45), m.wy_a * (1 - m.aim * 0.45)
            else
                local decay_k = 1 - exp(-dt / 0.18)
                m.wx_a, m.wy_a = m.wx_a * (1 - decay_k), m.wy_a * (1 - decay_k)
                m.sx_a, m.sy_a = m.sx_a * (1 - decay_k), m.sy_a * (1 - decay_k)
                world_dx, world_dy = m.wx_a, m.wy_a
            end
        end

        local weight = 1 - exp(-dt / 0.060)
        m.x = m.x + (clamp(tx, -30, 30) - m.x) * weight
        m.y = m.y + (clamp(ty - m.recoil, -20, 20) - m.y) * weight

        -- Clear 2-4px foreground vs backplate holographic micro-parallax
        local par_k = 1 - exp(-dt / 0.085)
        m.px_off = m.px_off + (clamp((m.x + world_dx * 0.12) * 0.14, -4.0, 4.0) - m.px_off) * par_k
        m.py_off = m.py_off + (clamp((m.y + world_dy * 0.12) * 0.14, -3.0, 3.0) - m.py_off) * par_k

        local F = CFG.follow
        local dx, dy = 0, 0
        if F and F.enabled ~= false then
            local ax = number(state.cross_x) or number(state.anchor_x)
            local ay = number(state.cross_y) or number(state.anchor_y)
            local limit = abs(F.max_px or 72)
            local k = F.k or 0
            if ax and ay then
                dx = clamp((ax * M3.px - M3.sw * 0.5) * k, -limit, limit)
                dy = clamp((ay * M3.py - M3.sh * 0.5) * k, -limit, limit)
            end
        end
        local strength = CFG.waist_motion and clamp(number(CFG.waist_strength) or 1.0, 0, 1.8) or 0
        if strength ~= m.strength or now - m.sample_at >= 1 / 60 then
            m.sample_x = round(dx + (world_dx + m.x * M3.s) * strength)
            m.sample_y = round(dy + (world_dy + m.y * M3.s) * strength)
            m.sample_at, m.strength = now, strength
        end
        return m.sample_x, m.sample_y, round(m.px_off * strength * M3.s), round(m.py_off * strength * M3.s)
    end

    function Waist.layout(state)
        local g = M3.LAY or {}
        M3.LAY = g
        local s = M3.s
        local S = CFG.strat
        local listed = state.stratagems or {}
        local count = max(1, S.count or 4)
        local shown = S.enabled ~= false and min(#listed, S.max or 4) or 0
        local has_strat = S.enabled ~= false
        local swapped = has_strat and CFG.swap_health_strat
        local has_mode = CFG.wm_card ~= false and (state.wm_mode or state.wm_ammo or state.wm_zero)
        local has_pack = (type(state.pack_bar) == 'table' and number(state.pack_bar.fill) ~= nil)
            or (type(state.backpack) == 'table' and number(state.backpack.count) ~= nil)

        local total_w = 278 * s
        local ammo_w = 84 * s
        local dist_w = 44 * s
        local grid_w = total_w - ammo_w - dist_w -- 150 * s
        local body_h = 64 * s

        local pack_h = has_pack and 4.5 * s or 0
        local hp_h = 11.5 * s
        local stam_h = 2.5 * s
        local top_pad = has_pack and 10 * s or 3.0 * s
        local top_stack_h = top_pad + hp_h + 3.0 * s + stam_h + 4.0 * s

        local rows = has_strat and max(1, math.ceil(shown / count)) or 0
        local slot_w = (total_w - (count - 1) * 6 * s) / count
        local slot_h = 38 * s
        local strat_block_h = has_strat and (5 * s + rows * slot_h + (rows - 1) * 4 * s) or 0
        local panel_h = top_stack_h + body_h + strat_block_h

        local base_x = M3.sw * (0.5 + (CFG.layout.cluster_fx or 0.076)) + (CFG.hud_off_x or 0)
        local base_y = M3.sh * 0.5 + 14 * s + (CFG.hud_off_y or 0)
        local wx, wy, par_x, par_y = motion(state, number(state.now) or 0, base_x, base_y)
        local x = base_x + wx
        local y = base_y + wy
        x = clamp(x, 5, max(5, M3.sw - total_w - 5))
        y = clamp(y, (has_mode and 38 * s or 5), max(40 * s, M3.sh - panel_h - 16 * s))

        g.x, g.y, g.s = x, y, s
        g.par_x, g.par_y = par_x or 0, par_y or 0
        g.total_w, g.ammo_w, g.dist_w, g.grid_w = total_w, ammo_w, dist_w, grid_w
        g.rx, g.rw = x + ammo_w, total_w - ammo_w
        g.h = panel_h
        g.mode, g.pack, g.has_strat, g.shown, g.count = has_mode, has_pack, has_strat, shown, count
        g.pack_y = y + 2.5 * s
        g.health_y = y + top_pad
        g.stam_y = g.health_y + hp_h + 3.0 * s
        g.bar_x, g.bar_w = x + 6 * s, total_w - 12 * s
        g.hp_h, g.stam_h = hp_h, stam_h
        local _ = pack_h

        if swapped then
            g.strat_y = y + top_stack_h
            g.body_y = g.strat_y + strat_block_h
        else
            g.body_y = y + top_stack_h
            g.strat_y = g.body_y + body_h + 5 * s
        end
        g.body_h = body_h
        g.dist_x = x + ammo_w
        g.grid_x = x + ammo_w + dist_w
        g.util_y = g.body_y + body_h * 0.5
        g.util_h = body_h * 0.5
        g.slot, g.slot_h, g.gap = slot_w, slot_h, 6 * s
        g.slots_x = x
        g.bottom = y + panel_h
        return g
    end

    local function health(state, g)
        local H, s = CFG.health, g.s
        local now = state.now or 0
        local fraction = clamp(number(state.health) or 0, 0, 1)
        local h = M3.waist_health
        if not h or h.avatar ~= state.avatar or now < h.time then
            h = { trail = fraction, last = fraction, hold = now, time = now, avatar = state.avatar }
            M3.waist_health = h
        end
        if fraction > h.last then
            h.trail, h.hold, h.burst = fraction, now, nil
        elseif fraction < h.last - 0.001 then
            if not h.burst or now > h.hold + 0.18 then h.burst = now end
            h.hold = min(now + (H.trail_hold or 0.16), h.burst + 0.30)
        end
        local dt = max(0, now - max(h.time, h.hold))
        local decay = (H.trail_decay or 0.8) * 5
        local trail = fraction + max(0, h.trail - fraction) * exp(-decay * dt)
        if trail - fraction < 0.004 then trail = fraction end
        h.trail, h.last, h.time = trail, fraction, now

        local fx = M3.effects
        local band = Motion.band(fraction)
        local bar_color = TD2_WHITE
        if fx and fx.stim_alpha and fx.stim_alpha > 0 then
            bar_color = tint(TD2_WHITE, TD2_STIM_BLUE, fx.stim_alpha)
        elseif band == 2 then
            bar_color = TD2_BREAK_RED
        elseif band == 1 then
            bar_color = AMBER
        end
        if fx and fx.hit_flash and (now - fx.hit_flash) < 0.085 then
            bar_color = tint(bar_color, band > 0 and TD2_WHITE or TD2_BREAK_RED, 0.65)
        end

        -- 1. Layer 1: Slender continuous white TD2 backpack rail with 1px end-caps (|----   |) + feathered sheen
        if g.pack then
            local pb = type(state.pack_bar) == 'table' and state.pack_bar or nil
            local bp = state.backpack
            local pf, p_low, p_chg
            if pb and number(pb.fill) ~= nil then
                pf = clamp(number(pb.fill), 0, 1)
                p_low = pb.low == true
                p_chg = pb.recharging == true
            else
                local cnt, bmax = number(bp and bp.count) or 0, number(bp and bp.max) or 0
                pf = bmax > 0 and clamp(cnt / bmax, 0, 1) or 0
                p_low = pf <= 0.31
                p_chg = false
            end
            local p_h = 3.2 * s
            local p_y = g.pack_y + 0.9 * s
            local fill_w = g.bar_w * pf
            local p_col = p_low and TD2_BREAK_RED or TD2_WHITE
            local cap_w = max(1, s)
            local cap_h = p_h + 3.4 * s
            local cap_y = p_y - 1.7 * s
            rect(g.bar_x, p_y, g.bar_w, p_h, DARK, 108)
            rect(g.bar_x, p_y, max(1, fill_w), p_h, p_col, fill_w > 0 and 245 or 0)
            rect(g.bar_x - cap_w, cap_y, cap_w, cap_h, p_col, 215)
            rect(g.bar_x + g.bar_w, cap_y, cap_w, cap_h, p_col, 215)
            pack_shimmer(g.bar_x, p_y, g.bar_w, p_h, fx and fx.flash_pack, now, p_chg, fill_w)
        end

        -- 2. Layer 2: Restrained 5|5|5 rectangular 15-segment TD2 health bar (= 150 HP, 10 HP each)
        local count = 15
        local gap = 2.0 * s
        local group_gap = 4.2 * s
        local x, y, w, bh = g.bar_x, g.health_y, g.bar_w, g.hp_h
        local seg_w = (w - 12 * gap - 2 * group_gap) / count
        local trough = { 10, 12, 14 }
        local slot_dark = { 22, 26, 30 }
        local top_gloss = { 238, 246, 255 }
        local end_cap = { 244, 255, 255 }
        rect(x - 1.5 * s, y - 1.5 * s, w + 3 * s, bh + 3 * s, trough, 145)
        -- Slice 1 (P0): Fixed rect count across all 15 segments (alpha=0, w>=1 when empty)
        -- to prevent MDL3 from dropping zero-area rects and rebuilding the ordered canvas.
        for i = 1, count do
            local sx = x + (i - 1) * (seg_w + gap) + floor((i - 1) / 5) * (group_gap - gap)
            local hp = clamp(fraction * count - i + 1, 0, 1)
            local ghost = clamp(trail * count - i + 1, 0, 1)
            local has_ghost = ghost > hp + 0.01
            local has_hp = hp > 0
            local lost_bg = (band > 0 or ghost > hp) and TD2_BREAK_RED or slot_dark
            rect(sx, y, max(1, seg_w), bh, lost_bg, (band > 0 or ghost > hp) and 138 or 158)
            rect(sx + seg_w * hp, y, max(1, seg_w * (ghost - hp)), bh, TD2_WHITE, has_ghost and 238 or 0)
            rect(sx, y, max(1, seg_w * hp), bh, bar_color, has_hp and 248 or 0)
            rect(sx, y, max(1, seg_w * hp), max(1, 1.1 * s), top_gloss, has_hp and 172 or 0)
        end
        local has_cap = fraction > 0.005
        local live_i = has_cap and min(count, math.ceil(fraction * count)) or 1
        local live_sx = x + (live_i - 1) * (seg_w + gap) + floor((live_i - 1) / 5) * (group_gap - gap)
        local cap_x = live_sx + seg_w * clamp(fraction * count - live_i + 1, 0, 1) - 1.5 * s
        rect(clamp(cap_x, x, x + w - 1.5 * s), y - 0.5 * s, max(1.2, 1.5 * s), bh + 1 * s, end_cap, has_cap and 245 or 0)

        -- 3. Layer 3: Stamina-reserved bottom hairline (real stamina / weapon heat / decorative orange rule)
        local st_val = number(state.stamina)
        rect(g.bar_x, g.stam_y, g.bar_w, g.stam_h, DARK, 155)
        if st_val ~= nil then
            fill(g.bar_x, g.stam_y, g.bar_w * clamp(st_val, 0, 1), g.stam_h, TD2_WHITE, 225)
        elseif state.ammo_type == 'heat' and type(state.heat) == 'table' then
            local hf = clamp(number(state.heat.frac) or 0, 0, 1)
            local hc = hf > 0.7 and TD2_BREAK_RED or TD2_ORANGE_LINE
            fill(g.bar_x, g.stam_y, g.bar_w * hf, g.stam_h, hc, 240)
        else
            rect(g.bar_x, g.stam_y, g.bar_w, g.stam_h, TD2_ORANGE_LINE, 235)
        end
    end

    local function ammo_data(state)
        local heat = state.heat
        if state.ammo_type == 'heat' and type(heat) == 'table' then
            local f = clamp(number(heat.frac) or 0, 0, 1)
            local sinks = number(heat.sinks)
            local big = heat.locked and 'LOCK' or (round(f * 100) .. '°C')
            return big, sinks and ('SINK ' .. round(sinks)) or '--', heat.locked and true or false, f
        end
        local fed = state.ammo_fed_kind
        local bpa, bmax = number(state.backpack_ammo), number(state.backpack_max)
        local rounds, cap = number(state.rounds), number(state.capacity)
        if fed == 'belt' or fed == 'pack' then rounds, cap = bpa, bmax end
        local frac = rounds and cap and cap > 0 and clamp(rounds / cap, 0, 1) or nil
        local alert = frac ~= nil and frac <= 0.25
        local big = rounds and tostring(round(rounds)) or '--'
        if fed == 'belt' or fed == 'pack' then
            return big, cap and tostring(round(cap)) or '--', alert, frac
        end
        local mags, magmax = number(state.mags), number(state.mags_max)
        local sub = '--'
        if fed == 'spare' and bpa then
            sub = tostring(round(bpa)) .. (bmax and '/' .. round(bmax) or '')
        elseif mags and (fed == 'spare' or mags ~= 0 or (magmax and magmax ~= 0)) then
            sub = (state.mode == 'mag' and 'x' or '') .. floor(mags)
        end
        return big, sub, alert, frac
    end

    local function each_slot(state, g, draw)
        for i = 1, g.shown do
            local col_i = (i - 1) % g.count
            local row_i = floor((i - 1) / g.count)
            local x = g.slots_x + col_i * (g.slot + g.gap)
            local y = g.strat_y + row_i * (g.slot_h + 4 * g.s)
            draw(x, y, g.slot, g.slot_h, i, state.stratagems[i])
        end
    end

    local function cooldown(info)
        local left, base = number(info.cooldown_left) or 0, number(info.cooldown_base) or 0
        local cooling = not info.ready and left > 0
        local remaining = cooling and (base > 0 and clamp(left / base, 0, 1) or 1) or 0
        return cooling and left or 0, remaining
    end

    -- @terminal

    function Waist.geometry(state, g)
        local x, y, s = g.x, g.y, g.s
        local now = state.now or 0
        local _, _, alert = ammo_data(state)
        local fx = M3.effects
        local hair = max(1, s * 0.9)

        -- Cold-neutral dark charcoal etched glass slab (sharp TD2 silhouette + 2.5.0 frosted sheen).
        local body_h_all = g.body_y + g.body_h - y
        Materials.paint('td2_body', x, y, g.total_w, body_h_all, TD2_WHITE, 255)
        -- Restrained holographic micro-scanline sheen (ultra-low alpha <= 12, never dulls text)
        local sl_step = max(3, floor(4 * s))
        for sy_off = 2, floor(body_h_all - 2), sl_step do
            rect(x + 1, y + sy_off, g.total_w - 2, 1, TD2_WHITE, 9)
        end
        Materials.soft('mist_array', g.grid_x, g.body_y, g.grid_w, g.body_h, TD2_SQUAD_CYAN, 36)
        rect(x, y, g.total_w, hair, TD2_HAIRLINE, 215)
        -- Left & right upper micro-ticks echoing TD2 crisp frame alignment.
        rect(x, y, hair, 5 * s, TD2_HAIRLINE, 195)
        rect(x + g.total_w - hair, y, hair, 5 * s, TD2_HAIRLINE, 195)
        if fx and fx.low then
            Materials.soft('mist_light', g.bar_x - 8 * s, g.health_y - 16 * s, g.bar_w + 16 * s, 44 * s,
                fx.critical and RED or AMBER, fx.critical and 86 or 48)
        end

        -- Top 3-layer bar stack (pack / 15-seg 150HP / stamina-reserved)
        health(state, g)

        -- Low ammo / overheated lock: entire ammo tile flips solid TD2 orange.
        if alert then
            rect(x + 2 * s, g.body_y + 2 * s, g.ammo_w - 4 * s, g.body_h - 4 * s, TD2_ORANGE, 240)
        end
        shimmer(x + 2 * s, g.body_y + 2 * s, g.ammo_w - 4 * s, g.body_h - 4 * s,
            fx and fx.flash_ammo, now, TD2_WHITE)

        -- Internal 1px vertical & horizontal hairlines.
        rect(g.dist_x, g.body_y + 5 * s, hair, g.body_h - 10 * s, TD2_HAIRLINE, 72)
        rect(g.grid_x, g.body_y + 5 * s, hair, g.body_h - 10 * s, TD2_HAIRLINE, 72)
        rect(g.grid_x + 4 * s, g.util_y, g.grid_w - 8 * s, hair, TD2_HAIRLINE, 62)
        rect(g.grid_x + g.grid_w * 0.5, g.body_y + 5 * s, hair, g.body_h - 10 * s, TD2_HAIRLINE, 48)

        -- Middle distance list highlight on nearest < 80m POI.
        local near_list = state.nearest_places or {}
        if near_list[1] and (near_list[1].dist or 999) < 80 then
            rect(g.dist_x + 4 * s, g.body_y + 6 * s, g.dist_w - 8 * s, 16 * s, TD2_ORANGE, 195)
        end

        -- Right 2x2 grid upper row: 2 nearest POI icons (+ soft landing pulse when Hologram closes).
        local cell_w = g.grid_w * 0.5
        local upper_h = g.body_h * 0.5
        local land_age = M3.poi_land_at and (now - M3.poi_land_at) or nil
        for i = 1, 2 do
            local cx = g.grid_x + (i - 1) * cell_w
            local p = near_list[i]
            if i == 1 and land_age and land_age >= 0 and land_age < 0.35 then
                local a = 150 * (1 - Motion.ease(land_age / 0.35))
                rect(cx + 2 * s, g.body_y + 2 * s, cell_w - 4 * s, upper_h - 4 * s, TD2_ORANGE, a)
            end
            if p and p.icon then
                image(M3.canvas, p.icon, cx + 6 * s, g.body_y + (upper_h - 20 * s) * 0.5,
                    20 * s, 20 * s, i == 1 and TD2_ORANGE or TD2_WHITE, 235)
            end
        end

        -- Right 2x2 grid lower row: TD2 grenade & shield-cross stim icons (+ refill shimmer).
        local lower_y = g.util_y
        local lower_h = g.util_h
        local stim_tint = (fx and fx.stim_alpha and fx.stim_alpha > 0)
            and tint(TD2_WHITE, TD2_STIM_BLUE, fx.stim_alpha) or TD2_WHITE
        image(M3.canvas, 'icon_grenade', g.grid_x + 8 * s, lower_y + (lower_h - 19 * s) * 0.5,
            19 * s, 19 * s, TD2_WHITE, 240)
        image(M3.canvas, 'icon_stim', g.grid_x + cell_w + 8 * s, lower_y + (lower_h - 19 * s) * 0.5,
            19 * s, 19 * s, stim_tint, 245)
        shimmer(g.grid_x + 2 * s, lower_y + 2 * s, cell_w - 4 * s, lower_h - 4 * s,
            fx and fx.flash_grenade, now, TD2_WHITE)
        shimmer(g.grid_x + cell_w + 2 * s, lower_y + 2 * s, cell_w - 4 * s, lower_h - 4 * s,
            fx and fx.flash_stim, now, TD2_STIM_BLUE)

        -- Weapon mode card above waist (cold etched charcoal glass strip).
        if g.mode then
            local mh = 30 * s
            local my = y - mh - 5 * s
            Materials.paint('td2_slot', x, my, g.ammo_w, mh, TD2_WHITE, 255)
            rect(x, my, g.ammo_w, hair, TD2_HAIRLINE, 188)
        end

        -- Bottom row: 4 stratagem tiles (big centered icon when ready; left icon + timer when cooling/calling).
        M3.strat_shown = g.shown
        each_slot(state, g, function(sx, sy, sw, sh, index, info)
            local cd = cooldown(info)
            local sfx = fx and fx.slots and fx.slots[index]
            local exhausted = not info.unlimited and info.uses == 0
            local ready = ((sfx and sfx.ready) or (not sfx and info.ready)) and not exhausted
            local calling = sfx and sfx.eta ~= nil
            local is_ready_idle = ready and not calling and not exhausted and cd <= 0
            Materials.paint('td2_slot', sx, sy, sw, sh, TD2_WHITE, 255)
            rect(sx, sy, sw, hair, TD2_HAIRLINE, ready and 168 or 78)
            local icon = info.icon
            if icon == nil then icon = StratagemIcons.resolve(info) end
            if icon then
                if is_ready_idle then
                    local icon_sz = min(31 * s, sh - 6 * s)
                    image(M3.canvas, icon, sx + (sw - icon_sz) * 0.5, sy + (sh - icon_sz) * 0.5 - 1 * s,
                        icon_sz, icon_sz, TD2_WHITE, 255)
                else
                    local icon_sz = min(24 * s, sh - 8 * s)
                    image(M3.canvas, icon, sx + 4.5 * s, sy + (sh - icon_sz) * 0.5,
                        icon_sz, icon_sz, TD2_WHITE, calling and 255 or 182)
                end
            end
            terminal_slot(sx, sy, sw, sh, s, info, sfx, state.now,
                state.pips and state.pips[info.type])
        end)

        if fx then terminal_health(g, state, fx) end
    end

    function Waist.labels(state, g)
        local x, y, s = g.x + (g.par_x or 0), g.y + (g.par_y or 0), g.s
        local now = state.now or 0
        local fx = M3.effects
        local big, sub, alert = ammo_data(state)
        local glyph = Waist.glyph
        local body_y = g.body_y + (g.par_y or 0)
        local dist_x = g.dist_x + (g.par_x or 0)
        local grid_x = g.grid_x + (g.par_x or 0)
        local util_y = g.util_y + (g.par_y or 0)

        -- Left tile: big Borda ammo readout with crisp recoil micro-kick + sub reserve.
        local kick = (fx and fx.shot_kick or 0) * 2.8 * s
        local digit_h = max(16, min(38, (CFG.ammo.big_size or 38) * 0.96)) * s
        local main_col = TD2_WHITE
        readout(big, x + g.ammo_w - 8 * s, body_y + 7 * s - kick, digit_h, g.ammo_w - 14 * s, main_col)
        local sub_col = alert and TD2_WHITE or SILVER
        glyph(sub, x + g.ammo_w - 8 * s, body_y + 42 * s, min(17, CFG.ammo.sub_size or 16) * s,
            sub_col, alert and 245 or 215, 'right', g.ammo_w - 14 * s, true)

        -- Weapon mode card labels
        if g.mode then
            local my = y - 35 * s
            local cx = x + g.ammo_w * 0.5
            local top = state.wm_mode or '--'
            local bot = state.wm_ammo or state.wm_zero or '--'
            if state.wm_ammo and state.wm_zero then bot = state.wm_ammo .. ' ' .. state.wm_zero end
            glyph(top, cx, my + 2 * s, 12 * s, TD2_WHITE, 245, 'center', g.ammo_w - 8 * s, true)
            glyph(bot, cx, my + 16 * s, 10.5 * s, SILVER, 225, 'center', g.ammo_w - 8 * s, true)
        end

        -- Middle column: 3 nearest POI distances (meters) with crisp 1px dark backing shadow
        local near_list = state.nearest_places or {}
        for i = 1, 3 do
            local p = near_list[i]
            local dy = body_y + 6 * s + (i - 1) * 18 * s
            local txt = p and p.dist and tostring(p.dist) or '--'
            glyph(txt, dist_x + g.dist_w * 0.5, dy + 1 * s, 13.5 * s,
                (i == 1 and p and (p.dist or 999) < 80) and TD2_WHITE or (p and INK or DIM),
                p and 255 or 145, 'center', g.dist_w - 6 * s, true)
        end

        -- Right 2x2 upper row: short tags for 2 nearest POIs (crisp Borda Medium + shadow)
        local cell_w = g.grid_w * 0.5
        for i = 1, 2 do
            local p = near_list[i]
            local cx = grid_x + (i - 1) * cell_w
            local tag = p and (p.tag or 'POI') or '--'
            glyph(tag, cx + cell_w - 5 * s, body_y + 10 * s, 11.5 * s,
                p and (i == 1 and TD2_ORANGE or INK) or DIM, p and 252 or 125, 'right', cell_w - 28 * s, true)
        end

        -- Right 2x2 lower row: zero-padded grenade & stim counts (01 / 04)
        local lower_y, lower_h = util_y, g.util_h
        local g_cnt = floor(number(state.grenades) or 0)
        local s_cnt = floor(number(state.stims) or 0)
        local cnt_sz = min(20, CFG.util.count_size or 19) * s
        glyph(string.format('%02d', max(0, g_cnt)), grid_x + cell_w - 6 * s, lower_y + (lower_h - cnt_sz) * 0.5,
            cnt_sz, g_cnt == 0 and AMBER or TD2_WHITE, 255, 'right', cell_w - 31 * s, true)
        glyph(string.format('%02d', max(0, s_cnt)), grid_x + g.grid_w - 6 * s, lower_y + (lower_h - cnt_sz) * 0.5,
            cnt_sz, s_cnt == 0 and AMBER or ((fx and fx.stim_alpha and fx.stim_alpha > 0) and TD2_STIM_BLUE or TD2_WHITE),
            255, 'right', cell_w - 31 * s, true)

        -- Bottom row: stratagem cooldown / call-in ETA digits (NO 'RDY' text on ready tiles!)
        each_slot(state, g, function(sx, sy, sw, sh, index, info)
            local cd = cooldown(info)
            local sfx = fx and fx.slots and fx.slots[index]
            local eta = sfx and sfx.eta
            local exhausted = info.uses == 0 and not info.unlimited
            if info.icon == false then
                glyph('--', sx + sw * 0.5, sy + (sh - 12 * s) * 0.5, 12 * s, SILVER, 230, 'center', nil, true)
            end
            if eta then
                local txt = string.format('%.1f', max(0.1, eta - now))
                glyph(txt, sx + sw - 5 * s, sy + (sh - 15 * s) * 0.5, 15 * s, AMBER, 255, 'right', sw - 33 * s, true)
            elseif cd > 0 and not exhausted then
                glyph(string.format('%02d', math.ceil(cd)), sx + sw - 5 * s, sy + (sh - 16 * s) * 0.5,
                    16 * s, TD2_WHITE, 255, 'right', sw - 33 * s, true)
            elseif exhausted then
                glyph('00', sx + sw - 5 * s, sy + (sh - 13 * s) * 0.5, 13 * s, DIM, 210, 'right', sw - 33 * s, true)
            end
        end)
    end
end
