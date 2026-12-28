-- DIVIhud 2.8.7 (MITNC-1.0 clean-room, pure Lua 5.1, zero FFI).
-- Dual-wave amber pulse scan (pure 2D MDL3.gui), Fig.2 4-corner enemy lock brackets +
-- crisp 1px vertical stems + overhead carets (max 8), and 2.6.3 frosted crimson threat banner.
-- 2.8.6: enemies reveal progressively from a foggy capture state to a crisp TD2 tier-colored lock.
-- 2.8.7: 3-wave chained scan (decaying gain, 3.55s cadence) + 0.22s segmented crosshair shock arc.
-- Attached to M3.pulse to keep zero additional top-level locals inside the main Lua 5.1 chunk.
M3.pulse = {}
do
    local Pulse = M3.pulse
    local floor, min, max, abs, sqrt, huge = math.floor, math.min, math.max, math.abs, math.sqrt, math.huge

    local PULSE_ORANGE = { 216, 100, 42 }   -- #D8642A primary wave
    local PULSE_AMBER  = { 242, 162, 74 }   -- warm amber secondary wave
    local BANNER_TINT  = { 178, 44, 46 }    -- restrained crimson tint over frosted td2_body glass
    local BANNER_TEXT  = { 253, 245, 230 }  -- #FDF5E6
    local TIER_RED     = { 208, 69, 62 }    -- #D0453E normal (tier 1-2)
    local TIER_PURPLE  = { 155, 107, 232 }  -- #9B6BE8 elite (tier 3)
    local TIER_GOLD    = { 229, 184, 66 }   -- #E5B842 heavy / boss (tier 4-5)
    local DARK         = { 10, 12, 16 }
    local WHITE        = { 255, 255, 255 }
    local RING_WHITE   = { 255, 248, 236 }
    local RING_AMBER   = { 232, 128, 52 }

    Pulse.WAVE_DUR = 0.92
    Pulse.BANNER_IN = 0.20
    Pulse.BANNER_HOLD = 4.80
    Pulse.BANNER_OUT = 0.45
    Pulse.COOLDOWN = 15.0
    Pulse.BURST_DUR = 3.0
    Pulse.MAX_MARKERS = 8
    Pulse.REVEAL_DUR = 0.55
    Pulse.REVEAL_FUZZY = 0.20
    Pulse.REVEAL_CLEANUP = 3.2
    Pulse.WAVE_COUNT = 3
    Pulse.WAVE_INTERVAL = 3.55
    Pulse.WAVE_GAINS = { 1.00, 0.78, 0.56, 0.45, 0.38 }
    Pulse.RING_FLASH_DUR = 0.22
    -- Incoming enemy swarm priority: above this count, cap lock brackets by
    -- tier desc / distance asc so MDL3.gui never blows the ~789 element ceiling.
    Pulse.HORDE_THRESHOLD = 16
    Pulse.HORDE_MAX_BRACKETS = 6
    Pulse.HORDE_MAX_BRACKETS_LOW = 4

    local st = {
        wave_t0 = nil,
        wave_idx = 0,
        waves_total = 0,
        wave_gain = 1.0,
        next_wave_t = nil,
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
        reveal_map = {},
        -- Reused hot-path buffers (zero allocation per poll / per draw):
        corners = {
            { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 },
        },
        cands = {},
        last_drawn_brackets = 0,
        horde_active = false,
        horde_cap = Pulse.HORDE_MAX_BRACKETS,
    }

    function Pulse.reset()
        st.wave_t0 = nil
        st.wave_idx = 0
        st.waves_total = 0
        st.wave_gain = 1.0
        st.next_wave_t = nil
        st.banner_t0 = nil
        st.banner_count = 0
        st.last_trigger = -999
        st.burst_until = -999
        st.rate_active = false
        st.ent_n = 0
        st.marks = nil
        st.last_poll = -999
        st.me_pos = nil
        st.reveal_map = {}
        st.last_drawn_brackets = 0
        st.horde_active = false
        for i = #st.entities, 1, -1 do st.entities[i] = nil end
        if M3.scan3d and type(M3.scan3d.stop) == 'function' then
            pcall(M3.scan3d.stop)
        end
    end

    function Pulse.state()
        return st
    end

    -- Lightweight counter surface for horde-priority regression assertions.
    function Pulse.stats()
        return {
            last_drawn_brackets = st.last_drawn_brackets,
            horde_active = st.horde_active,
            horde_cap = st.horde_cap,
            ent_n = st.ent_n,
        }
    end

    -- 2.8.6 reveal tracking: one first_seen timestamp per enemy key, auto-pruned after 3.2s.
    local function entity_key(e, fx, fy)
        if type(e) ~= 'table' then
            return string.format('%.1f,%.1f', tonumber(fx) or 0, tonumber(fy) or 0)
        end
        local k = e.entity
        if k == nil or k == '' then k = e.id end
        if k ~= nil and k ~= '' then return tostring(k) end
        local x = tonumber(e.x)
        local y = tonumber(e.y)
        if x == nil then x = tonumber(fx) end
        if y == nil then y = tonumber(fy) end
        return string.format('%.1f,%.1f', x or 0, y or 0)
    end

    local function prune_reveal(now)
        local map = st.reveal_map
        if type(map) ~= 'table' then return end
        local cutoff = now - Pulse.REVEAL_CLEANUP
        for k, t in pairs(map) do
            if type(t) ~= 'number' or t < cutoff then map[k] = nil end
        end
    end

    -- Explicit e.reveal_age is honored for deterministic previews/unit tests; otherwise
    -- the module records first sight and derives age = max(0, now - first_seen).
    local function reveal_age(e, now)
        local explicit = tonumber(e.reveal_age)
        if explicit ~= nil and explicit == explicit then
            if explicit < 0 then explicit = 0 end
            return explicit
        end
        local key = entity_key(e)
        local map = st.reveal_map
        local seen = map[key]
        if seen == nil or seen > now then
            seen = now
            map[key] = seen
        end
        local age = now - seen
        if age < 0 then age = 0 end
        return age
    end

    local function fallback_enemy_name()
        if CFG and CFG.ui_lang == 'en' then return 'HOSTILE' end
        return '敌人'
    end

    -- 2.8.6: never pass a raw internal enemy codename through to the HUD layer.
    local function clean_enemy_name(e)
        if type(M3.enemy_name) == 'function' then
            local ok, nm = pcall(M3.enemy_name, e)
            if ok and type(nm) == 'string' and nm ~= '' then
                local bad = (type(M3.is_internal_code) == 'function' and M3.is_internal_code(nm))
                    or (type(M3.is_part_only_name) == 'function' and M3.is_part_only_name(nm))
                if not bad then return nm end
            end
        end
        return fallback_enemy_name()
    end

    local NAME_CANDS = {}
    local function friendly_enemy_name(e)
        local cands = NAME_CANDS
        cands[1], cands[2] = e.name, e.display_name
        for i = 1, 2 do
            local nm = cands[i]
            if type(nm) == 'string' and nm ~= '' and nm ~= '敌人' and nm ~= 'HOSTILE' and #nm <= 24 then
                local bad = (type(M3.is_internal_code) == 'function' and M3.is_internal_code(nm))
                    or (type(M3.is_part_only_name) == 'function' and M3.is_part_only_name(nm))
                    or (not nm:find('[\128-\255]') and nm:find('%l') ~= nil)
                if not bad then return nm end
            end
        end
        return nil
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
        local waves = floor(tonumber(CFG.pulse_waves) or Pulse.WAVE_COUNT)
        if waves ~= waves then waves = Pulse.WAVE_COUNT end
        waves = max(1, min(5, waves))
        st.last_trigger = now
        st.wave_t0 = now
        st.waves_total = waves
        st.wave_idx = 1
        st.wave_gain = Pulse.WAVE_GAINS[1] or 1.0
        st.next_wave_t = (waves > 1) and (now + Pulse.WAVE_INTERVAL) or nil
        st.banner_t0 = now
        st.banner_count = count
        st.burst_until = now + Pulse.BURST_DUR
        if M3.scan3d and type(M3.scan3d.start) == 'function' then
            pcall(M3.scan3d.start, now, st.me_pos, nil, st.wave_gain)
        end
        if not silent and Cue and type(Cue.on_pulse_scan) == 'function' then
            pcall(Cue.on_pulse_scan, count, now)
        end
        return true
    end

    -- 2.8.7 chained follow-up waves: re-fire scan3d with decaying gain, never re-cue audio
    -- and never re-stamp the banner so only wave 1 of a round owns voice + banner intro.
    local function advance_waves(now)
        now = tonumber(now) or 0
        if st.next_wave_t and now >= st.next_wave_t and st.wave_idx < st.waves_total then
            st.wave_idx = st.wave_idx + 1
            st.wave_t0 = now
            st.wave_gain = Pulse.WAVE_GAINS[st.wave_idx] or 0.56
            if st.wave_idx < st.waves_total then
                st.next_wave_t = now + Pulse.WAVE_INTERVAL
            else
                st.next_wave_t = nil
            end
            if M3.scan3d and type(M3.scan3d.start) == 'function' then
                pcall(M3.scan3d.start, now, st.me_pos, nil, st.wave_gain)
            end
        end
    end

    function Pulse.trigger(now, count, silent)
        now = tonumber(now) or 0
        if now - st.last_trigger < Pulse.COOLDOWN then return false end
        return fire(now, count, silent)
    end

    function Pulse.manual_trigger(now, count, silent)
        return fire(now, count, silent)
    end

    -- Reads D.entities (2Hz baseline, temporary 5Hz burst during scan window;
    -- low preset relaxes baseline to 1.5Hz) + D.marks()
    function Pulse.poll(d0, me_pos, now, force_burst)
        if CFG.pulse_scan == false then
            if st.rate_active and type(d0) == 'table' and type(d0.set_rate) == 'function' then
                pcall(d0.set_rate, 'entities', nil, 'divihud_pulse')
                st.rate_active = false
            end
            return 0
        end
        now = tonumber(now) or 0
        advance_waves(now)
        if type(d0) ~= 'table' or type(d0.entities) ~= 'function' then return 0 end
        local burst = force_burst or (now < st.burst_until)
        local low = (CFG.perf_preset == 'low')
        local interval = burst and 0.20 or (low and 0.67 or 0.50)
        if now - st.last_poll < interval then return st.ent_n end
        st.last_poll = now

        local rate = burst and 5 or (low and 1.5 or 2)
        if type(d0.set_rate) == 'function' then
            if burst and not st.rate_active then
                pcall(d0.set_rate, 'entities', 5, 'divihud_pulse')
                st.rate_active = true
            elseif not burst and st.rate_active then
                pcall(d0.set_rate, 'entities', rate, 'divihud_pulse')
                st.rate_active = false
            elseif burst and st.rate_active then
                pcall(d0.set_rate, 'entities', 5, 'divihud_pulse')
            end
        end

        local mpx = type(me_pos) == 'table' and tonumber(me_pos.x) or nil
        local mpy = type(me_pos) == 'table' and tonumber(me_pos.y) or nil
        local mpz = type(me_pos) == 'table' and tonumber(me_pos.z) or nil
        if mpx and mpy and mpz then
            if not st.me_pos then st.me_pos = {} end
            st.me_pos[1], st.me_pos[2], st.me_pos[3] = mpx, mpy, mpz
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
                    dst.entity = r.entity
                    dst.id = r.id
                    dst.kind = r.kind
                    dst.raw_name = r.name
                    dst.semantic_id = r.semantic_id
                    dst.display_name = r.display_name
                    dst.name = clean_enemy_name(r)
                    dst.max_health = mh
                    dst.tier = (mh >= 2500 and 5) or (mh >= 1000 and 4) or (mh >= 600 and 3) or 1
                    if mpx and mpy and mpz then
                        local dx, dy, dz = ex - mpx, ey - mpy, ez - mpz
                        dst.dist = floor(sqrt(dx * dx + dy * dy + dz * dz) + 0.5)
                    else
                        dst.dist = nil
                    end
                    dst.t = now
                    local rkey = entity_key(dst)
                    if st.reveal_map[rkey] == nil or st.reveal_map[rkey] > now then
                        st.reveal_map[rkey] = now
                    end
                end
            end
        end
        for i = #st.entities, n + 1, -1 do st.entities[i] = nil end
        st.ent_n = n
        prune_reveal(now)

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

    local function draw_lock_bracket(sx, sy, s, tier, col_t, ma, dist_m, reveal, idx, friendly)
        local REVEAL_DUR = Pulse.REVEAL_DUR
        local REVEAL_FUZZY = Pulse.REVEAL_FUZZY
        local age = tonumber(reveal) or REVEAL_DUR
        if age < 0 then age = 0 end
        local p = min(1, age / REVEAL_DUR)
        local cap = min(1, age / REVEAL_FUZZY)
        local lock = min(1, max(0, (age - REVEAL_FUZZY) / (REVEAL_DUR - REVEAL_FUZZY)))
        local lock_k = Motion.ease(lock)
        local reveal_k = Motion.ease(p)
        idx = tonumber(idx) or 0

        -- 0.00-0.20s fuzzy capture: 4-corner bracket hovers +9*s outward and converges with mild sin breathing.
        local br = 6.5 * s + 9 * s * (1 - cap)
        local arm = 3.2 * s
        local th = max(1, 1.3 * s)
        local vis = min(1, ma / 240)
        local breathe = 1.0
        if age < REVEAL_FUZZY then
            breathe = 0.90 + 0.10 * math.sin(age * 52 + idx * 1.7)
        end
        local va = floor(ma * (0.42 + 0.58 * reveal_k) * breathe)
        if va < 0 then va = 0 elseif va > 255 then va = 255 end
        local sh_a = floor(va * 0.52)

        -- 1. Restrained semi-transparent holo backing tile inside bracket (settles to alpha 42-62 once locked)
        --    overlaid with a brighter capture mist that fades as the fuzzy phase resolves.
        local bg_a = floor(min(62, max(0, 52 * vis)))
        if bg_a > 2 then
            rect(sx - br, sy - br, br * 2, br * 2, col_t, bg_a)
            rect(sx - br + 1, sy, max(1, br * 2 - 2), 1, WHITE, floor(bg_a * 0.45))
        end
        local fog_a = floor(90 * (1 - cap) * vis)
        if fog_a > 1 then
            Materials.paint('td2_body', sx - br, sy - br, br * 2, br * 2, col_t, fog_a)
        end

        -- 2. 4-corner micro square bracket (with subtle dark backing)
        local corners = st.corners
        for ci = 1, 4 do
            local cx, cy = sx + corners[ci][1] * br, sy + corners[ci][2] * br
            local hx, vy = -corners[ci][1] * arm, -corners[ci][2] * arm
            line(cx, cy + 1, cx + hx, cy + 1, th + 0.8 * s, DARK, sh_a)
            line(cx + 1, cy, cx + 1, cy + vy, th + 0.8 * s, DARK, sh_a)
            line(cx, cy, cx + hx, cy, th, col_t, va)
            line(cx, cy, cx, cy + vy, th, col_t, va)
        end
        -- Center dot: soft during fuzzy capture, crisp after lock.
        local dot_a = floor(va * (0.65 + 0.35 * lock_k))
        rect(sx - 0.8 * s, sy - 0.8 * s, max(1.4, 1.6 * s), max(1.4, 1.6 * s), col_t, dot_a)

        -- 3. Crisp 1px vertical stem rising bottom-to-top by Motion.ease(lock)
        local stem_h = (tier >= 4 and 34 or 28) * s
        local stem_y = max(24 * s, sy - stem_h)
        local top_start = sy - br - 1
        local stem_a = floor(ma * 0.78 * (0.35 + 0.65 * lock_k))
        if lock > 0 and top_start > stem_y + 4 * s then
            local top_now = top_start - (top_start - (stem_y + 4 * s)) * lock_k
            if top_start - top_now > 0.5 then
                line(sx, top_start, sx, top_now, max(1, s), col_t, stem_a)
            end
        end

        -- 4. Overhead tier-colored caret (authentic TD2 td2_detect_mark) sharpens into place during lock
        local msz = 11 * s
        local caret_a = floor(ma * (0.18 + 0.82 * lock_k))
        if caret_a > 0 then
            Materials.paint('td2_detect_mark', sx - msz * 0.5 + 1, stem_y - msz * 0.5 + 1, msz, msz, DARK, floor(caret_a * 0.52))
            Materials.paint('td2_detect_mark', sx - msz * 0.5, stem_y - msz * 0.5, msz, msz, col_t, caret_a)
        end

        -- 5. Distance tag: deterministic scan jitter during the first 0.18s, then crisp XXM easing to alpha 240.
        local dist_a = floor(ma * min(1, 0.18 + 0.82 * lock_k))
        local dist_ok = dist_m and dist_m > 0 and dist_m < 999
        local dist_y = stem_y - msz * 0.5 - 10 * s
        if dist_ok and Waist and type(Waist.glyph) == 'function' and dist_a > 0 then
            local shown_d = floor(dist_m + 0.5)
            if age < 0.18 then
                shown_d = (floor(age * 45) + idx) % 99
            end
            local lbl = string.format('%02dM', shown_d)
            Waist.glyph(lbl, sx, dist_y, 9.5 * s, col_t, dist_a, 'center', nil, true)
        end

        -- 6. Restrained friendly name only once reveal >= 0.35; overlong names keep the marker clean (XXM only).
        if friendly and p >= 0.35 then
            local is_ascii = not friendly:find('[\128-\255]')
            local name_a = floor(ma * 0.78 * min(1, 0.22 + 0.78 * lock_k))
            local fits = true
            if is_ascii and Waist and type(Waist.glyph_width) == 'function' then
                fits = Waist.glyph_width(friendly, 8.0 * s) <= 72 * s
            end
            if fits and name_a > 0 then
                local name_y = sy + br + 4 * s
                if is_ascii and Waist and type(Waist.glyph) == 'function' then
                    Waist.glyph(friendly, sx, name_y, 8.0 * s, col_t, name_a, 'center', 72 * s, true)
                elseif type(text) == 'function' and type(fit_size) == 'function' then
                    text(friendly, sx, name_y, fit_size(friendly, 8.5 * s, 64 * s, 9.0 * s), col_t, name_a, 'center')
                end
            end
        end
    end

    -- 2.8.7 trigger-instant crosshair shock arc: 4-quadrant broken thin arcs (never a full
    -- circle, so the reticle stays readable). Eases 26*s -> 92*s in 0.22s and fades as 1-k*k.
    -- Lightweight 2D overlay, drawn even while the 3D world-space scan wave is live.
    local function draw_ring_flash(now, wave_t0, s, op)
        if not wave_t0 then return end
        local age = now - wave_t0
        if age < 0 or age >= Pulse.RING_FLASH_DUR then return end
        local k = age / Pulse.RING_FLASH_DUR
        local e = 1 - (1 - k) * (1 - k)
        local radius = (26 + 66 * e) * s
        local fade = 1 - k * k
        if radius <= 0 or fade <= 0 then return end
        local cx, cy = M3.sw * 0.5, M3.sh * 0.5
        local th_hi = (1.3 + 0.5 * (1 - k)) * s
        local th_lo = (1.3 + 0.35 * (1 - k)) * s
        local a_hi = floor(min(185, 185 * fade * op))
        local a_lo = floor(min(165, 150 * fade * op))
        if a_hi <= 2 then return end
        local r_lo = radius * 0.86
        local half_pi = math.pi * 0.5
        local gap = 0.16      -- clear gap on both sides of every crosshair axis
        local sub_gap = 0.10  -- split each quadrant into two broken segments
        local steps = 4
        for q = 0, 3 do
            local base = q * half_pi
            for seg = 1, 2 do
                local a0, a1
                if seg == 1 then
                    a0 = base + gap
                    a1 = base + half_pi * 0.5 - sub_gap
                else
                    a0 = base + half_pi * 0.5 + sub_gap
                    a1 = base + half_pi - gap
                end
                local px, py = cx + math.cos(a0) * radius, cy + math.sin(a0) * radius
                local qx, qy = cx + math.cos(a0) * r_lo, cy + math.sin(a0) * r_lo
                for j = 1, steps do
                    local ang = a0 + (a1 - a0) * (j / steps)
                    local nx, ny = cx + math.cos(ang) * radius, cy + math.sin(ang) * radius
                    line(px, py, nx, ny, th_hi, RING_WHITE, a_hi)
                    px, py = nx, ny
                    if a_lo > 2 then
                        local mx, my = cx + math.cos(ang) * r_lo, cy + math.sin(ang) * r_lo
                        line(qx, qy, mx, my, th_lo, RING_AMBER, a_lo)
                        qx, qy = mx, my
                    end
                end
            end
        end
    end

    function Pulse.draw(state, g, project_fn)
        if CFG.pulse_scan == false then return end
        local now = tonumber(state.now) or 0
        local s = g and g.s or M3.s or 1
        local op = max(0, min(1, tonumber(CFG.pulse_alpha) or 1.0))
        if op <= 0.01 then return end
        if not state.pulse_wave_t0 then advance_waves(now) end

        local wave_t0 = state.pulse_wave_t0 or st.wave_t0
        local ban_t0 = state.pulse_banner_t0 or st.banner_t0
        local ban_cnt = state.pulse_count or st.banner_count
        local list = state.pulse_entities or st.entities

        -- 1. Trigger-instant segmented crosshair shock arc (0.22s); survives scan3d_live handoff.
        draw_ring_flash(now, wave_t0, s, op)

        -- 1b. Pure 2D dual-wave warm amber/orange radial grid pulse sweep (alpha <= 78, scaled by wave_gain).
        -- When the authorized 3D world-space `scan_root` shader wave is active, yield cleanly to avoid double rings.
        local scan3d_live = M3.scan3d and type(M3.scan3d.is_active) == 'function' and M3.scan3d.is_active(now)
        if wave_t0 and not scan3d_live then
            local age = now - wave_t0
            if age >= 0 and age < Pulse.WAVE_DUR then
                local gain = max(0, min(1, tonumber(st.wave_gain) or 1.0))
                local k = age / Pulse.WAVE_DUR
                local ease = 1 - (1 - k) ^ 2
                local cx, cy = M3.sw * 0.5, M3.sh * 0.5
                local max_r = min(M3.sw, M3.sh) * 0.60
                local r = max(28 * s, max_r * (0.12 + 0.88 * ease))
                local a_wave = floor(min(78, 74 * gain * (1 - abs(k * 2 - 1) ^ 1.25) * op))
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
                    local a2 = floor(min(78, 52 * gain * (1 - abs(nk * 2 - 1) ^ 1.25) * op))
                    if a2 > 0 then
                        Materials.paint('td2_pulse_scan', cx - r2, cy - r2, r2 * 2, r2 * 2, PULSE_AMBER, a2)
                    end
                end
            elseif not state.pulse_wave_t0 and age >= Pulse.WAVE_DUR then
                st.wave_t0 = nil
            end
        end

        -- 2. Fig.2 enemy lock brackets: 4-corner micro square + 1px vertical stem + overhead caret (max 8)
        --    Horde mode (active enemy count >= HORDE_THRESHOLD): prioritize by tier desc,
        --    then distance asc, capped at HORDE_MAX_BRACKETS (4 on low preset) to protect
        --    the MDL3.gui ~789 layer ceiling. `st.cands` is reused across frames.
        st.last_drawn_brackets = 0
        st.horde_active = false
        if type(list) == 'table' and #list > 0 and type(project_fn) == 'function' then
            prune_reveal(now)
            local count = #list
            local horde = count >= Pulse.HORDE_THRESHOLD
            local limit = Pulse.MAX_MARKERS
            st.horde_cap = (CFG.perf_preset == 'low') and Pulse.HORDE_MAX_BRACKETS_LOW or Pulse.HORDE_MAX_BRACKETS
            if horde then
                st.horde_active = true
                limit = st.horde_cap
                local cands = st.cands
                local cn = 0
                for i = 1, count do
                    local e = list[i]
                    if e and (not e.t or (now - e.t) < 2.6) then
                        cn = cn + 1
                        local slot = cands[cn]
                        if not slot then slot = {}; cands[cn] = slot end
                        slot.e = e
                        slot.i = i
                        slot.tier = Pulse.enemy_tier(e)
                        slot.dist = tonumber(e.dist) or huge
                    end
                end
                for i = cn + 1, #cands do cands[i] = nil end
                table.sort(cands, function(a, b)
                    if a.tier ~= b.tier then return a.tier > b.tier end
                    if a.dist ~= b.dist then return a.dist < b.dist end
                    return a.i < b.i
                end)
                local shown = 0
                for i = 1, min(cn, limit) do
                    local cand = cands[i]
                    local e = cand.e
                    local sx, sy = project_fn(e.x, e.y, (e.z or 0) + 1.35)
                    if sx and sy and sx > 12 and sx < M3.sw - 12 and sy > 12 and sy < M3.sh - 12 then
                        local fade = e.t and max(0, min(1, 1 - (now - e.t) / 2.6)) or 1
                        local ma = floor(240 * fade * op)
                        if ma > 6 then
                            shown = shown + 1
                            local rage = reveal_age(e, now)
                            draw_lock_bracket(sx, sy, s, cand.tier, tier_color(cand.tier), ma, tonumber(e.dist),
                                rage, cand.i, friendly_enemy_name(e))
                        end
                    end
                end
                st.last_drawn_brackets = shown
            else
                local shown = 0
                for i = 1, count do
                    if shown >= limit then break end
                    local e = list[i]
                    if e and (not e.t or (now - e.t) < 2.6) then
                        local sx, sy = project_fn(e.x, e.y, (e.z or 0) + 1.35)
                        if sx and sy and sx > 12 and sx < M3.sw - 12 and sy > 12 and sy < M3.sh - 12 then
                            local fade = e.t and max(0, min(1, 1 - (now - e.t) / 2.6)) or 1
                            local ma = floor(240 * fade * op)
                            if ma > 6 then
                                shown = shown + 1
                                local tier = Pulse.enemy_tier(e)
                                local rage = reveal_age(e, now)
                                draw_lock_bracket(sx, sy, s, tier, tier_color(tier), ma, tonumber(e.dist),
                                    rage, i, friendly_enemy_name(e))
                            end
                        end
                    end
                end
                st.last_drawn_brackets = shown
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
                local w = 214 * s
                local h = 31 * s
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

                -- Subtle outer shadow + 2.6.3 frosted etched glass + translucent crimson tint (alpha <= 136)
                rect(x - 1, y + 1, draw_w + 2, h + 1, DARK, floor(92 * fade * bop))
                Materials.paint('td2_body', x, y, draw_w, h, WHITE, floor(225 * fade * bop))
                rect(x, y, draw_w, h, BANNER_TINT, floor(136 * fade * bop))
                rect(x, y, draw_w, max(1, s), BANNER_TEXT, floor(215 * fade * bop))
                rect(x, y + h - max(1, s), draw_w, max(1, s), DARK, floor(190 * fade * bop))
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
                    elseif Waist and type(Waist.glyph) == 'function' then
                        -- 2.8.8: split zh/bi banner into prefix + Waist.glyph('09') + suffix so the
                        -- middle digits render in the bundled display face (Borda Medium / Rajdhani OFL).
                        local pre, suf = '侦测到', '个威胁'
                        local num_s = string.format('%02d', shown_cnt)
                        local zh_sz = fit_size(label, 14.5 * s, w - 14 * s, 15 * s)
                        local num_sz = zh_sz + 0.5 * s
                        local zh_w = zh_sz * 0.98
                        local pre_w, suf_w = 3 * zh_w, 3 * zh_w
                        local gap = 4 * s
                        local num_w
                        if type(Waist.glyph_width) == 'function' then
                            num_w = tonumber(Waist.glyph_width(num_s, num_sz))
                        end
                        if not num_w then num_w = num_sz * 0.62 * #num_s end
                        local total_w = pre_w + gap + num_w + gap + suf_w
                        local sx = x + (w - total_w) * 0.5
                        local zh_y = y + (h - zh_sz) * 0.5
                        local num_y = y + (h - num_sz) * 0.5 + 0.5 * s
                        text(pre, sx, zh_y, zh_sz, BANNER_TEXT, ta, 'left')
                        Waist.glyph(num_s, sx + pre_w + gap, num_y, num_sz, BANNER_TEXT, ta, 'left', nil, true)
                        text(suf, sx + pre_w + gap + num_w + gap, zh_y, zh_sz, BANNER_TEXT, ta, 'left')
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
