-- Included inside Waist so all geometry shares the same reference scale and glyph metrics.
local function terminal_health(g, state, fx)
    local s = g.s
    local x, y, w = g.bar_x, g.health_y, g.bar_w
    local t = state.now
    if fx.low then
        local warning = fx.critical and TD2_BREAK_RED or AMBER
        local endx = x + w * fx.prev
        line(endx - 3 * s, y + g.hp_h, endx, y + g.hp_h + 3 * s, 1, warning, 240)
        line(endx + 3 * s, y + g.hp_h, endx, y + g.hp_h + 3 * s, 1, warning, 240)
        if state.stims ~= nil then
            local cell_w = g.grid_w * 0.5
            local sx = g.grid_x + cell_w
            local on = fx.quiet and 1 or Motion.ease((t - (fx.onset or t - 1) - 0.06) / 0.10)
            if state.stims > 0 then
                fill(sx + 2 * s, g.body_y + g.body_h - 2 * s, (cell_w - 4 * s) * on, max(1.5, 1.8 * s), AMBER, 210)
            else
                fill(sx + 2 * s, g.body_y + g.body_h - 2 * s, (cell_w - 4 * s) * 0.4 * on, max(1.5, 1.8 * s), TD2_BREAK_RED, 235)
                fill(sx + cell_w * 0.58, g.body_y + g.body_h - 2 * s, (cell_w - 4 * s) * 0.4 * on, max(1.5, 1.8 * s), TD2_BREAK_RED, 235)
            end
        end
    end
    if fx.heal then
        local k = Motion.ease((t - fx.heal) / 0.18)
        local head = fx.origin + (fx.prev - fx.origin) * k
        local heal_col = (fx.stim_alpha and fx.stim_alpha > 0) and TD2_STIM_BLUE or TD2_WHITE
        rect(x + w * head - s, y, 2 * s, g.hp_h, heal_col, 245 * (1 - k))
    end
    -- Displaced edge slivers only; numbers and reticle stay perfectly registered.
    local amount = fx.interference
    if amount == 0 then return end
    local dx = amount * s * (5 + floor(t * 50) % 4)
    local strength = abs(amount)
    local warning = fx.critical and TD2_BREAK_RED or AMBER
    Materials.paint('etch_break', x - 8 * s + dx, y - 6 * s, 0.58 * w, 6 * s, warning, 240 * strength)
    Materials.paint('etch_break', x + w - 58 * s - dx, g.body_y + g.body_h - 5 * s, 58 * s, 6 * s, TD2_WHITE, 175 * strength)
    local phase = floor(t * 32) % 3
    local stripe = y + (2 + phase * 3) * s
    local live = max(3 * s, w * fx.prev)
    rect(x - s, stripe, live + s, 1.8 * s, DARK, 195 * strength)
    rect(x + dx * 1.6, stripe, live, 1.8 * s, warning, 242 * strength)
    if fx.critical then
        rect(g.x + dx * 1.5, g.body_y + 16 * s, 11 * s, 5 * s, TD2_HAIRLINE, 125 * strength)
        rect(g.x + g.total_w + dx - 24 * s, y + 3 * s, 21 * s, 4 * s, TD2_BREAK_RED, 165 * strength)
        Materials.paint('etch_break', g.x + g.total_w - 30 * s + dx, y, 36 * s, 11 * s, TD2_WHITE, 190 * strength)
    end
end

