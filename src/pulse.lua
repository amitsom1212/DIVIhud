-- DIVIhud 2.8.2 (MITNC-1.0 clean-room, pure Lua 5.1, zero FFI).
-- Dual-wave amber pulse scan (pure 2D MDL3.gui), Fig.2 4-corner enemy lock brackets +
-- crisp 1px vertical stems + overhead carets (max 8), and 2.6.3 frosted crimson threat banner.
-- Attached to M3.pulse to keep zero additional top-level locals inside the main Lua 5.1 chunk.
M3.pulse = {}
do
    local Pulse = M3.pulse
    local floor, min, max, abs, sqrt = math.floor, math.min, math.max, math.abs, math.sqrt

    local PULSE_ORANGE = { 216, 100, 42 }   -- #D8642A primary wave
    local PULSE_AMBER  = { 242, 162, 74 }   -- warm amber secondary wave
    local BANNER_TINT  = { 178, 44, 46 }    -- restrained crimson tint over frosted td2_body glass
    local BANNER_TEXT  = { 253, 245, 230 }  -- #FDF5E6
    local TIER_RED     = { 208, 69, 62 }    -- #D0453E normal (tier 1-2)
    local TIER_PURPLE  = { 155, 107, 232 }  -- #9B6BE8 elite (tier 3)
    local TIER_GOLD    = { 229, 184, 66 }   -- #E5B842 heavy / boss (tier 4-5)
    local DARK         = { 10, 12, 16 }
    local WHITE        = { 255, 255, 255 }

    Pulse.WAVE_DUR = 0.92
    Pulse.BANNER_IN = 0.25
    Pulse.BANNER_HOLD = 4.80
    Pulse.BANNER_OUT = 0.45
    Pulse.COOLDOWN = 15.0
    Pulse.BURST_DUR = 3.0
    Pulse.MAX_MARKERS = 8

    local st = {
        wave_t0 = nil,
        banner_t0 = nil,
        banner_count = 0,
        last_trigger = -999,
        burst_until = -999,
        rate_active = false,
        entities = {},
        ent_n = 0,
        marks = nil,
        last_poll = -999,
        me_pos = nil,
    }

    function Pulse.reset()
        st.wave_t0 = nil
        st.banner_t0 = nil
        st.banner_count = 0
        st.last_trigger = -999
        st.burst_until = -999
        st.rate_active = false
        st.ent_n = 0
        st.marks = nil
        st.last_poll = -999
        st.me_pos = nil
        for i = #st.entities, 1, -1 do st.entities[i] = nil end
        if M3.scan3d and type(M3.scan3d.stop) == 'function' then
            pcall(M3.scan3d.stop)
        end
    end

    function Pulse.state()
        return st
    end

    function Pulse.enemy_tier(e)
        if type(e) ~= 'table' then return 1 end
        local t = tonumber(e.tier)
        if t and t >= 1 then return floor(min(5, t)) end
        local mh = tonumber(e.max_health) or tonumber(e.max) or 0
        if mh >= 2500 then return 5
        elseif mh >= 1000 then return 4
        elseif mh >= 600 then return 3
        elseif mh >= 250 then return 2 end
        return 1
    end

    local function tier_color(tier)
        if tier >= 4 then return TIER_GOLD
        elseif tier == 3 then return TIER_PURPLE end
        return TIER_RED
    end

    local function fire(now, count, silent)
        now = tonumber(now) or 0
        count = max(0, min(99, floor(tonumber(count) or st.ent_n or 0)))
        st.last_trigger = now
        st.wave_t0 = now
        st.banner_t0 = now
        st.banner_count = count
        st.burst_until = now + Pulse.BURST_DUR
        if M3.scan3d and type(M3.scan3d.start) == 'function' then
            pcall(M3.scan3d.start, now, st.me_pos)
        end
        if not silent and Cue and type(Cue.on_pulse_scan) == 'function' then
            pcall(Cue.on_pulse_scan, count, now)
        end
        return true
    end

    function Pulse.trigger(now, count, silent)
        now = tonumber(now) or 0
        if now - st.last_trigger < Pulse.COOLDOWN then return false end
        return fire(now, count, silent)
    end

    function Pulse.manual_trigger(now, count, silent)
        return fire(now, count, silent)
    end

    -- Reads D.entities (5Hz baseline, temporary 10Hz burst during scan window) + D.marks()
    function Pulse.poll(d0, me_pos, now, force_burst)
        if CFG.pulse_scan == false then
            if st.rate_active and type(d0) == 'table' and type(d0.set_rate) == 'function' then
                pcall(d0.set_rate, 'entities', nil, 'divihud_pulse')
                st.rate_active = false
            end
            return 0
        end
        now = tonumber(now) or 0
        if type(d0) ~= 'table' or type(d0.entities) ~= 'function' then return 0 end
        local burst = force_burst or (now < st.burst_until)
        local interval = burst and 0.10 or 0.20
        if now - st.last_poll < interval then return st.ent_n end
        st.last_poll = now

        if type(d0.set_rate) == 'function' then
            if burst and not st.rate_active then
                pcall(d0.set_rate, 'entities', 10, 'divihud_pulse')
                st.rate_active = true
            elseif not burst and st.rate_active then
                pcall(d0.set_rate, 'entities', 5, 'divihud_pulse')
                st.rate_active = false
            end
        end

        local mpx = type(me_pos) == 'table' and tonumber(me_pos.x) or nil
        local mpy = type(me_pos) == 'table' and tonumber(me_pos.y) or nil
        local mpz = type(me_pos) == 'table' and tonumber(me_pos.z) or nil
        local ok_cam = (mpx and mpy and mpz)
        if ok_cam then
            st.me_pos = { mpx, mpy, mpz }
        elseif type(st.me_pos) == 'table' then
            mpx, mpy, mpz = tonumber(st.me_pos[1]), tonumber(st.me_pos[2]), tonumber(st.me_pos[3])
        end

        local ok, rows = pcall(d0.entities, {
            kinds = { 'enemy', 'enemy_turret' },
            near = me_pos,
            radius = 60,
            max = 32,
        })
        local n = 0
        if ok and type(rows) == 'table' then
            for i = 1, min(#rows, 32) do
                local r = rows[i]
                if type(r) == 'table' and type(r.position) == 'table' then
                    n = n + 1
                    local dst = st.entities[n]
                    if not dst then dst = {}; st.entities[n] = dst end
                    local ex = tonumber(r.position.x) or 0
                    local ey = tonumber(r.position.y) or 0
                    local ez = tonumber(r.position.z) or 0
                    local mh = tonumber(r.max_health) or tonumber(r.health_max) or 0
                    dst.x, dst.y, dst.z = ex, ey, ez
                    dst.kind = r.kind
                    dst.name = r.name
                    dst.max_health = mh
                    dst.tier = (mh >= 2500 and 5) or (mh >= 1000 and 4) or (mh >= 600 and 3) or 1
                    if mpx and mpy and mpz then
                        local dx, dy, dz = ex - mpx, ey - mpy, ez - mpz
                        dst.dist = floor(sqrt(dx * dx + dy * dy + dz * dz) + 0.5)
                    else
                        dst.dist = nil
                    end
                    dst.t = now
                end
            end
        end
        for i = #st.entities, n + 1, -1 do st.entities[i] = nil end
        st.ent_n = n

        if type(d0.marks) == 'function' then
            local okm, mk = pcall(d0.marks)
            if okm and type(mk) == 'table' then st.marks = mk end
        end

        if n > 0 and (force_burst or (st.last_trigger < -100) or (now - st.last_trigger >= Pulse.COOLDOWN and n >= 2)) then
            Pulse.trigger(now, n, false)
        end
        return n
    end

    function Pulse.banner_text(count, lang)
        local c = max(0, min(99, floor(tonumber(count) or 0)))
        if lang == 'en' then
            return string.format('%02d THREATS DETECTED', c), true
        end
        return string.format('侦测到 %02d 个威胁', c), false
    end

    local function draw_lock_bracket(sx, sy, s, tier, col_t, ma, dist_m)
        local br = 6.5 * s
        local arm = 3.2 * s
        local th = max(1, 1.3 * s)
        local sh_a = floor(ma * 0.52)
        -- 1. Restrained semi-transparent holo backing tile inside 4-corner bracket (alpha 42-62 scaled by fade/op)
        local bg_a = floor(min(62, max(0, 52 * (ma / 238))))
        if bg_a > 2 then
            rect(sx - br, sy - br, br * 2, br * 2, col_t, bg_a)
            rect(sx - br + 1, sy, max(1, br * 2 - 2), 1, WHITE, floor(bg_a * 0.45))
        end
        -- 2. 4-corner micro square bracket (with subtle dark backing)
        local corners = {
            { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 },
        }
        for ci = 1, 4 do
            local cx, cy = sx + corners[ci][1] * br, sy + corners[ci][2] * br
            local hx, vy = -corners[ci][1] * arm, -corners[ci][2] * arm
            line(cx, cy + 1, cx + hx, cy + 1, th + 0.8 * s, DARK, sh_a)
            line(cx + 1, cy, cx + 1, cy + vy, th + 0.8 * s, DARK, sh_a)
            line(cx, cy, cx + hx, cy, th, col_t, ma)
            line(cx, cy, cx, cy + vy, th, col_t, ma)
        end
        -- 1px center dot
        rect(sx - 0.8 * s, sy - 0.8 * s, max(1.4, 1.6 * s), max(1.4, 1.6 * s), col_t, ma)

        -- 2. Crisp 1px vertical stem rising straight from square bracket to overhead caret
        local stem_h = (tier >= 4 and 34 or 28) * s
        local stem_y = max(24 * s, sy - stem_h)
        local top_start = sy - br - 1
        if top_start > stem_y + 4 * s then
            line(sx, top_start, sx, stem_y + 4 * s, max(1, s), col_t, floor(ma * 0.78))
        end

        -- 3. Overhead tier-colored caret (reusing authentic TD2 td2_detect_mark with subtle dark backing)
        local msz = 11 * s
        Materials.paint('td2_detect_mark', sx - msz * 0.5 + 1, stem_y - msz * 0.5 + 1, msz, msz, DARK, sh_a)
        Materials.paint('td2_detect_mark', sx - msz * 0.5, stem_y - msz * 0.5, msz, msz, col_t, ma)

        -- Optional compact distance tag (e.g. 12M)
        if dist_m and dist_m > 0 and dist_m < 999 then
            local lbl = string.format('%02dM', floor(dist_m + 0.5))
            if Waist and type(Waist.glyph) == 'function' then
                Waist.glyph(lbl, sx, stem_y - msz * 0.5 - 10 * s, 9.5 * s, col_t, floor(ma * 0.92), 'center', nil, true)
            end
        end
    end

    function Pulse.draw(state, g, project_fn)
        if CFG.pulse_scan == false then return end
        local now = tonumber(state.now) or 0
        local s = g and g.s or M3.s or 1
        local op = max(0, min(1, tonumber(CFG.pulse_alpha) or 1.0))
        if op <= 0.01 then return end

        local wave_t0 = state.pulse_wave_t0 or st.wave_t0
        local ban_t0 = state.pulse_banner_t0 or st.banner_t0
        local ban_cnt = state.pulse_count or st.banner_count
        local list = state.pulse_entities or st.entities

        -- 1. Pure 2D dual-wave warm amber/orange radial grid pulse sweep (alpha <= 74 primary / <= 52 secondary).
        -- When the authorized 3D world-space `scan_root` shader wave is active, yield cleanly to avoid double rings.
        local scan3d_live = M3.scan3d and type(M3.scan3d.is_active) == 'function' and M3.scan3d.is_active(now)
        if wave_t0 and not scan3d_live then
            local age = now - wave_t0
            if age >= 0 and age < Pulse.WAVE_DUR then
                local k = age / Pulse.WAVE_DUR
                local ease = 1 - (1 - k) ^ 2
                local cx, cy = M3.sw * 0.5, M3.sh * 0.5
                local max_r = min(M3.sw, M3.sh) * 0.60
                local r = max(28 * s, max_r * (0.12 + 0.88 * ease))
                local a_wave = floor(min(74, 74 * (1 - abs(k * 2 - 1) ^ 1.25) * op))
                if a_wave > 0 then
                    Materials.paint('td2_pulse_scan', cx - r, cy - r, r * 2, r * 2, PULSE_ORANGE, a_wave)
                    Materials.paint('td2_radial_grid', cx - r * 0.82, cy - r * 0.82, r * 1.64, r * 1.64,
                        PULSE_ORANGE, floor(a_wave * 0.62))
                end
                -- Lagging warm amber secondary wavefront
                local k2 = k - 0.14
                if k2 > 0 and k2 < 0.86 then
                    local nk = k2 / 0.86
                    local ease2 = 1 - (1 - nk) ^ 2
                    local r2 = max(22 * s, max_r * (0.10 + 0.82 * ease2))
                    local a2 = floor(min(52, 52 * (1 - abs(nk * 2 - 1) ^ 1.25) * op))
                    if a2 > 0 then
                        Materials.paint('td2_pulse_scan', cx - r2, cy - r2, r2 * 2, r2 * 2, PULSE_AMBER, a2)
                    end
                end
            elseif not state.pulse_wave_t0 and age >= Pulse.WAVE_DUR then
                st.wave_t0 = nil
            end
        end

        -- 2. Fig.2 enemy lock brackets: 4-corner micro square + 1px vertical stem + overhead caret (max 8)
        if type(list) == 'table' and #list > 0 and type(project_fn) == 'function' then
            local shown = 0
            for i = 1, #list do
                if shown >= Pulse.MAX_MARKERS then break end
                local e = list[i]
                if e and (not e.t or (now - e.t) < 2.6) then
                    local sx, sy = project_fn(e.x, e.y, (e.z or 0) + 1.35)
                    if sx and sy and sx > 12 and sx < M3.sw - 12 and sy > 12 and sy < M3.sh - 12 then
                        shown = shown + 1
                        local fade = e.t and max(0, min(1, 1 - (now - e.t) / 2.6)) or 1
                        local ma = floor(238 * fade * op)
                        if ma > 6 then
                            local tier = Pulse.enemy_tier(e)
                            draw_lock_bracket(sx, sy, s, tier, tier_color(tier), ma, tonumber(e.dist))
                        end
                    end
                end
            end
        end

        -- 3. Threat banner: 2.6.3 frosted etched glass (td2_body) + restrained semi-transparent crimson tint
        if ban_t0 and g then
            local age = now - ban_t0
            local total = Pulse.BANNER_IN + Pulse.BANNER_HOLD + Pulse.BANNER_OUT
            if age >= 0 and age < total then
                local enter = min(1, age / Pulse.BANNER_IN)
                local leave = age > (Pulse.BANNER_IN + Pulse.BANNER_HOLD)
                    and max(0, 1 - (age - Pulse.BANNER_IN - Pulse.BANNER_HOLD) / Pulse.BANNER_OUT) or 1
                local fade = enter * leave
                local w = 221 * s
                local h = 34 * s
                local x = g.x + (g.total_w - w) * 0.5
                if x < 8 then x = 8 elseif x + w > M3.sw - 8 then x = M3.sw - w - 8 end
                local y_top = g.mode and (g.y - 38 * s) or g.y
                local poi_up = (state.place and CFG.landmarks ~= false and not state.aiming
                    and state.valid_hp ~= false and not (state.heat and state.heat.locked)
                    and not (M3.effects and M3.effects.critical)
                    and (now - (state.place.start or 0)) >= 0
                    and (now - (state.place.start or 0)) < (Hologram and Hologram.duration or 3.5))
                    and (54 * s) or 0
                local y = max(8, y_top - poi_up - h - 6 * s)
                local draw_w = max(1, w * (0.28 + 0.72 * Motion.ease(enter)))
                local bop = max(0, min(1, tonumber(CFG.pulse_banner_alpha) or op))
                local ta = floor(255 * fade * bop)

                -- Subtle outer shadow + 2.6.3 frosted etched glass + translucent crimson tint (alpha <= 122)
                rect(x - 1, y + 1, draw_w + 2, h + 1, DARK, floor(92 * fade * bop))
                Materials.paint('td2_body', x, y, draw_w, h, WHITE, floor(225 * fade * bop))
                rect(x, y, draw_w, h, BANNER_TINT, floor(118 * fade * bop))
                rect(x, y, draw_w, max(1, s), BANNER_TEXT, floor(185 * fade * bop))
                rect(x, y + h - max(1, s), draw_w, max(1, s), DARK, floor(155 * fade * bop))
                -- Soft intro sweep using etch_sweep.png
                if age < 0.45 then
                    local sk = age / 0.45
                    local sw_band = w * 0.24
                    local sx = x + (w + sw_band) * sk - sw_band
                    local lx, rx = max(x, sx), min(x + draw_w, sx + sw_band)
                    if rx > lx then
                        Materials.paint('etch_sweep', lx, y, rx - lx, h, WHITE, floor(155 * (1 - abs(sk * 2 - 1)) * bop))
                    end
                end
                -- Rolling number 00 -> target during first 0.55s
                if enter >= 0.45 then
                    local roll = min(1, max(0, (age - 0.12) / 0.43))
                    local shown_cnt = floor((ban_cnt or 0) * Motion.ease(roll) + 0.5)
                    local label, is_en = Pulse.banner_text(shown_cnt, CFG.ui_lang or 'bi')
                    if is_en then
                        Waist.glyph(label, x + w * 0.5, y + (h - 13 * s) * 0.5, 13 * s, BANNER_TEXT, ta, 'center', w - 14 * s, true)
                    else
                        text(label, x + w * 0.5, y + (h - 15 * s) * 0.5, fit_size(label, 14.5 * s, w - 14 * s, 15 * s), BANNER_TEXT, ta, 'center')
                    end
                end
            elseif not state.pulse_banner_t0 and age >= total then
                st.banner_t0 = nil
            end
        end
    end
end
