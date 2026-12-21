-- Unified TD2 4-corner white-dot-anchor popup family:
--   1. POI discovery flashback (sage green #91A798 or priority orange #F28E17 square + silhouette)
--   2. Warning badge (muted dark red #854846 square + crisp white X)
local Hologram = {}
do
    local TD2_WHITE = { 255, 255, 255 }
    local TD2_BG_SLATE = { 16, 19, 24 }
    local TD2_ORANGE = { 242, 142, 23 }
    local TD2_INFO_SQUARE = { 145, 167, 152 }
    local TD2_WARN_SQUARE = { 133, 72, 70 }
    local HIGH_PRIO_KIND = { [20] = true, [47] = true, [57] = true, [59] = true, [60] = true }
    local symbols = Places.symbols
    Hologram.duration = Places.duration

    -- Signature TD2 anchor frame: subtle backing wash, 1px left/right hairlines, 4 corner white dots.
    local function td2_anchor_box(x, y, w, h, s, alpha)
        local hair = math.max(1, s * 0.9)
        local dot = math.max(2, 2.6 * s)
        rect(x, y, w, h, TD2_BG_SLATE, math.floor(alpha * 0.72))
        rect(x, y + dot, hair, math.max(1, h - dot * 2), TD2_WHITE, math.floor(alpha * 0.76))
        rect(x + w - hair, y + dot, hair, math.max(1, h - dot * 2), TD2_WHITE, math.floor(alpha * 0.76))
        rect(x - dot * 0.5, y - dot * 0.5, dot, dot, TD2_WHITE, alpha)
        rect(x + w - dot * 0.5, y - dot * 0.5, dot, dot, TD2_WHITE, alpha)
        rect(x - dot * 0.5, y + h - dot * 0.5, dot, dot, TD2_WHITE, alpha)
        rect(x + w - dot * 0.5, y + h - dot * 0.5, dot, dot, TD2_WHITE, alpha)
    end

    local function dismiss(fx, g, now)
        if not fx.trace then return end
        local trace = fx.trace
        trace.exit = trace.exit or now
        local left = 1 - Motion.ease((now - trace.exit) / 0.16)
        if left < 0.001 then fx.trace = nil; return end
        local y = trace.below and (g.bottom + 10 * g.s * left) or (g.y - 12 * g.s * left)
        rect(g.x, y, trace.w * left, math.max(1, g.s), TD2_INFO_SQUARE, trace.a * left)
    end

    function Hologram.draw(state, g)
        local pt, fx = state.place, M3.effects
        if not fx then return end
        if CFG.landmarks == false or state.aiming or state.valid_hp == false
            or (state.heat and state.heat.locked) or fx.critical then
            fx.trace = nil
            return
        end
        if fx.low and not fx.quiet then return dismiss(fx, g, state.now) end
        if not pt or fx.low then fx.trace = nil; return end
        local t = state.now - pt.start
        local remain = Hologram.duration - t
        if t < 0 or remain <= 0 then
            if remain <= 0 and fx.trace then
                M3.poi_land_at = state.now
            end
            fx.trace = nil
            return
        end

        local s = g.s
        local w = math.min(g.total_w, 224 * s, M3.sw - g.x)
        local h = 44 * s
        local x = g.x
        local y = (g.mode and (g.y - 35 * s) or g.y) - h - 10 * s
        local below = y < 6
        if below then y = g.bottom + 10 * s end
        if y + h > M3.sh or x < 0 or w < 140 * s then fx.trace = nil; return end

        local quiet = fx.quiet
        local fade = quiet and 1 or math.min(1, t / 0.10, remain / 0.18)
        local alpha = math.floor(255 * fade)
        local icon = symbols[pt.name] or { 'mist_link', 'SIGNAL' }
        local sq_col = HIGH_PRIO_KIND[pt.kind] and TD2_ORANGE or TD2_INFO_SQUARE

        if not quiet then
            local trace = fx.trace or {}
            trace.w, trace.a, trace.below, trace.exit = w, 170 * fade, below, nil
            fx.trace = trace
        end

        td2_anchor_box(x, y, w, h, s, alpha)
        local sq = 34 * s
        local sq_x, sq_y = x + 6 * s, y + (h - sq) * 0.5
        rect(sq_x, sq_y, sq, sq, sq_col, math.floor(224 * fade))
        Materials.paint(icon[1], sq_x + 5 * s, sq_y + 5 * s, sq - 10 * s, sq - 10 * s, TD2_WHITE, alpha)

        local tx = sq_x + sq + 9 * s
        local tw = w - (tx - x) - 8 * s
        local label = quiet and 1 or Motion.ease((t - 0.22) / 0.16) * Motion.ease((remain - 0.28) / 0.16)
        if label > 0.01 then
            local la = math.floor(alpha * label)
            if CFG.ui_lang == 'en' then
                local en_title = (pt.kind and Places.en_names and Places.en_names[pt.kind]) or icon[2] or 'SIGNAL'
                local en_sub = HIGH_PRIO_KIND[pt.kind] and 'OBJECTIVE NEARBY' or 'FACILITY DETECTED'
                Waist.glyph(en_title, tx, y + 7 * s, 14 * s, TD2_WHITE, la, 'left', tw, true)
                Waist.glyph(en_sub, tx, y + 25 * s, 10.5 * s, TD2_WHITE, math.floor(la * 0.88), 'left', tw, true)
            else
                local title_sz = fit_size(pt.name, 16 * s, tw, 17 * s)
                text(pt.name, tx, y + 6 * s, title_sz, TD2_WHITE, la)
                Waist.glyph(icon[2], tx, y + 25 * s, 11 * s, TD2_WHITE, math.floor(la * 0.92), 'left', tw, true)
            end
        end

        if not quiet then
            local frac = math.max(0, math.min(1, remain / Hologram.duration))
            rect(tx, y + h - 3 * s, tw * frac, math.max(1, s), sq_col, math.floor(220 * fade))
        end
    end

    function Hologram.pick_warning(state)
        if CFG.warn_badge == false then return nil end
        local fx = M3.effects
        local en = CFG.ui_lang == 'en'
        if state.jam_denied then
            if en then return { key = 'jam_denied', title = 'ACCESS DENIED', desc = 'INSIDE JAMMED ZONE', en = true } end
            return { key = 'jam_denied', title = '访问被拒', desc = '干扰范围内' }
        elseif state.in_jammer then
            if en then return { key = 'jammer', title = 'WARNING!', desc = 'STRATAGEM JAMMER', en = true } end
            return { key = 'jammer', title = '警告！', desc = '战备干扰区域' }
        elseif state.in_cog then
            if en then return { key = 'cog', title = 'WARNING!', desc = 'COGNITIVE DISRUPTOR', en = true } end
            return { key = 'cog', title = '警告！', desc = '认知干扰区域' }
        elseif fx and fx.critical and state.valid_hp ~= false then
            if en then return { key = 'critical', title = 'WARNING!', desc = 'VITAL SIGNS CRITICAL', en = true } end
            return { key = 'critical', title = '警告！', desc = '生命体征危急' }
        end
        return nil
    end

    function Hologram.draw_warning(state, g)
        local warn = Hologram.pick_warning(state)
        if not warn then
            M3.warn_key = nil
            return
        end
        local s = g.s
        local now = state.now or 0
        if M3.warn_key ~= warn.key then
            M3.warn_key = warn.key
            M3.warn_t0 = now
        end
        local age = math.max(0, now - (M3.warn_t0 or now))
        local fade = CFG.reduce_motion and 1 or math.min(1, age / 0.14)
        local alpha = math.floor(255 * fade)

        local w = 196 * s
        local h = 44 * s
        -- Mid-left safe zone: clear of crosshair, bottom-left squad bars, and right waist/comms.
        local x = math.max(16, M3.sw * 0.21)
        local y = math.max(16, math.min(M3.sh - h - 16, M3.sh * 0.54))
        td2_anchor_box(x, y, w, h, s, alpha)

        local sq = 34 * s
        local sq_x, sq_y = x + 10 * s, y + (h - sq) * 0.5
        rect(sq_x, sq_y, sq, sq, TD2_WARN_SQUARE, math.floor(228 * fade))
        Materials.paint('icon_warn_x', sq_x + 6 * s, sq_y + 6 * s, sq - 12 * s, sq - 12 * s, TD2_WHITE, alpha)

        local tx = sq_x + sq + 9 * s
        local tw = w - (tx - x) - 12 * s
        if warn.en then
            Waist.glyph(warn.title, tx, y + 7 * s, 13.5 * s, TD2_WHITE, alpha, 'left', tw, true)
            Waist.glyph(warn.desc, tx, y + 25 * s, 10.5 * s, TD2_WHITE, math.floor(alpha * 0.92), 'left', tw, true)
        else
            text(warn.title, tx, y + 6 * s, fit_size(warn.title, 15 * s, tw, 16 * s), TD2_WHITE, alpha)
            text(warn.desc, tx, y + 23 * s, fit_size(warn.desc, 13 * s, tw, 14 * s), TD2_WHITE, math.floor(alpha * 0.92))
        end
    end
end