local function terminal_slot(sx, sy, sw, sh, s, info, slot, now, pip)
    local exhausted = not info.unlimited and info.uses == 0
    local cd, remain = cooldown(info)
    local ready = (slot and slot.ready or (not slot and info.ready)) and not exhausted
    local calling = slot and slot.eta ~= nil
    local known = info.valid_base ~= false and (info.cooldown_base or 0) > 0
    local ratio = ready and 1 or ((known and cd > 0 and not exhausted) and (1 - remain) or 0)
    local bar_h = max(1.5, 2 * s)
    local bar_y = sy + sh - bar_h

    -- Cooldown dark vertical veil sweeping down.
    if cd > 0 and not exhausted then
        local veil_h = sh * remain
        if veil_h > 0.5 then
            rect(sx, sy, sw, veil_h, DARK, 108)
        end
    end

    -- Bottom micro progress rail + 2.5.0 gap-closure + TD2 concentrated glow/pulse/sweep.
    local pad = 2 * s
    local inner = sw - pad * 2
    local gap = ready and 0 or 3 * s
    local alpha = ready and 235 or 165
    local join_age = (slot and slot.join) and (now - slot.join) or nil
    if join_age and join_age >= 0 and join_age < 0.42 then
        gap = 4 * s * (1 - Motion.ease(join_age / 0.16))
        alpha = 255
        -- Concentrated bright orange mist glow expanding softly over the ready tile
        Materials.soft('mist_light', sx - 5 * s, sy - 4 * s, sw + 10 * s, sh + 8 * s,
            TD2_ORANGE, 195 * (1 - Motion.ease(join_age / 0.42)))
        -- Fast horizontal phosphor sweep across the tile
        shimmer(sx + 1 * s, sy + 1 * s, sw - 2 * s, sh - 2 * s, slot.join, now, TD2_WHITE)
        -- 1px frame pulse fading from bright white to TD2 orange over 0.36s
        if join_age < 0.36 then
            local k = Motion.ease(join_age / 0.36)
            local pcol = tint(TD2_WHITE, TD2_ORANGE, k)
            local pa = floor(255 * (1 - k * 0.85))
            local th = max(1, 1.3 * s)
            rect(sx, sy, sw, th, pcol, pa)
            rect(sx, sy + sh - th, sw, th, pcol, pa)
            rect(sx, sy, th, sh, pcol, pa)
            rect(sx + sw - th, sy, th, sh, pcol, pa)
        end
    end
    rect(sx, bar_y, sw, bar_h, DARK, 150)
    local bar_col = ready and TD2_ORANGE or (calling and AMBER or TD2_HAIRLINE)
    local fill_w = min(inner * ratio, max(0, inner - gap))
    fill(sx + pad, bar_y, fill_w, bar_h, bar_col, alpha)
    -- Right endpoint tick cap turning bright orange when ready
    rect(sx + sw - pad - max(1, s), bar_y - 1.5 * s, max(1, s), bar_h + 1.5 * s,
        ready and TD2_ORANGE or SILVER, alpha)

    if calling or pip then
        local th = max(1, 1.5 * s)
        rect(sx, sy, sw, th, TD2_ORANGE, 245)
        rect(sx, sy + sh - th, sw, th, TD2_ORANGE, 245)
        rect(sx, sy, th, sh, TD2_ORANGE, 245)
        rect(sx + sw - th, sy, th, sh, TD2_ORANGE, 245)
    elseif exhausted then
        line(sx + 4 * s, sy + sh - 4 * s, sx + sw - 4 * s, sy + 4 * s, max(1, s), SILVER, 190)
    end
end

local function readout(big, x, y, height, width, color)
    local value, unit = big:match('^(%d+)(.*)$')
    if not value then return Waist.glyph(big, x, y, height, color, 255, 'right', width, true) end
    local unitw = glyph_width(unit)
    if not unitw then return Waist.glyph(big, x, y, height, color, 255, 'right', width, true) end
    local pitch = glyphs[48][1]
    for i = 49, 57 do pitch = max(pitch, glyphs[i][1]) end
    pitch = pitch + TRACKING
    local h = min(height, width / (pitch * #value + unitw * 0.56))
    if unit ~= '' then
        Waist.glyph(unit, x, y + 0.05 * h, h * 0.56, color, 255, 'right', nil, true)
        x = x - unitw * h * 0.56
    end
    for i = #value, 1, -1 do
        Waist.glyph(value:sub(i, i), x - pitch * h * 0.5, y, h, color, 255, 'center', nil, true)
        x = x - pitch * h
    end
end
