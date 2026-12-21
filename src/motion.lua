-- A single clock per visible character for pure TD2 visual motion, flashes and state windows.
local Motion = {}
do
    function Motion.ease(t)
        t = math.max(0, math.min(1, t))
        return 1 - (1-t)^3
    end

    -- The same inclusive thresholds drive health, peripheral effects and notifications.
    function Motion.band(hp)
        if hp<=CFG.health.critical_at then return 2 end
        if hp<=CFG.health.low_at then return 1 end
        return 0
    end

    local function num(v)
        local n = tonumber(v)
        if n and n == n and math.abs(n) < math.huge then return n end
    end

    function Motion.update(state)
        local now, hp = state.now or 0, state.health or 0
        local fx = M3.effects
        local band=state.valid_hp==false and 0 or Motion.band(hp)
        local low,critical=band>0,band==2
        local reset = not fx or fx.avatar ~= state.avatar or now < fx.t or now-fx.t > 0.25
            or fx.valid ~= state.valid_hp or fx.quiet ~= CFG.reduce_motion
        if reset then
            fx = {avatar=state.avatar, prev=hp, t=now, valid=state.valid_hp, slots={},
                quiet=CFG.reduce_motion, armed=not low, severe_armed=not critical, critical=critical,
                onset=low and now or nil,
                stim_until=nil, stim_alpha=0, stim_start=nil,
                hit_flash=nil, flash_ammo=nil, flash_pack=nil, flash_grenade=nil, flash_stim=nil,
                shot_kick=0, prev_stims=nil, prev_grenades=nil, prev_pack=nil,
                prev_rounds=nil, prev_mags=nil, prev_bpammo=nil, prev_heat=nil, prev_weapon=nil}
            M3.effects, M3.waist_health = fx, nil
            M3.dirty = true
        end
        local dt = math.max(0, now - fx.t)
        fx.t = now
        if hp ~= fx.prev then M3.dirty = true end
        if hp < fx.prev - 0.001 then
            fx.heal = nil
            fx.hit_flash = now
        elseif hp > fx.prev and not fx.quiet then
            local start = fx.prev
            if fx.heal then
                start = fx.origin + (fx.prev-fx.origin)*Motion.ease((now-fx.heal)/0.18)
            end
            fx.heal, fx.origin = now, start
        end
        if fx.hit_flash and now - fx.hit_flash > 0.12 then fx.hit_flash = nil end

        -- Consumable tracking: stim falling edge opens a temporary TD2 blue health window (~4.0s).
        local stims = num(state.stims)
        if stims ~= nil then
            if fx.prev_stims ~= nil then
                if stims < fx.prev_stims then
                    local dur = tonumber(CFG.stim_blue_dur) or 4.0
                    fx.stim_start = now
                    fx.stim_until = now + dur
                    M3.dirty = true
                elseif stims > fx.prev_stims then
                    fx.flash_stim = now
                end
            end
            fx.prev_stims = stims
        end
        -- Extend slightly while health is actively ticking up inside an open stim window.
        if fx.stim_until and hp > fx.prev + 0.002 and now < fx.stim_until then
            fx.stim_until = math.max(fx.stim_until, now + 0.65)
        end
        if fx.stim_until and now < fx.stim_until then
            local fade_in = fx.quiet and 1 or Motion.ease((now - (fx.stim_start or now)) / 0.12)
            local fade_out = fx.quiet and 1 or math.min(1, (fx.stim_until - now) / 0.45)
            fx.stim_alpha = fade_in * fade_out
        else
            fx.stim_alpha = 0
            fx.stim_until = nil
            fx.stim_start = nil
        end

        local grenades = num(state.grenades)
        if grenades ~= nil then
            if fx.prev_grenades ~= nil and grenades > fx.prev_grenades then
                fx.flash_grenade = now
            end
            fx.prev_grenades = grenades
        end

        local bp = type(state.backpack) == 'table' and num(state.backpack.count) or nil
        if bp ~= nil then
            if fx.prev_pack ~= nil and bp > fx.prev_pack then
                fx.flash_pack = now
            end
            fx.prev_pack = bp
        end

        -- Weapon firing recoil kick (crisp micro-jolt) + ammo refill shimmer sweep.
        local wep = state.weapon
        local rounds = num(state.rounds)
        local mags = num(state.mags)
        local bpammo = num(state.backpack_ammo)
        local hfrac = (state.ammo_type == 'heat' and type(state.heat) == 'table') and num(state.heat.frac) or nil
        local same_wep = (wep ~= nil and fx.prev_weapon == wep)
        local fired = false
        if same_wep then
            if hfrac ~= nil and fx.prev_heat ~= nil then
                if hfrac > fx.prev_heat + 0.012 then fired = true end
            else
                if rounds ~= nil and fx.prev_rounds ~= nil then
                    if rounds < fx.prev_rounds then fired = true
                    elseif rounds > fx.prev_rounds then fx.flash_ammo = now end
                end
                if bpammo ~= nil and fx.prev_bpammo ~= nil then
                    if bpammo < fx.prev_bpammo then fired = true
                    elseif bpammo > fx.prev_bpammo then fx.flash_ammo = now end
                end
            end
            if mags ~= nil and fx.prev_mags ~= nil and mags > fx.prev_mags then
                fx.flash_ammo = now
            end
        end
        fx.prev_weapon = wep
        fx.prev_rounds, fx.prev_mags, fx.prev_bpammo, fx.prev_heat = rounds, mags, bpammo, hfrac

        if fx.quiet then
            fx.shot_kick = 0
        else
            fx.shot_kick = (fx.shot_kick or 0) * math.exp(-24 * dt)
            if fx.shot_kick < 0.005 then fx.shot_kick = 0 end
            if fired then fx.shot_kick = math.min(1.35, fx.shot_kick + 1.0) end
        end

        -- Expire refill flash timers cleanly after 0.32s; keep base canvas animating while active.
        if fx.flash_ammo and now - fx.flash_ammo > 0.32 then fx.flash_ammo = nil end
        if fx.flash_pack and now - fx.flash_pack > 0.32 then fx.flash_pack = nil end
        if fx.flash_grenade and now - fx.flash_grenade > 0.32 then fx.flash_grenade = nil end
        if fx.flash_stim and now - fx.flash_stim > 0.32 then fx.flash_stim = nil end
        if fx.flash_ammo or fx.flash_pack or fx.flash_grenade or fx.flash_stim then
            M3.dirty = true
        end
        if fx.stim_until and ((now - (fx.stim_start or now)) < 0.15 or (fx.stim_until - now) < 0.48) then
            M3.dirty = true
        end
        if fx.hit_flash then M3.dirty = true end

        if hp >= CFG.health.low_at + 0.03 then fx.armed = true end
        if hp >= CFG.health.critical_at + 0.03 then fx.severe_armed=true end
        if low and fx.armed then
            fx.armed, fx.onset = false, now
        elseif critical and fx.severe_armed then
            fx.onset = now
        end
        if critical then fx.severe_armed=false end
        if fx.critical and not critical then fx.onset=nil end
        if fx.critical and not critical and low and not fx.quiet then
            fx.settle,fx.peak=now,fx.edge
        elseif critical or not low then
            fx.settle=nil
        end
        local base=critical and 120 or (low and 58 or 0)
        local was=fx.band
        if not low and was and was>0 then
            fx.fade_at,fx.fade_from=now,fx.edge
        end
        if low then
            fx.red_edge=critical
            fx.fade_at=nil
            local t=now-(fx.onset or now)
            local beat=0
            if not fx.quiet and critical and fx.onset then
                local phase=t%1.45
                beat=54*math.exp(-((phase-0.10)/0.085)^2)+24*math.exp(-((phase-0.32)/0.10)^2)
            elseif not fx.quiet and fx.onset then
                beat=22*math.exp(-t*6)
            end
            fx.edge=base+beat
            if fx.settle then
                local k=Motion.ease((now-fx.settle)/0.21)
                fx.edge=base+(fx.peak-base)*(1-k)
                if k>=1 then fx.settle=nil end
            end
        elseif fx.fade_at and not fx.quiet and now-fx.fade_at<0.32 then
            fx.edge=fx.fade_from*(1-Motion.ease((now-fx.fade_at)/0.32))
        else
            fx.edge,fx.fade_at=0,nil
        end
        fx.low, fx.critical, fx.prev,fx.band = low, critical, hp, band
        if not low then fx.onset = nil end
        if fx.heal and now-fx.heal >= 0.18 then fx.heal = nil end
        fx.interference = 0
        if low and fx.onset and not fx.quiet and CFG.signal_loss and state.valid_hp ~= false then
            local phase = (now-fx.onset) % (critical and 1.45 or 3.4)
            local hit=0
            if phase<0.12 then
                hit=1-Motion.ease((phase-0.052)/0.068)
            elseif critical and phase>0.236 and phase<0.355 then
                hit=-0.62*Motion.ease((phase-0.236)/0.035)*(1-Motion.ease((phase-0.285)/0.07))
            end
            fx.interference=hit*(critical and 1 or 0.56)
        end
        local list = state.stratagems or {}
        for i=1,math.min(#list,CFG.strat.max or 4) do
            local info = list[i]
            local key = info.id or info.name
            if not key or key == '' then key = info.type end
            local slot = fx.slots[i]
            if not slot or key ~= slot.key or info.type ~= slot.kind then
                slot = {key=key, kind=info.type}
                fx.slots[i], M3.dirty = slot, true
            end
            local ready = info.ready
            if info.valid_ready == false then ready = nil end
            if info.uses == 0 and not info.unlimited then ready = false end
            local eta = state.incoming and state.incoming[info.type]
            if eta and eta <= now then eta = nil end
            if eta ~= slot.eta or slot.ready ~= ready then M3.dirty = true end
            -- Independent per-slot ready closure flash (not suppressed by calling/low HP/multi-ready).
            if not fx.quiet and slot.ready == false and ready == true then
                slot.join = now
                M3.dirty = true
            end
            if fx.quiet or ready ~= true or (slot.join and (now < slot.join or now - slot.join >= 0.44)) then
                slot.join = nil
            elseif slot.join then
                M3.dirty = true
            end
            local pip=state.pips and state.pips[info.type]
            if slot.eta ~= eta or slot.pip~=pip then slot.since,slot.pip = now,pip end
            slot.eta, slot.ready = eta, ready
        end
        for i=#list+1,#fx.slots do fx.slots[i] = nil end
        return fx
    end
end
