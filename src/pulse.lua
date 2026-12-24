-- DIVIhud 2.8.0 Slice 3 (MITNC-1.0 clean-room, pure Lua 5.1, zero FFI).
-- Dark-orange pulse wave (alpha <= 36), enemy marker caps (max 8), and muted #AB4C4B threat banner.
-- Attached to M3.pulse to keep zero additional top-level locals inside the main Lua 5.1 chunk.
M3.pulse = {}
do
    local Pulse = M3.pulse
    local floor, min, max, abs, ceil = math.floor, math.min, math.max, math.abs, math.ceil

    local PULSE_ORANGE = { 216, 100, 42 }   -- #D8642A
    local BANNER_BG    = { 174, 54, 53 }    -- #AE3635 (rich solid TD2 crimson, reads crisply on bright/purple maps)
    local BANNER_TEXT  = { 253, 245, 230 }  -- #FDF5E6
    local DARK         = { 10, 12, 16 }
    local WHITE        = { 255, 255, 255 }

    Pulse.WAVE_DUR = 0.80
    Pulse.BANNER_IN = 0.25
    Pulse.BANNER_HOLD = 4.80
    Pulse.BANNER_OUT = 0.45
    Pulse.COOLDOWN = 25.0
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
        for i = #st.entities, 1, -1 do st.entities[i] = nil end
    end

    function Pulse.state()
        return st
    end

    function Pulse.trigger(now, count, silent)
        now = tonumber(now) or 0
        count = max(0, min(99, floor(tonumber(count) or st.ent_n or 0)))
        if now - st.last_trigger < Pulse.COOLDOWN then return false end
        st.last_trigger = now
        st.wave_t0 = now
        st.banner_t0 = now
        st.banner_count = count
        st.burst_until = now + Pulse.BURST_DUR
        if not silent and Cue and type(Cue.on_pulse_scan) == 'function' then
            pcall(Cue.on_pulse_scan, count, now)
        end
        return true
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
                    dst.x = tonumber(r.position.x) or 0
                    dst.y = tonumber(r.position.y) or 0
                    dst.z = tonumber(r.position.z) or 0
                    dst.kind = r.kind
                    dst.name = r.name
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

        if n > 0 and (force_burst or (st.last_trigger < -100) or (now - st.last_trigger >= Pulse.COOLDOWN and n >= 3)) then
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

    function Pulse.draw(state, g, project_fn)
        if CFG.pulse_scan == false then return end
        local now = tonumber(state.now) or 0
        local s = g and g.s or M3.s or 1
        local op = max(0, min(1, tonumber(CFG.pulse_alpha) or 1.0))
        if op <= 0.01 then return end

        -- Allow deterministic preview/test overrides via state.pulse_wave / state.pulse_banner
        local wave_t0 = state.pulse_wave_t0 or st.wave_t0
        local ban_t0 = state.pulse_banner_t0 or st.banner_t0
        local ban_cnt = state.pulse_count or st.banner_count
        local list = state.pulse_entities or st.entities

        -- 1. Low-saturation dark orange radial pulse wave (0.80s, alpha <= 36)
        if wave_t0 then
            local age = now - wave_t0
            if age >= 0 and age < Pulse.WAVE_DUR then
                local k = age / Pulse.WAVE_DUR
                local ease = 1 - (1 - k) ^ 2
                local cx, cy = M3.sw * 0.5, M3.sh * 0.5
                local max_r = min(M3.sw, M3.sh) * 0.58
                local r = max(24 * s, max_r * (0.14 + 0.86 * ease))
                local a_wave = floor(min(36, 36 * (1 - abs(k * 2 - 1) ^ 1.3) * op))
                if a_wave > 0 then
                    Materials.paint('td2_pulse_scan', cx - r, cy - r, r * 2, r * 2, PULSE_ORANGE, a_wave)
                    Materials.paint('td2_radial_grid', cx - r * 0.78, cy - r * 0.78, r * 1.56, r * 1.56,
                        PULSE_ORANGE, floor(a_wave * 0.55))
                end
            elseif not state.pulse_wave_t0 and age >= Pulse.WAVE_DUR then
                st.wave_t0 = nil
            end
        end

        -- 2. Projected enemy markers (max 8, detect_state.png inverted V with dark backing)
        if type(list) == 'table' and #list > 0 and type(project_fn) == 'function' then
            local shown = 0
            local msz = 16 * s
            for i = 1, #list do
                if shown >= Pulse.MAX_MARKERS then break end
                local e = list[i]
                if e and (not e.t or (now - e.t) < 2.2) then
                    local sx, sy = project_fn(e.x, e.y, (e.z or 0) + 1.4)
                    if sx and sy and sx > 8 and sx < M3.sw - 8 and sy > 8 and sy < M3.sh - 8 then
                        shown = shown + 1
                        local fade = e.t and max(0, min(1, 1 - (now - e.t) / 2.2)) or 1
                        local ma = floor(225 * fade * op)
                        if ma > 4 then
                            Materials.paint('td2_detect_mark', sx - msz * 0.5 + 1, sy - msz * 0.5 + 1, msz, msz, DARK, floor(ma * 0.7))
                            Materials.paint('td2_detect_mark', sx - msz * 0.5, sy - msz * 0.5, msz, msz, PULSE_ORANGE, ma)
                        end
                    end
                end
            end
        end

        -- 3. Muted #AB4C4B threat banner tightly above waist white bar (221 x 34 px @ 1080p)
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
                -- Stack cleanly above active POI discovery flashback card when both are visible
                local poi_up = (state.place and CFG.landmarks ~= false and not state.aiming
                    and state.valid_hp ~= false and not (state.heat and state.heat.locked)
                    and not (M3.effects and M3.effects.critical)
                    and (now - (state.place.start or 0)) >= 0
                    and (now - (state.place.start or 0)) < (Hologram and Hologram.duration or 3.5))
                    and (54 * s) or 0
                local y = max(8, y_top - poi_up - h - 6 * s)
                local draw_w = max(1, w * (0.28 + 0.72 * Motion.ease(enter)))
                local bop = max(0, min(1, tonumber(CFG.pulse_banner_alpha) or op))
                local ba = floor(240 * fade * bop)
                local ta = floor(255 * fade * bop)

                -- Solid frosted backing + subtle dark drop shadow + crisp 1px top/bottom hairlines
                rect(x - 1, y + 1, draw_w + 2, h + 1, DARK, floor(150 * fade * bop))
                rect(x, y, draw_w, h, BANNER_BG, ba)
                rect(x, y, draw_w, max(1, s), BANNER_TEXT, floor(185 * fade * bop))
                rect(x, y + h - max(1, s), draw_w, max(1, s), DARK, floor(180 * fade * bop))
                -- Soft intro sweep using etch_sweep.png (alpha <= 155)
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
