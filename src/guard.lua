-- DIVIhud 2.8.0 Slice 1 (MITNC-1.0 clean-room, pure Lua 5.1, zero external dependencies).
-- Runtime guard primitives:
--   1. module-level pcall + delayed exponential circuit breaker (2s -> 4s -> 8s -> 16s)
--   2. respawn / world-switch 1.2s settle guard (scalar-only state, never keeps engine handles)
--   3. 0.5s vertical FOV cache (20..120 deg, 52 deg fallback)
--   4. 120 <-> 30 Hz adaptive fx step with fractional phase accumulator (decoupled from sample rate)
--   5. quantized same-pixels early-exit helper (no per-call table allocations)
-- Concatenated via "-- @guard" into division_hud.lua; exposes the local Guard table, no return.
M3.guard = {}
do
    local Guard = M3.guard
    local pcall, type, tonumber, tostring, select, math, os, string =
        pcall, type, tonumber, tostring, select, math, os, string
    local floor, huge, pi = math.floor, math.huge, math.pi

    -- ------------------------------------------------------------------
    -- Tunables (kept on Guard so tests / config can override them)
    -- ------------------------------------------------------------------
    -- 2.8.1: Relaxed for real-world 25-30 FPS (~35-40ms/frame) combat without false circuit trips.
    Guard.BACKOFF_MIN = 1
    Guard.BACKOFF_MAX = 8
    Guard.SLOW_MS = 120
    Guard.SLOW_STREAK_MS = 28
    Guard.SLOW_STREAK_N = 4
    Guard.STABLE_N = 10
    Guard.SETTLE_SEC = 1.2
    Guard.FOV_CACHE_SEC = 0.5
    Guard.FOV_DEFAULT = 52
    Guard.FOV_MIN = 20
    Guard.FOV_MAX = 120
    Guard.MAX_HZ = 120
    Guard.MIN_HZ = 30
    Guard.DEGRADE_MS = 8.0
    Guard.RECOVER_MS = 4.5
    Guard.DEGRADE_FRAMES = 8
    Guard.RECOVER_FRAMES = 30
    Guard.FALLBACK_SEC = 1.0

    -- ------------------------------------------------------------------
    -- Monotonic clock (os.clock when available, injectable for tests)
    -- ------------------------------------------------------------------
    local default_clock = function() return 0 end
    if type(os) == 'table' and type(os.clock) == 'function' then default_clock = os.clock end
    local clock = default_clock

    local function now_time()
        local n = clock()
        if type(n) == 'number' and n == n and n > -huge and n < huge then return n end
        return 0
    end

    function Guard.set_clock(fn)
        if type(fn) == 'function' then clock = fn else clock = default_clock end
    end

    -- ------------------------------------------------------------------
    -- 1. Module-level pcall + delayed exponential circuit breaker
    -- ------------------------------------------------------------------
    local circuits = {}

    local function key_of(name)
        local t = type(name)
        if t == 'string' or t == 'number' or t == 'boolean' then return name end
        if name == nil then return '?' end
        local ok, s = pcall(tostring, name)
        if not ok or type(s) ~= 'string' then s = t end
        if #s > 48 then s = string.sub(s, 1, 48) end
        return s
    end

    local function new_circuit(name)
        return { name = name, fails = 0, trips = 0, backoff = Guard.BACKOFF_MIN,
            open_until = 0, slow_streak = 0, stable = 0, last_ms = 0,
            last_err = nil, last_reason = nil }
    end

    -- Opens the circuit for the current backoff window and advances it (capped at BACKOFF_MAX).
    local function trip(slot, name, reason, now, err)
        local used = slot.backoff
        if type(used) ~= 'number' or used < Guard.BACKOFF_MIN then used = Guard.BACKOFF_MIN end
        slot.trips = slot.trips + 1
        slot.open_until = now + used
        slot.slow_streak = 0
        slot.stable = 0
        slot.last_reason = reason
        local nxt = used * 2
        if nxt > Guard.BACKOFF_MAX then nxt = Guard.BACKOFF_MAX end
        slot.backoff = nxt
        local cb = Guard.on_trip
        if type(cb) == 'function' then pcall(cb, name, reason, used, err) end
        return used
    end

    -- Optional callback: Guard.on_trip(name, reason, backoff, err)
    Guard.on_trip = nil

    function Guard.run(name, fn, a, b, c, d)
        if type(fn) ~= 'function' then return false, 'bad_function' end
        local key = key_of(name)
        local slot = circuits[key]
        local t0 = now_time()
        if slot ~= nil and t0 < slot.open_until then
            return false, 'circuit_open'
        end
        if slot == nil then
            slot = new_circuit(key)
            circuits[key] = slot
        end
        local ok, r1, r2, r3 = pcall(fn, a, b, c, d)
        local t1 = now_time()
        local ms = (t1 - t0) * 1000
        if ms ~= ms or ms < 0 then ms = 0 end
        slot.last_ms = ms
        if not ok then
            slot.fails = slot.fails + 1
            slot.last_err = r1
            trip(slot, key, 'error', t1, r1)
            return false, r1
        end
        if ms >= Guard.SLOW_MS then
            -- Single stall >= 50ms: open the breaker immediately, still deliver the result.
            trip(slot, key, 'slow', t1)
            return true, r1, r2, r3
        end
        if ms >= Guard.SLOW_STREAK_MS then
            slot.stable = 0
            slot.slow_streak = slot.slow_streak + 1
            if slot.slow_streak >= Guard.SLOW_STREAK_N then
                trip(slot, key, 'slow', t1)
            end
            return true, r1, r2, r3
        end
        -- Fast clean call: clear the slow streak and let backoff recover to 2s.
        slot.slow_streak = 0
        slot.stable = slot.stable + 1
        if slot.stable >= Guard.STABLE_N or t1 >= slot.open_until then
            slot.backoff = Guard.BACKOFF_MIN
        end
        return true, r1, r2, r3
    end

    -- Read-only snapshot of one breaker (a fresh copy; mutating it never touches state).
    function Guard.circuit_state(name)
        local key = key_of(name)
        local s = circuits[key]
        local now = now_time()
        if s == nil then
            return { name = key, open = false, open_until = 0, slow_streak = 0,
                fails = 0, trips = 0, last_ms = 0, backoff = Guard.BACKOFF_MIN,
                last_err = nil, last_reason = nil, remaining = 0 }
        end
        local open = now < s.open_until
        return { name = key, open = open, open_until = s.open_until,
            slow_streak = s.slow_streak, fails = s.fails, trips = s.trips,
            last_ms = s.last_ms, backoff = s.backoff, last_err = s.last_err,
            last_reason = s.last_reason,
            remaining = open and (s.open_until - now) or 0 }
    end

    function Guard.reset_circuits()
        circuits = {}
    end

    -- ------------------------------------------------------------------
    -- 2. Respawn / world-switch 1.2s settle guard (scalars only)
    -- ------------------------------------------------------------------
    local life = { avatar = nil, world = nil, settled_at = 0 }

    -- Normalize any identity to a plain number / string / boolean / nil.
    -- Engine handles (userdata / tables) are reduced to a short tostring tag
    -- and the original reference is never retained.
    local function scalar(v)
        local t = type(v)
        if t == 'number' then
            if v ~= v then return 'nan' end
            return v
        elseif t == 'string' or t == 'boolean' then
            return v
        elseif v == nil then
            return nil
        end
        local ok, s = pcall(tostring, v)
        if not ok or type(s) ~= 'string' then s = t end
        if #s > 64 then s = string.sub(s, 1, 64) end
        return s
    end

    local function norm_now(now)
        local t = tonumber(now)
        if t == nil or t ~= t or t == huge or t == -huge then return now_time() end
        return t
    end

    -- Returns changed (avatar/world identity scalar changed), settled (now >= settled_at).
    function Guard.life(avatar_id, world_key, in_mission, now)
        local a, w = scalar(avatar_id), scalar(world_key)
        local t = norm_now(now)
        local changed = (a ~= life.avatar) or (w ~= life.world)
        life.avatar, life.world = a, w
        if changed or in_mission ~= true then
            life.settled_at = t + Guard.SETTLE_SEC
        end
        return changed, t >= life.settled_at
    end

    function Guard.settled(now)
        return norm_now(now) >= life.settled_at
    end

    function Guard.settle_remaining(now)
        local r = life.settled_at - norm_now(now)
        if r < 0 then return 0 end
        return r
    end

    function Guard.life_reset()
        life.avatar, life.world, life.settled_at = nil, nil, 0
    end

    -- ------------------------------------------------------------------
    -- 3. FOV 0.5s cache (20..120 degrees, default 52 degrees)
    -- ------------------------------------------------------------------
    local fov_deg = Guard.FOV_DEFAULT
    local fov_rad = fov_deg * pi / 180
    local fov_at = nil

    local function get_app(sr) return sr.Application end

    local function get_setting(app)
        local fn = app.user_setting
        if fn == nil then return nil end
        return fn('vertical_fov')
    end

    local function get_legacy(sr)
        local us = sr.user_settings
        if us == nil then return nil end
        return us.config
    end

    local function get_config_fov(cfg) return cfg.vertical_fov end

    local function fetch_fov(sr)
        if sr == nil then return nil end
        local ok, app = pcall(get_app, sr)
        if ok and app ~= nil then
            local ok2, v = pcall(get_setting, app)
            if ok2 and v ~= nil then return v end
        end
        -- Legacy fallback path: user_settings.config.vertical_fov
        local ok3, cfg = pcall(get_legacy, sr)
        if ok3 and cfg ~= nil then
            local ok4, v = pcall(get_config_fov, cfg)
            if ok4 then return v end
        end
        return nil
    end

    function Guard.fov(sr, now)
        local t = norm_now(now)
        local cached = fov_at
        if cached == nil or t < cached or (t - cached) >= Guard.FOV_CACHE_SEC then
            local ok, v = pcall(fetch_fov, sr)
            local deg = nil
            if ok then
                local n = tonumber(v)
                if n ~= nil and n == n and n >= Guard.FOV_MIN and n <= Guard.FOV_MAX then deg = n end
            end
            if deg == nil then deg = Guard.FOV_DEFAULT end
            fov_deg = deg
            fov_rad = deg * pi / 180
            fov_at = t
        end
        return fov_deg, fov_rad
    end

    function Guard.reset_fov()
        fov_deg = Guard.FOV_DEFAULT
        fov_rad = fov_deg * pi / 180
        fov_at = nil
    end

    -- ------------------------------------------------------------------
    -- 4. 120 <-> 30 Hz adaptive fx step + fractional phase accumulator
    -- ------------------------------------------------------------------
    local fx_phase = 0   -- fractional phase in [0, 1)
    local fx_gap = 0     -- seconds since last due, for the 1 Hz fallback
    local fx_hz = 120    -- current adaptive target
    local fx_slow = 0    -- consecutive slow frames (>= DEGRADE_MS)
    local fx_fast = 0    -- consecutive fast frames (<= RECOVER_MS)

    -- mode: 'auto' (default) | '120' | '60' | '30' | 'off' | number 0..100 (percent of MAX_HZ)
    -- returns nil for adaptive/auto, otherwise the explicit target Hz.
    local function mode_hz(mode)
        if mode == nil then return nil end
        local t = type(mode)
        if t == 'string' then
            local m = string.lower(mode)
            if m == '' or m == 'auto' then return nil end
            if m == 'off' or m == 'none' then return 0 end
            if m == '120' or m == '120hz' then return 120 end
            if m == '60' or m == '60hz' then return 60 end
            if m == '30' or m == '30hz' then return 30 end
            local n = tonumber(m)
            if n == nil or n ~= n then return nil end
            if n < 0 then n = 0 elseif n > 100 then n = 100 end
            return Guard.MAX_HZ * n / 100
        elseif t == 'number' then
            if mode ~= mode then return nil end
            local n = mode
            if n < 0 then n = 0 elseif n > 100 then n = 100 end
            return Guard.MAX_HZ * n / 100
        end
        return nil
    end

    function Guard.fx_reset()
        fx_phase, fx_gap, fx_hz, fx_slow, fx_fast = 0, 0, Guard.MAX_HZ, 0, 0
    end

    function Guard.fx_step(dt, mode, frame_ms)
        local d = tonumber(dt)
        local explicit = mode_hz(mode)
        if d == nil or d ~= d or d <= 0 or d > 1 then
            -- Invalid / stalled frame: drop the phase so the next frame never bursts to catch up.
            fx_phase, fx_gap = 0, 0
            if explicit ~= nil then return false, explicit end
            return false, fx_hz
        end
        local hz
        if explicit == nil then
            -- 'auto': hysteresis between 120 Hz and 30 Hz.
            local fm = tonumber(frame_ms)
            if fm ~= nil and fm == fm and fm >= 0 and fm < huge then
                if fm >= Guard.DEGRADE_MS then
                    fx_fast = 0
                    if fx_hz > Guard.MIN_HZ then
                        fx_slow = fx_slow + 1
                        if fx_slow >= Guard.DEGRADE_FRAMES then
                            fx_hz, fx_slow = Guard.MIN_HZ, 0
                        end
                    else
                        fx_slow = 0
                    end
                elseif fm <= Guard.RECOVER_MS then
                    fx_slow = 0
                    if fx_hz < Guard.MAX_HZ then
                        fx_fast = fx_fast + 1
                        if fx_fast >= Guard.RECOVER_FRAMES then
                            fx_hz, fx_fast = Guard.MAX_HZ, 0
                        end
                    else
                        fx_fast = 0
                    end
                else
                    fx_slow, fx_fast = 0, 0
                end
            end
            hz = fx_hz
        else
            hz = explicit
        end

        fx_gap = fx_gap + d
        local due = false
        if hz > 0 then
            fx_phase = fx_phase + d * hz
            if fx_phase >= 1 then due = true end
        end
        if not due and fx_gap >= Guard.FALLBACK_SEC then due = true end
        if due then
            if fx_phase >= 1 then
                fx_phase = fx_phase - floor(fx_phase)
            else
                fx_phase = 0
            end
            fx_gap = 0
        end
        return due, hz
    end

    -- ------------------------------------------------------------------
    -- 5. Quantized same-pixels early-exit helper (zero per-call allocation)
    -- ------------------------------------------------------------------
    function Guard.pixel_slot()
        return {}
    end

    -- slot: caller-owned cache table; n: item count (clamped 0..16); ...: scalars
    -- Returns true when every quantized item equals last call's value (skip redraw),
    -- otherwise updates slot in place and returns false.
    function Guard.same_pixels(slot, n, ...)
        if type(slot) ~= 'table' then return false end
        local count = tonumber(n)
        if count == nil or count ~= count then return false end
        count = floor(count)
        if count < 0 then count = 0 elseif count > 16 then count = 16 end
        local avail = select('#', ...)
        if count > avail then count = avail end
        if count == 0 then
            slot.n = 0
            return true
        end
        local same = slot.n == count
        if same then
            for i = 1, count do
                local v = select(i, ...)
                local t = type(v)
                local stored = slot[i]
                if t == 'number' then
                    if stored ~= floor(v + 0.5) then same = false; break end
                elseif t == 'string' or t == 'boolean' then
                    if stored ~= v then same = false; break end
                else
                    -- nil and non-scalar values (never retain table/userdata references)
                    if stored ~= nil then same = false; break end
                end
            end
        end
        if same then
            slot.n = count
            return true
        end
        for i = 1, count do
            local v = select(i, ...)
            local t = type(v)
            if t == 'number' then
                slot[i] = floor(v + 0.5)
            elseif t == 'string' or t == 'boolean' then
                slot[i] = v
            else
                slot[i] = nil
            end
        end
        slot.n = count
        return false
    end
end
