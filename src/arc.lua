-- DIVIhud 2.8.0 Slice 4A (MITNC-1.0 clean-room, pure Lua 5.1, no external dependencies).
-- Pure 2D math + TD2 drawing helpers:
--   1. 4-sample local pinhole basis (make_basis / project_basis)
--   2. Liang-Barsky line clipping against avoidance rectangles (clip_line)
--   3. Throw preview: weapon_selected detection, armor multiplier table, launch
--      params, analytic damped/drag-free arc sampling (no heightmap, no bounce/fuze)
--   4. TD2 drawing: dashed #FBEBE1 arc + #E98231 landing marker / distance plaque,
--      plus D.strikes() landing / Eagle route / Orbital ring overlays.
-- Concatenated into the main chunk; exposes M3.arc, adds no top-level locals.
M3.arc = {}
do
    local Arc = M3.arc

    local abs, sqrt, floor = math.abs, math.sqrt, math.floor
    local sin, cos, asin, atan2 = math.sin, math.cos, math.asin, math.atan2
    local exp, pi, huge = math.exp, math.pi, math.huge
    local min, max = math.min, math.max
    local type, tonumber, tostring, pcall = type, tonumber, tostring, pcall
    local str_format, str_lower = string.format, string.lower

    local DEG = pi / 180
    local COLOR_ARC = { 251, 235, 225 }    -- #FBEBE1 warm white
    local COLOR_ORANGE = { 233, 130, 49 }  -- #E98231 tactical orange
    local COLOR_DANGER = { 185, 60, 76 }   -- #B93C4C restrained dark red

    Arc.MAX_RANGE = 115
    Arc.MAX_STEPS = 120
    Arc.DEFAULT_STEPS = 110
    Arc.STEP_DT = 0.02
    Arc.GRAVITY = 9.81
    Arc.DAMP = 0.15
    Arc.AIM_LIFT_DEG = 4.7
    Arc.PITCH_LIMIT_DEG = 50

    local function finite(v)
        v = tonumber(v)
        if v and v == v and v > -huge and v < huge then return v end
        return nil
    end

    local function clamp(v, lo, hi)
        if v < lo then return lo end
        if v > hi then return hi end
        return v
    end

    -- Lua functions are functions; host bridges may expose callables as userdata/table.
    local function callable(v)
        local t = type(v)
        if t == 'function' then return true end
        if t ~= 'userdata' and t ~= 'table' then return false end
        local ok, mt = pcall(getmetatable, v)
        return ok and type(mt) == 'table' and mt.__call ~= nil
    end

    -- Accept {x=,y=,z=} (including DataHub pos objects with _p) and {x,y,z}.
    local function xyz(p)
        if type(p) ~= 'table' then return nil end
        local x = finite(p.x)
        local y = finite(p.y)
        local z = finite(p.z)
        if x == nil then x = finite(p[1]) end
        if y == nil then y = finite(p[2]) end
        if z == nil then z = finite(p[3]) end
        if not (x and y and z) then return nil end
        return x, y, z
    end

    local function xyz2(p)
        if type(p) ~= 'table' then return nil end
        local x = finite(p.x)
        local y = finite(p.y)
        if x == nil then x = finite(p[1]) end
        if y == nil then y = finite(p[2]) end
        if not (x and y) then return nil end
        return x, y
    end

    -- ================================================================
    -- 1. Local pinhole basis
    -- ================================================================
    -- In a pinhole camera, [u*w, v*w, w] (w = camera depth) is affine in
    -- world position. Four samples (origin and its three unit neighbours)
    -- therefore recover the local projective numerator basis:
    --   U = u0 + ux*dx + uy*dy + uz*dz
    --   V = v0 + vx*dx + vy*dy + vz*dz
    --   W = w0 + wx*dx + wy*dy + wz*dz
    --   u = U / W, v = V / W, depth = W
    local function sample_project(fn, x, y, z)
        if not callable(fn) then return nil end
        local ok, a, b, c = pcall(fn, x, y, z)
        if not ok then return nil end
        if type(a) == 'table' then
            c = c or a.depth or a.d
            local nu, nv = a.u, a.v
            if nu == nil then nu = a.x end
            if nv == nil then nv = a.y end
            if nu == nil then nu = a[1] end
            if nv == nil then nv = a[2] end
            a, b = nu, nv
        end
        local u, v, d = finite(a), finite(b), finite(c)
        if not (u and v and d) then return nil end
        return u, v, d
    end

    function Arc.make_basis(origin, project_fn)
        local ox, oy, oz = xyz(origin)
        if not ox or not callable(project_fn) then return nil end

        local u0, v0, d0 = sample_project(project_fn, ox, oy, oz)
        local u1, v1, d1 = sample_project(project_fn, ox + 1, oy, oz)
        local u2, v2, d2 = sample_project(project_fn, ox, oy + 1, oz)
        local u3, v3, d3 = sample_project(project_fn, ox, oy, oz + 1)
        if not (u0 and u1 and u2 and u3) then return nil end

        local U0, V0 = u0 * d0, v0 * d0
        local U1, V1 = u1 * d1, v1 * d1
        local U2, V2 = u2 * d2, v2 * d2
        local U3, V3 = u3 * d3, v3 * d3

        return {
            ox = ox, oy = oy, oz = oz,
            u0 = U0, ux = U1 - U0, uy = U2 - U0, uz = U3 - U0,
            v0 = V0, vx = V1 - V0, vy = V2 - V0, vz = V3 - V0,
            w0 = d0, wx = d1 - d0, wy = d2 - d0, wz = d3 - d0,
            origin = { x = ox, y = oy, z = oz },
        }
    end

    function Arc.project_basis(basis, x, y, z)
        if type(basis) ~= 'table' then return nil end
        local ox, oy, oz = finite(basis.ox), finite(basis.oy), finite(basis.oz)
        local px, py, pz = finite(x), finite(y), finite(z)
        if not (ox and oy and oz and px and py and pz) then return nil end
        -- Precomputed unit-offset basis: U/V numerators and the shared
        -- homogeneous denominator, then two divisions (u = U/W, v = V/W).
        local dx, dy, dz = px - ox, py - oy, pz - oz
        local w = basis.w0 + basis.wx * dx + basis.wy * dy + basis.wz * dz
        if not (w == w and w > 0.5 + 1e-9 and w < huge) then return nil end
        local u = (basis.u0 + basis.ux * dx + basis.uy * dy + basis.uz * dz) / w
        local v = (basis.v0 + basis.vx * dx + basis.vy * dy + basis.vz * dz) / w
        if not (u == u and v == v and abs(u) < huge and abs(v) < huge) then return nil end
        return u, v, w
    end

    -- ================================================================
    -- 2. Liang-Barsky segment clipping against avoidance rectangles
    -- ================================================================
    local function rect_bounds(o)
        if type(o) ~= 'table' then return nil end
        local x = finite(o.x)
        local y = finite(o.y)
        local w = finite(o.w)
        local h = finite(o.h)
        if x == nil then x = finite(o[1]) end
        if y == nil then y = finite(o[2]) end
        if w == nil then w = finite(o.width) or finite(o[3]) end
        if h == nil then h = finite(o.height) or finite(o[4]) end
        if not (x and y and w and h) then return nil end
        if w < 0 then x = x + w; w = -w end
        if h < 0 then y = y + h; h = -h end
        if w <= 0 or h <= 0 then return nil end
        return x, y, x + w, y + h
    end

    function Arc.clip_line(x1, y1, x2, y2, obstacles)
        x1, y1, x2, y2 = finite(x1), finite(y1), finite(x2), finite(y2)
        if not (x1 and y1 and x2 and y2) then return {} end

        local dx, dy = x2 - x1, y2 - y1
        local intervals = {}
        local list = obstacles

        if type(list) == 'table' then
            local single = (list[1] == nil and (list.x ~= nil or list.w ~= nil))
            local n = single and 1 or #list
            for i = 1, n do
                local o = single and list or list[i]
                local xmin, ymin, xmax, ymax = rect_bounds(o)
                if xmin then
                    local t0, t1 = 0, 1
                    local ok = true
                    if dx == 0 then
                        if x1 < xmin or x1 > xmax then ok = false end
                    else
                        local a = (xmin - x1) / dx
                        local b = (xmax - x1) / dx
                        if a > b then a, b = b, a end
                        if a > t0 then t0 = a end
                        if b < t1 then t1 = b end
                        if t0 >= t1 then ok = false end
                    end
                    if ok then
                        if dy == 0 then
                            if y1 < ymin or y1 > ymax then ok = false end
                        else
                            local a = (ymin - y1) / dy
                            local b = (ymax - y1) / dy
                            if a > b then a, b = b, a end
                            if a > t0 then t0 = a end
                            if b < t1 then t1 = b end
                            if t0 >= t1 then ok = false end
                        end
                    end
                    if ok then
                        if t0 < 0 then t0 = 0 end
                        if t1 > 1 then t1 = 1 end
                        if t1 - t0 > 1e-9 then
                            intervals[#intervals + 1] = { t0, t1 }
                        end
                    end
                end
            end
        end

        if #intervals == 0 then
            return { { x1 = x1, y1 = y1, x2 = x2, y2 = y2 } }
        end

        -- Insertion sort hidden intervals by entry parameter.
        for i = 2, #intervals do
            local v = intervals[i]
            local j = i - 1
            while j >= 1 and intervals[j][1] > v[1] do
                intervals[j + 1] = intervals[j]
                j = j - 1
            end
            intervals[j + 1] = v
        end

        -- Union hidden intervals and emit their complement inside [0, 1].
        local segs = {}
        local cursor = 0
        for i = 1, #intervals do
            local a, b = intervals[i][1], intervals[i][2]
            if b > cursor then
                if a > cursor + 1e-7 then
                    segs[#segs + 1] = {
                        x1 = x1 + dx * cursor, y1 = y1 + dy * cursor,
                        x2 = x1 + dx * a, y2 = y1 + dy * a,
                    }
                end
                if b > cursor then cursor = b end
            end
        end
        if cursor < 1 - 1e-7 then
            segs[#segs + 1] = {
                x1 = x1 + dx * cursor, y1 = y1 + dy * cursor,
                x2 = x2, y2 = y2,
            }
        end
        return segs
    end

    -- ================================================================
    -- 3. Throw model
    -- ================================================================
    -- 2.8.4 (P0 crash fix): HD2Data `player.unit` is an integer ID, NOT a Stingray Unit userdata.
    -- Passing an int/string into Stingray Unit.animation_* triggers an unrecoverable C++ crash
    -- (pcall cannot catch it). Require a live userdata with an animation state machine.
    function Arc.detect_throw_kind(sr, avatar_unit)
        if sr == nil or type(avatar_unit) ~= 'userdata' then return nil end
        local Unit = sr.Unit
        if type(Unit) ~= 'table' or type(Unit.animation_get_variable) ~= 'function' then return nil end
        if type(Unit.alive) == 'function' then
            local oka, alive = pcall(Unit.alive, avatar_unit)
            if not oka or alive ~= true then return nil end
        end
        if type(Unit.has_animation_state_machine) == 'function' then
            local okh, has_sm = pcall(Unit.has_animation_state_machine, avatar_unit)
            if not okh or has_sm ~= true then return nil end
        end
        local value
        if type(Unit.animation_find_variable) == 'function' then
            local okf, idx = pcall(Unit.animation_find_variable, avatar_unit, 'weapon_selected')
            if okf and type(idx) == 'number' and idx >= 0 then
                local okg, v = pcall(Unit.animation_get_variable, avatar_unit, idx)
                if okg and v ~= nil then value = v end
            end
        end
        if value == nil then
            local ok, v = pcall(Unit.animation_get_variable, avatar_unit, 'weapon_selected')
            if ok then value = v end
        end
        value = finite(value)
        if value == 40 then return 'stratagem_ball' end
        if value == 41 then return 'grenade_throw' end
        if value == 42 then return 'heavy_grenade_throw' end
        return nil
    end

    -- Static armor whitelist.  IDs are public armor-set names (normalised to
    -- lower-case); numeric in-game armor_set IDs can be filled into `ids`, or
    -- appended at runtime through Arc.extra_armors[id] = multiplier.  The
    -- `slots` table keeps the common +30% Servo-Assisted (1.3x) and a reserved
    -- +20% (1.2x) row so new passives only need one config entry.
    Arc.ARMOR_BOOST = {
        default = 1.0,
        slots = {
            servo_assisted = 1.3, -- +30% throwing range
            throw_20 = 1.2,       -- reserved +20% boost slot
        },
        names = {
            ['tr-62 knight'] = 1.3,
            ['tr-117 alpha commander'] = 1.3,
            ['sa-25 steel trooper'] = 1.3,
            ['sa-32 dynamo'] = 1.3,
        },
        -- Objective signed 32-bit armor_set IDs for Servo-Assisted / throw-range passives (fact table only).
        ids = {
            [-622549180] = 1.3,
            [-222833675] = 1.3,
            [1010744048] = 1.3,
            [1400802885] = 1.3,
            [337681978] = 1.3,
            [1934028230] = 1.3,
            [190632838] = 1.3,
            [-972263315] = 1.2,
            [1247043334] = 1.2,
            [182347545] = 1.2,
        },
    }
    Arc.extra_armors = {}

    local function table_pick(t, key)
        if type(t) ~= 'table' or key == nil then return nil end
        local v = t[key]
        if type(v) == 'table' then v = v.mult or v.boost or v.value end
        v = finite(v)
        if v and v > 0 then return v end
        return nil
    end

    function Arc.armor_boost(armor_id, boost)
        local b = finite(boost)
        if b and b > 0 then return b end
        local cfg = type(Arc.ARMOR_BOOST) == 'table' and Arc.ARMOR_BOOST or {}
        local default = finite(cfg.default) or 1.0
        if default <= 0 then default = 1.0 end
        if armor_id == nil then return default end

        local extra = type(Arc.extra_armors) == 'table' and Arc.extra_armors or {}
        local v = table_pick(extra, armor_id)
        if v then return v end
        v = table_pick(cfg.ids, armor_id) or table_pick(cfg.slots, armor_id)
        if v then return v end

        if type(armor_id) == 'string' then
            local key = str_lower(armor_id)
            v = table_pick(extra, key) or table_pick(cfg.names, key) or table_pick(cfg.slots, key)
            if v then return v end
            local numid = tonumber(key)
            if numid ~= nil then
                v = table_pick(extra, numid) or table_pick(cfg.ids, numid)
                if v then return v end
            end
        else
            local key = tostring(armor_id)
            v = table_pick(cfg.names, key) or table_pick(extra, key)
            if v then return v end
        end
        return default
    end

    function Arc.launch_params(kind, pos, forward, vel, boost)
        local px, py, pz = xyz(pos)
        if not px or type(forward) ~= 'table' then return nil end
        local fx = finite(forward.x); if fx == nil then fx = finite(forward[1]) or 0 end
        local fy = finite(forward.y); if fy == nil then fy = finite(forward[2]) or 0 end
        local fz = finite(forward.z); if fz == nil then fz = finite(forward[3]) or 0 end

        local vx, vy, vz = 0, 0, 0
        if type(vel) == 'table' then
            vx = finite(vel.x); if vx == nil then vx = finite(vel[1]) or 0 end
            vy = finite(vel.y); if vy == nil then vy = finite(vel[2]) or 0 end
            vz = finite(vel.z); if vz == nil then vz = finite(vel[3]) or 0 end
        end

        local fh = sqrt(fx * fx + fy * fy)
        local hx, hy = 1, 0
        if fh > 1e-9 then hx, hy = fx / fh, fy / fh end

        local along = vx * hx + vy * hy
        local lateral = vx * (-hy) + vy * hx
        local along_term = 0.2
        if along > 0 then along_term = 0.4 end
        local step = 1.4 + along_term * clamp(along / 6, -1, 1)
        local d = (kind == 'heavy_grenade_throw') and 11 or 20

        local b = finite(boost)
        if not (b and b > 0) then
            if boost ~= nil then b = Arc.armor_boost(boost) end
        end
        if not (b and b > 0) then b = 1.0 end
        local speed = sqrt(18 * (0.1 + (d - 0.1) * step)) * b

        local pitch = asin(clamp(fz, -1, 1))
        local limit = Arc.PITCH_LIMIT_DEG * DEG
        if pitch > limit then pitch = limit elseif pitch < -limit then pitch = -limit end
        local elevation = pitch + Arc.AIM_LIFT_DEG * DEG

        local side = clamp(0.40 * lateral, -3.2, 3.2)
        local carry_z = clamp(0.45 * vz, -1.6, 1.8)
        local horiz = speed * cos(elevation)

        local sp, cp = sin(pitch), cos(pitch)
        local fwd_off = 0.76 * cp - 0.97 * sp
        local right_off = 0.45 - 0.30 * sp
        local rx, ry = hy, -hx
        local ox = px + hx * fwd_off + rx * right_off
        local oy = py + hy * fwd_off + ry * right_off
        local oz = pz + max(0.16, 1.16 + 0.76 * sp + 0.97 * cp)

        return {
            origin = { x = ox, y = oy, z = oz },
            velocity = {
                x = hx * horiz - hy * side,
                y = hy * horiz + hx * side,
                z = speed * sin(elevation) + carry_z,
            },
            speed = speed,
            kind = kind,
            pitch = pitch,
            elevation = elevation,
            step = step,
            d = d,
            boost = b,
        }
    end

    function Arc.sample_arc(origin, velocity, kind, aim_hit, ground_z, max_steps)
        local ox, oy, oz = xyz(origin)
        local vx, vy, vz = xyz(velocity)
        if not ox or not vx then return nil end

        local ground = finite(ground_z)
        if not ground then ground = oz - 1.2 end
        local steps = floor(finite(max_steps) or Arc.DEFAULT_STEPS)
        if steps < 2 then steps = 2 end
        if steps > Arc.MAX_STEPS then steps = Arc.MAX_STEPS end

        local damp = (kind == 'stratagem_ball') and Arc.DAMP or 0
        local g = Arc.GRAVITY
        local dt = Arc.STEP_DT
        local cap = Arc.MAX_RANGE
        local pts = { { x = ox, y = oy, z = oz } }

        if oz <= ground and vz <= 0 then
            local land = { x = ox, y = oy, z = ground }
            local last = { x = ox, y = oy, z = ground }
            pts[#pts + 1] = last
            return { pts = pts, land = land, dist = 0, kind = kind, steps = 0, truncated = 'ground', damp = damp }
        end

        -- Optional fresh aim-hit truncation (height plane / forward ray).
        local ax, ay, az, aim_dist, aim_ok, aim_tol_xy, aim_tol_above = nil, nil, nil, nil, false, 1.25, 1.2
        if type(aim_hit) == 'table' then
            local hx, hy, hz = xyz(aim_hit)
            local fresh = true
            if type(aim_hit.fresh) == 'boolean' and not aim_hit.fresh then fresh = false end
            local age = finite(aim_hit.age)
            if age and age > 1.0 then fresh = false end
            if hx and fresh then
                local ddx, ddy = hx - ox, hy - oy
                local dh = sqrt(ddx * ddx + ddy * ddy)
                local vh = sqrt(vx * vx + vy * vy)
                local aligned = true
                if vh > 1e-6 and dh > 1e-6 then
                    aligned = (ddx * vx + ddy * vy) >= 0.85 * dh * vh
                end
                if dh >= 0.3 and dh <= cap and aligned and hz >= ground - 1.0 and hz <= oz + 80 then
                    ax, ay, az = hx, hy, hz
                    if az < ground then az = ground end
                    aim_dist = sqrt((ax - ox) * (ax - ox) + (ay - oy) * (ay - oy))
                    if aim_dist >= 0.3 then
                        aim_ok = true
                        aim_tol_xy = max(1.25, aim_dist * 0.08)
                        aim_tol_above = 1.2 + aim_dist * 0.10
                    end
                end
            end
        end

        local uhx, uhy = 0, 0
        local vh = sqrt(vx * vx + vy * vy)
        if vh > 1e-9 then uhx, uhy = vx / vh, vy / vh end

        local px, py, pz = ox, oy, oz
        local svx, svy, svz = vx, vy, vz
        local land, reason, used = nil, nil, 0

        for step_i = 1, steps do
            used = step_i
            local nx, ny, nz, nvx, nvy, nvz
            if damp > 0 then
                local decay = exp(-damp * dt)
                local k = (1 - decay) / damp
                local gterm = (dt - k) / damp
                nx = px + svx * k
                ny = py + svy * k
                nz = pz + svz * k - g * gterm
                nvx = svx * decay
                nvy = svy * decay
                nvz = svz * decay - g * k
            else
                nx = px + svx * dt
                ny = py + svy * dt
                nz = pz + svz * dt - 0.5 * g * dt * dt
                nvx = svx
                nvy = svy
                nvz = svz - g * dt
            end

            local dxs, dys, dzs = nx - px, ny - py, nz - pz
            local cut_f, cut_reason, cut_snap = nil, nil, nil

            -- Candidate A: descending crossing of the aim height near the aim xy.
            if aim_ok and pz > nz and pz >= az and nz <= az then
                local f = (pz - az) / (pz - nz)
                if f >= 0 and f <= 1 then
                    local qx, qy = px + dxs * f, py + dys * f
                    local ddx, ddy = qx - ax, qy - ay
                    if ddx * ddx + ddy * ddy <= aim_tol_xy * aim_tol_xy then
                        cut_f, cut_reason, cut_snap = f, 'aim', { x = ax, y = ay, z = az }
                    end
                end
            end

            -- Candidate B: ground plane crossing.
            if nvz <= 0 and nz <= ground and (pz > ground or nz < pz or pz <= ground) then
                local f
                if pz > nz then f = clamp((pz - ground) / (pz - nz), 0, 1) else f = 0 end
                if not cut_f or f < cut_f then
                    cut_f = f
                    cut_reason = 'ground'
                    cut_snap = { x = px + dxs * f, y = py + dys * f, z = ground }
                end
            end

            -- Candidate C: horizontal range cap (115 m from launch origin).
            local hp = sqrt((px - ox) * (px - ox) + (py - oy) * (py - oy))
            local hn = sqrt((nx - ox) * (nx - ox) + (ny - oy) * (ny - oy))
            if hn > cap and hn > hp then
                local f = clamp((cap - hp) / (hn - hp), 0, 1)
                if not cut_f or f < cut_f then
                    cut_f = f
                    cut_reason = 'range'
                    cut_snap = { x = px + dxs * f, y = py + dys * f, z = pz + dzs * f }
                end
            end

            -- Candidate D: at the aim's horizontal ray distance, the arc is at or
            -- below the aim-height band -> truncate onto the aim point.
            if aim_ok and vh > 1e-9 then
                local sp = (px - ox) * uhx + (py - oy) * uhy
                local sn = (nx - ox) * uhx + (ny - oy) * uhy
                if sn >= aim_dist and sn > sp then
                    local f = clamp((aim_dist - sp) / (sn - sp), 0, 1)
                    local h = pz + dzs * f
                    if h <= az + aim_tol_above and h >= az - 2.5 then
                        if not cut_f or f < cut_f then
                            cut_f = f
                            cut_reason = 'aim'
                            cut_snap = { x = ax, y = ay, z = az }
                        end
                    end
                end
            end

            if cut_f then
                local cut
                if cut_snap then
                    cut = cut_snap
                else
                    cut = { x = px + dxs * cut_f, y = py + dys * cut_f, z = pz + dzs * cut_f }
                end
                pts[#pts + 1] = cut
                land, reason = cut, cut_reason
                break
            end

            pts[#pts + 1] = { x = nx, y = ny, z = nz }
            px, py, pz = nx, ny, nz
            svx, svy, svz = nvx, nvy, nvz
        end

        if not land then
            land = { x = px, y = py, z = pz }
            reason = 'steps'
        end

        local ddx, ddy = land.x - ox, land.y - oy
        local dist = sqrt(ddx * ddx + ddy * ddy)
        return {
            pts = pts,
            land = land,
            dist = dist,
            kind = kind,
            steps = used,
            truncated = reason,
            damp = damp,
        }
    end

    -- ================================================================
    -- 4. TD2 drawing helpers (pure 2D callbacks via ctx)
    -- ================================================================
    local function scale_of(ctx)
        local s = finite(ctx and ctx.s)
        if s and s > 0.01 and s < 1000 then return s end
        return 1
    end

    -- ctx.project may return (u, v [, depth]) or {u,v,depth} / {x,y}.
    local function project_ctx(ctx, x, y, z)
        local fn = ctx and ctx.project
        if not callable(fn) then return nil end
        local a, b, c = fn(x, y, z)
        if type(a) == 'table' then
            c = c or a.depth or a.d
            local nu, nv = a.u, a.v
            if nu == nil then nu = a.x end
            if nv == nil then nv = a.y end
            if nu == nil then nu = a[1] end
            if nv == nil then nv = a[2] end
            a, b = nu, nv
        end
        local u, v = finite(a), finite(b)
        if not (u and v) then return nil end
        local d = finite(c)
        if d and d < 0 then return nil end
        return u, v, d
    end

    local function point_blocked(x, y, obstacles)
        if type(obstacles) ~= 'table' then return false end
        local single = (obstacles[1] == nil and (obstacles.x ~= nil or obstacles.w ~= nil))
        local n = single and 1 or #obstacles
        for i = 1, n do
            local x0, y0, x1, y1 = rect_bounds(single and obstacles or obstacles[i])
            if x0 and x >= x0 and x <= x1 and y >= y0 and y <= y1 then return true end
        end
        return false
    end

    -- Every visible line segment goes through Arc.clip_line; obstacles such as
    -- the waist panel and subtitle box are therefore never covered.
    local function stroke_seg(ctx, obstacles, x1, y1, x2, y2, th, col, alpha)
        local fn = ctx and ctx.line
        if not callable(fn) then return 0 end
        if not (finite(x1) and finite(y1) and finite(x2) and finite(y2)) then return 0 end
        local segs = Arc.clip_line(x1, y1, x2, y2, obstacles)
        local n = 0
        for i = 1, #segs do
            local sg = segs[i]
            fn(sg.x1, sg.y1, sg.x2, sg.y2, th, col, alpha)
            n = n + 1
        end
        return n
    end

    local function stroke_ring_screen(ctx, obstacles, cu, cv, radius, segments, th, col, alpha)
        if not (cu and cv and radius and radius > 0.05) then return 0 end
        segments = segments or 12
        local count = 0
        local px = cu + cos(2 * pi / segments) * radius
        local py = cv + sin(2 * pi / segments) * radius
        for i = 2, segments + 1 do
            local ang = i * 2 * pi / segments
            local qx, qy = cu + cos(ang) * radius, cv + sin(ang) * radius
            count = count + stroke_seg(ctx, obstacles, px, py, qx, qy, th, col, alpha)
            px, py = qx, qy
        end
        return count
    end

    local function stroke_polyline(ctx, obstacles, pts, th, col, alpha, dashed, on_len, off_len)
        local n = type(pts) == 'table' and #pts or 0
        if n < 2 then return 0 end
        local count = 0
        if not dashed then
            for i = 1, n - 1 do
                local a, b = pts[i], pts[i + 1]
                if a and b then
                    count = count + stroke_seg(ctx, obstacles, a[1], a[2], b[1], b[2], th, col, alpha)
                end
            end
            return count
        end

        on_len = on_len or 7
        off_len = off_len or 5
        if on_len <= 0.01 then on_len = 7 end
        if off_len <= 0.01 then off_len = 5 end
        local drawing, left = true, on_len
        for i = 1, n - 1 do
            local a, b = pts[i], pts[i + 1]
            if a and b then
                local sx, sy = a[1], a[2]
                local dx, dy = b[1] - sx, b[2] - sy
                local len = sqrt(dx * dx + dy * dy)
                if len > 1e-5 then
                    local ux, uy = dx / len, dy / len
                    local pos = 0
                    while pos < len - 1e-5 do
                        if left <= 1e-5 then
                            drawing = not drawing
                            left = drawing and on_len or off_len
                        end
                        local remain = len - pos
                        local take = left < remain and left or remain
                        if drawing and take > 1e-5 then
                            local xa, ya = sx + ux * pos, sy + uy * pos
                            local xb, yb = sx + ux * (pos + take), sy + uy * (pos + take)
                            count = count + stroke_seg(ctx, obstacles, xa, ya, xb, yb, th, col, alpha)
                        end
                        pos = pos + take
                        left = left - take
                        if left <= 1e-5 then
                            drawing = not drawing
                            left = drawing and on_len or off_len
                        end
                        if count > 900 then return count end
                    end
                end
            end
        end
        return count
    end

    -- Build a closed projected world-space circle at height z.
    local function world_circle_points(ctx, cx, cy, cz, radius, segments)
        local pts = {}
        if not (cx and cy and cz and radius and radius > 0) then return pts end
        segments = segments or 28
        for i = 0, segments - 1 do
            local ang = i * 2 * pi / segments
            local u, v = project_ctx(ctx, cx + cos(ang) * radius, cy + sin(ang) * radius, cz)
            pts[#pts + 1] = u and { u, v } or nil
        end
        if pts[1] then pts[#pts + 1] = pts[1] end
        return pts
    end

    -- Closed stadium outline for capsules: two tangent lines + two end arcs.
    local function world_capsule_points(ctx, ax, ay, az, bx, by, bz, radius, segments)
        local pts = {}
        if not (ax and ay and az and bx and by and bz and radius and radius > 0) then return pts end
        segments = segments or 28
        local dx, dy = bx - ax, by - ay
        local len = sqrt(dx * dx + dy * dy)
        if len <= 0.05 then
            return world_circle_points(ctx, ax, ay, az, radius, segments)
        end
        local theta = atan2(dy, dx)
        local ux, uy = dx / len, dy / len
        local px, py = -uy, ux
        local cap_n = max(4, floor(segments / 3))
        local function push(x, y, z)
            local u, v = project_ctx(ctx, x, y, z)
            pts[#pts + 1] = u and { u, v } or nil
        end
        -- Side at +perp from a to b.
        push(ax + px * radius, ay + py * radius, az)
        push(bx + px * radius, by + py * radius, bz)
        -- Far cap around b (theta + 90deg -> theta - 90deg).
        for i = 1, cap_n do
            local ang = theta + pi / 2 - (pi * i / cap_n)
            push(bx + cos(ang) * radius, by + sin(ang) * radius, bz)
        end
        -- Side at -perp from b to a.
        push(ax - px * radius, ay - py * radius, az)
        -- Far cap around a (theta - 90deg -> theta - 270deg).
        for i = 1, cap_n do
            local ang = theta - pi / 2 - (pi * i / cap_n)
            push(ax + cos(ang) * radius, ay + sin(ang) * radius, az)
        end
        if pts[1] then pts[#pts + 1] = pts[1] end
        return pts
    end

    local function draw_dashed_world_circle(ctx, obstacles, cx, cy, cz, radius, segments, th, col, alpha, s)
        local pts = world_circle_points(ctx, cx, cy, cz, radius, segments)
        return stroke_polyline(ctx, obstacles, pts, th, col, alpha, true, 5 * s, 4 * s)
    end

    local function draw_dashed_world_capsule(ctx, obstacles, ax, ay, az, bx, by, bz, radius, segments, th, col, alpha, s)
        local pts = world_capsule_points(ctx, ax, ay, az, bx, by, bz, radius, segments)
        return stroke_polyline(ctx, obstacles, pts, th, col, alpha, true, 5 * s, 4 * s)
    end

    -- Very low-alpha caution hatch corner ticks at the danger edge; only when
    -- the host supplied ctx.caution_img (drawn as tiny rect strokes, alpha <= 55).
    local function draw_caution_hatches(ctx, obstacles, x, y, radius)
        if not ctx.caution_img or not (callable(ctx.caution_img) or callable(ctx.rect)) then return end
        if not (x and y and radius and radius > 3) then return end
        local alpha = 42
        if alpha > 55 then alpha = 55 end
        local arm = max(4, min(9, radius * 0.28))
        local corners = {
            { x - radius, y - radius, 1, 1 },
            { x + radius, y - radius, -1, 1 },
            { x - radius, y + radius, 1, -1 },
            { x + radius, y + radius, -1, -1 },
        }
        if callable(ctx.caution_img) then
            for i = 1, 4 do
                local c = corners[i]
                local bx, by = c[1], c[2]
                local sz = max(6, arm * 1.4)
                local tx = c[3] > 0 and bx or (bx - sz)
                local ty = c[4] > 0 and by or (by - sz)
                if not point_blocked(tx, ty, obstacles) and not point_blocked(tx + sz, ty + sz, obstacles) then
                    ctx.caution_img(tx, ty, sz, sz, COLOR_DANGER, alpha)
                end
            end
            return
        end
        for i = 1, 4 do
            local c = corners[i]
            local base_x, base_y = c[1], c[2]
            for j = 0, 2 do
                local hx = base_x + c[3] * (j * arm * 0.55)
                local hy = base_y + c[4] * (arm - j * arm * 0.36)
                local hx0, hx1 = hx - arm * 0.35, hx + arm * 0.35
                local hy0, hy1 = hy, hy + 1.2
                local blocked = point_blocked(hx0, hy0, obstacles) or point_blocked(hx1, hy1, obstacles)
                    or point_blocked(hx1, hy0, obstacles) or point_blocked(hx0, hy1, obstacles)
                if not blocked then
                    ctx.rect(hx0, hy0, arm * 0.70, max(1, 1.2), COLOR_DANGER, alpha)
                end
            end
        end
    end

    -- ----------------------------------------------------------------
    -- 4a. Handheld throw arc + landing marker + distance plaque
    -- ----------------------------------------------------------------
    function Arc.draw_throw(ctx, arc_data, obstacles)
        if type(ctx) ~= 'table' or type(arc_data) ~= 'table' then return 0 end
        local s = scale_of(ctx)
        local count = 0

        -- Warm-white dashed trajectory, every piece clipped against obstacles.
        local screen_pts = {}
        local pts = arc_data.pts
        if type(pts) == 'table' then
            for i = 1, #pts do
                local x, y, z = xyz(pts[i])
                if x then
                    local u, v = project_ctx(ctx, x, y, z)
                    if u then screen_pts[#screen_pts + 1] = { u, v } end
                end
            end
        end
        local th_arc = max(1, 1.35 * s)
        count = count + stroke_polyline(ctx, obstacles, screen_pts, th_arc, COLOR_ARC, 235, true, 7 * s, 5 * s)

        -- Tactical-orange landing ring + corner frame.
        local lx, ly, lz = xyz(arc_data.land)
        local lu, lv
        if lx then lu, lv = project_ctx(ctx, lx, ly, lz) end
        if not lu and #screen_pts > 0 then
            lu, lv = screen_pts[#screen_pts][1], screen_pts[#screen_pts][2]
        end
        if lu then
            local th_land = max(1, 1.45 * s)
            count = count + stroke_ring_screen(ctx, obstacles, lu, lv, 6.2 * s, 14, th_land, COLOR_ORANGE, 235)

            -- Four corner brackets around the ring (screen-space frame).
            local half, arm = 10.5 * s, 3.6 * s
            local corners = {
                { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 },
            }
            for i = 1, 4 do
                local cx, cy = corners[i][1], corners[i][2]
                local x0, y0 = lu + cx * half, lv + cy * half
                count = count + stroke_seg(ctx, obstacles, x0, y0, x0 - cx * arm, y0, th_land, COLOR_ORANGE, 235)
                count = count + stroke_seg(ctx, obstacles, x0, y0, x0, y0 - cy * arm, th_land, COLOR_ORANGE, 235)
            end

            -- Center tick and zero-padded distance plaque: "05M" / "05 米".
            count = count + stroke_seg(ctx, obstacles, lu - 1.3 * s, lv, lu + 1.3 * s, lv, th_land, COLOR_ORANGE, 235)
            count = count + stroke_seg(ctx, obstacles, lu, lv - 1.3 * s, lu, lv + 1.3 * s, th_land, COLOR_ORANGE, 235)

            local dist = finite(arc_data.dist)
            if not dist and lx and type(pts) == 'table' and pts[1] then
                local ox0, oy0 = xyz(pts[1])
                if ox0 then dist = sqrt((lx - ox0) * (lx - ox0) + (ly - oy0) * (ly - oy0)) end
            end
            local meters = floor((dist or 0) + 0.5)
            if meters < 0 then meters = 0 end
            if meters > 999 then meters = 999 end
            local text
            if ctx.lang == 'en' then
                text = str_format('%02dM', meters)
            else
                text = str_format('%02d 米', meters)
            end

            local tx, ty = lu + 13 * s, lv - 20 * s
            if point_blocked(tx, ty, obstacles) then
                -- Try alternate anchor spots so the plaque never sits on the waist/subtitles.
                local alts = {
                    { lu - 13 * s, lv - 20 * s }, { lu + 13 * s, lv + 20 * s }, { lu - 13 * s, lv + 20 * s },
                }
                for i = 1, 3 do
                    if not point_blocked(alts[i][1], alts[i][2], obstacles) then
                        tx, ty = alts[i][1], alts[i][2]
                        break
                    end
                end
            end
            if not point_blocked(tx, ty, obstacles) then
                if callable(ctx.label) then
                    ctx.label(text, tx, ty, COLOR_ORANGE, 235)
                elseif callable(ctx.glyph) then
                    ctx.glyph(text, tx, ty, max(10, 15 * s), COLOR_ORANGE, 235, 'left', nil, true)
                end
            end
        end
        return count
    end

    -- ----------------------------------------------------------------
    -- 4b. D.strikes() overlays: barrage / Eagle route / Orbital ring
    -- ----------------------------------------------------------------
    local function draw_barrage(ctx, st, obstacles, s)
        local th = max(1, 1.2 * s)
        local env = st.envelope
        local center_x, center_y, center_z
        if type(st.center) == 'table' then
            center_x, center_y, center_z = xyz(st.center)
        end
        if not center_x and type(env) == 'table' then
            if type(env.center) == 'table' then
                center_x, center_y, center_z = xyz(env.center)
            elseif type(env.a) == 'table' then
                center_x, center_y, center_z = xyz(env.a)
            end
        end
        if not center_z then center_z = 0 end

        -- Thin dashed envelope (circle or capsule) + separate danger ring.
        if type(env) == 'table' then
            local radius = finite(env.radius)
            if env.shape == 'capsule' and radius and radius > 0 then
                local ax, ay, az = xyz(env.a)
                local bx, by, bz = xyz(env.b)
                if ax and bx then
                    draw_dashed_world_capsule(ctx, obstacles, ax, ay, az, bx, by, bz, radius, 30,
                        max(1, 1.0 * s), COLOR_ORANGE, 90, s)
                end
            else
                local ex, ey, ez
                if type(env.center) == 'table' then ex, ey, ez = xyz(env.center) end
                if not ex then ex, ey, ez = xyz(env.a) end
                if ex and radius and radius > 0 then
                    draw_dashed_world_circle(ctx, obstacles, ex, ey, ez, radius, 30,
                        max(1, 1.0 * s), COLOR_ORANGE, 90, s)
                end
            end
        end

        local danger = finite(st.danger)
        if danger and danger > 0 and center_x then
            draw_dashed_world_circle(ctx, obstacles, center_x, center_y, center_z, danger, 30,
                max(1, 1.0 * s), COLOR_DANGER, 125, s)

            -- Optional low-alpha caution hatches on the danger edge.
            local cu, cv = project_ctx(ctx, center_x, center_y, center_z)
            if cu then
                local xu, xv = project_ctx(ctx, center_x + danger, center_y, center_z)
                if xu then
                    local rpx = sqrt((xu - cu) * (xu - cu) + (xv - cv) * (xv - cv))
                    draw_caution_hatches(ctx, obstacles, cu, cv, rpx)
                end
            end
        end

        -- Up to 12 upcoming barrage points as thin orange rings.
        if type(st.next) == 'table' then
            local drawn = 0
            for i = 1, #st.next do
                if drawn >= 12 then break end
                local p = st.next[i]
                local px, py = xyz2(p)
                local pz = center_z
                if type(p) == 'table' and finite(p.z) then pz = finite(p.z) end
                if px then
                    local u, v = project_ctx(ctx, px, py, pz)
                    if u then
                        stroke_ring_screen(ctx, obstacles, u, v, 4.3 * s, 10, max(1, 1.0 * s), COLOR_ORANGE, 225)
                        drawn = drawn + 1
                    end
                end
            end
        end

        -- In-flight shells: restrained dark-red ring + X warning marker.
        local flights = st.in_flight
        if type(flights) == 'table' then
            local drawn = 0
            for i = 1, #flights do
                if drawn >= 12 then break end
                local p = flights[i]
                local px, py = xyz2(p)
                local pz = center_z
                if type(p) == 'table' and finite(p.z) then pz = finite(p.z) end
                if px then
                    local u, v = project_ctx(ctx, px, py, pz)
                    if u then
                        local th_w = max(1, 1.15 * s)
                        stroke_ring_screen(ctx, obstacles, u, v, 5.2 * s, 10, th_w, COLOR_DANGER, 200)
                        local r = 3.4 * s
                        stroke_seg(ctx, obstacles, u - r, v - r, u + r, v + r, th_w, COLOR_DANGER, 215)
                        stroke_seg(ctx, obstacles, u - r, v + r, u + r, v - r, th_w, COLOR_DANGER, 215)
                        drawn = drawn + 1
                    end
                end
            end
        elseif flights == true and center_x then
            local u, v = project_ctx(ctx, center_x, center_y, center_z)
            if u then
                local r = 4.5 * s
                stroke_seg(ctx, obstacles, u - r, v - r, u + r, v + r, th, COLOR_DANGER, 210)
                stroke_seg(ctx, obstacles, u - r, v + r, u + r, v - r, th, COLOR_DANGER, 210)
            end
        end
    end

    local function draw_eagle(ctx, st, obstacles, s)
        local th = max(1, 1.25 * s)
        local fx, fy, fz = xyz(st.from)
        local tx, ty, tz = xyz(st.to)
        local fu, fv, tu, tv

        if fx and tx then
            fu, fv = project_ctx(ctx, fx, fy, fz)
            tu, tv = project_ctx(ctx, tx, ty, tz)
        end
        if fu and tu then
            -- from -> to route line.
            stroke_seg(ctx, obstacles, fu, fv, tu, tv, th, COLOR_ORANGE, 190)

            -- Direction arrow at the "to" end.
            local dx, dy = tu - fu, tv - fv
            local len = sqrt(dx * dx + dy * dy)
            if len > 1e-4 then
                local ux, uy = dx / len, dy / len
                local px, py = -uy, ux
                local alen, aw = 8.5 * s, 4.2 * s
                local bx, by = tu - ux * alen, tv - uy * alen
                stroke_seg(ctx, obstacles, tu, tv, bx + px * aw, by + py * aw, th, COLOR_ORANGE, 220)
                stroke_seg(ctx, obstacles, tu, tv, bx - px * aw, by - py * aw, th, COLOR_ORANGE, 220)
            end
        end

        -- Pattern / strike points as small orange rings + center ticks.
        local pts = st.points
        local drawn = 0
        if type(pts) == 'table' then
            for i = 1, #pts do
                if drawn >= 24 then break end
                local px, py, pz = xyz(pts[i])
                if px then
                    local u, v = project_ctx(ctx, px, py, pz)
                    if u then
                        stroke_ring_screen(ctx, obstacles, u, v, 3.6 * s, 10, max(1, 1.0 * s), COLOR_ORANGE, 210)
                        local tick = 1.5 * s
                        stroke_seg(ctx, obstacles, u - tick, v, u + tick, v, max(1, 1.0 * s), COLOR_ORANGE, 190)
                        stroke_seg(ctx, obstacles, u, v - tick, u, v + tick, max(1, 1.0 * s), COLOR_ORANGE, 190)
                        drawn = drawn + 1
                    end
                end
            end
        end

        -- Point strikes / strafe end target ring when there is no point list.
        if drawn == 0 then
            local gx, gy, gz = xyz(st.target)
            if not gx then gx, gy, gz = tx, ty, tz end
            if gx then
                local u, v = project_ctx(ctx, gx, gy, gz)
                if u then
                    stroke_ring_screen(ctx, obstacles, u, v, 5.2 * s, 12, th, COLOR_ORANGE, 220)
                end
            end
        end
    end

    local function draw_orbital(ctx, st, obstacles, s)
        local px, py, pz = xyz(st.position)
        if not px and type(st.envelope) == 'table' then
            px, py, pz = xyz(st.envelope.center)
        end
        if not px then return end
        local u, v = project_ctx(ctx, px, py, pz)
        if not u then return end
        local th = max(1, 1.1 * s)
        stroke_ring_screen(ctx, obstacles, u, v, 6.4 * s, 14, th, COLOR_ORANGE, 225)
        local tick = 1.1 * s
        stroke_seg(ctx, obstacles, u - tick, v, u + tick, v, th, COLOR_ORANGE, 200)
        stroke_seg(ctx, obstacles, u, v - tick, u, v + tick, th, COLOR_ORANGE, 200)
    end

    -- 2.8.6 Item #6: Restrained TD2 amber-orange (#E86C2A) vertical holo pillar
    -- with concise countdown label (e.g. 00:03); 2D caution rings are drawn only
    -- when ctx.scan3d_strikes_live is not true (3D scan ring then owns the footprint).
    local TD2_AMBER = { 232, 108, 42 }
    local COMPASS_WHITE = { 248, 250, 252 }
    local COMPASS_SHADOW = { 10, 12, 16 }
    local function draw_strat_pillar(ctx, obstacles, s, px, py, pz, r_m, eta_s)
        if not (px and py) then return end
        pz = pz or 0
        local rad = max(1.6, min(6.0, tonumber(r_m) or 2.2))
        local u0, v0 = project_ctx(ctx, px, py, pz + 0.08)
        local u1, v1 = project_ctx(ctx, px, py, pz + 4.8)
        local th = max(1, 1.15 * s)
        local amber = TD2_AMBER
        -- Thin vertical amber/cool-white core pillar
        if u0 and u1 then
            stroke_seg(ctx, obstacles, u0, v0, u1, v1, th + 1.0 * s, amber, 70)
            stroke_seg(ctx, obstacles, u0, v0, u1, v1, max(1, 0.85 * s), amber, 175)
        end
        -- Lower & upper dual dashed caution rings (skipped when 3D scan landing ring is live)
        if ctx.scan3d_strikes_live ~= true then
            local segs = 16
            local function world_ring(zz, rr, col_r, a_r)
                local pu, pv
                for i = 0, segs do
                    local ang = (i / segs) * 2 * math.pi
                    local nu, nv = project_ctx(ctx, px + math.cos(ang) * rr, py + math.sin(ang) * rr, zz)
                    if pu and nu and (i % 2 == 1) then
                        stroke_seg(ctx, obstacles, pu, pv, nu, nv, th, col_r, a_r)
                    end
                    pu, pv = nu, nv
                end
            end
            world_ring(pz + 0.08, rad, amber, 200)
            world_ring(pz + 1.35, rad * 0.72, COMPASS_WHITE, 155)
        end
        -- Compact countdown tag (00:03)
        if eta_s and eta_s > 0 and eta_s < 600 and u1 then
            local lbl = string.format('%02d:%02d', floor(eta_s / 60), floor(eta_s % 60 + 0.5))
            if type(ctx.glyph) == 'function' then
                ctx.glyph(lbl, u1, v1 - 14 * s, 11 * s, { 253, 245, 230 }, 235, 'center', nil, true)
            elseif type(ctx.label) == 'function' then
                ctx.label(lbl, u1, v1 - 14 * s, 11 * s, { 253, 245, 230 }, 235, 'center')
            end
        end
    end

    -- 2.8.6 Item #3: Bright, thick TD2 ground compass tick ring around player feet
    -- (z + 0.05) with dark under-shadow for legibility over sand/purple/grass.
    function Arc.draw_compass(ctx, pos, obstacles, lang)
        if type(ctx) ~= 'table' or type(pos) ~= 'table' then return 0 end
        local px, py, pz = xyz(pos)
        if not px then return 0 end
        pz = pz + 0.05
        local s = scale_of(ctx)
        local rad = 2.4
        local ticks = 24
        local th_base = 1.7 * s
        local th_major = 2.3 * s
        local th_north = 2.8 * s
        local th_shadow_pad = 1.1 * s
        local shadow_dy = 0.8
        local amb = TD2_AMBER
        local wht = COMPASS_WHITE
        local shd = COMPASS_SHADOW
        local drawn = 0
        for i = 0, ticks - 1 do
            local ang = (i / ticks) * 2 * math.pi
            local ca, sa = math.cos(ang), math.sin(ang)
            local cardinal = (i % 6 == 0)
            local is_n = (i == 6) -- +Y is North
            local r_in = is_n and (rad - 0.36) or (cardinal and (rad - 0.24) or (rad - 0.12))
            local u1, v1 = project_ctx(ctx, px + ca * r_in, py + sa * r_in, pz)
            local u2, v2 = project_ctx(ctx, px + ca * rad, py + sa * rad, pz)
            if u1 and u2 then
                local th = is_n and th_north or (cardinal and th_major or th_base)
                local col = is_n and amb or wht
                local al = is_n and 248 or (cardinal and 232 or 168)
                stroke_seg(ctx, obstacles, u1, v1 + shadow_dy, u2, v2 + shadow_dy,
                    th + th_shadow_pad, shd, 135)
                stroke_seg(ctx, obstacles, u1, v1, u2, v2, th, col, al)
                drawn = drawn + 1
            end
        end
        local labels_en = { { 0, 1, 'N' }, { 1, 0, 'E' }, { 0, -1, 'S' }, { -1, 0, 'W' } }
        local labels_zh = { { 0, 1, '北' }, { 1, 0, '东' }, { 0, -1, '南' }, { -1, 0, '西' } }
        local defs = (lang == 'en') and labels_en or labels_zh
        for i = 1, 4 do
            local d = defs[i]
            local lu, lv = project_ctx(ctx, px + d[1] * (rad + 0.32), py + d[2] * (rad + 0.32), pz)
            if lu and lv then
                local is_n = (i == 1)
                local col_l = is_n and amb or wht
                local al = is_n and 248 or 242
                if lang == 'en' and type(ctx.glyph) == 'function' then
                    ctx.glyph(d[3], lu, lv - 5 * s, (is_n and 12.5 or 11) * s, col_l, al, 'center', nil, true)
                elseif type(ctx.label) == 'function' then
                    ctx.label(d[3], lu, lv - 6 * s, (is_n and 12.5 or 11) * s, col_l, al, 'center')
                end
            end
        end
        return drawn
    end

    function Arc.draw_strikes(ctx, strikes, obstacles)
        if type(ctx) ~= 'table' or type(strikes) ~= 'table' then return 0 end
        local s = scale_of(ctx)

        local function dispatch(st, default_kind)
            if type(st) ~= 'table' then return end
            local kind = st.kind or st.type or default_kind
            if kind == 'bombardment' then kind = 'barrage' end
            if kind ~= 'barrage' and kind ~= 'eagle' and kind ~= 'orbital' then
                if st.from or st.to then
                    kind = 'eagle'
                elseif st.next or st.center or st.in_flight then
                    kind = 'barrage'
                elseif st.position then
                    kind = 'orbital'
                end
            end
            if kind == 'barrage' then
                draw_barrage(ctx, st, obstacles, s)
            elseif kind == 'eagle' then
                draw_eagle(ctx, st, obstacles, s)
            elseif kind == 'orbital' then
                draw_orbital(ctx, st, obstacles, s)
            end
            -- Slice B: Render restrained holo pillar + dual caution rings + ETA on active target/center
            local px, py, pz = xyz(st.target or st.position or st.center)
            if px then
                local eta = finite(st.eta) or finite(st.start_in) or finite(st.time_left)
                    or (type(st.shells) == 'table' and finite(st.shells.next_in)) or nil
                draw_strat_pillar(ctx, obstacles, s, px, py, pz, finite(st.danger) and min(4.2, finite(st.danger) * 0.4) or 2.2, eta)
            end
        end

        local function each_group(group, kind)
            if type(group) ~= 'table' then return end
            if group.kind or group.type or group.next or group.position or group.from or group.to
                or group.center or group.envelope or group.in_flight then
                dispatch(group, kind)
            else
                for i = 1, #group do dispatch(group[i], kind) end
            end
        end

        if strikes.kind or strikes.type or strikes.next or strikes.position or strikes.from
            or strikes.center or strikes.envelope or strikes.in_flight then
            dispatch(strikes)
        elseif #strikes > 0 then
            for i = 1, #strikes do dispatch(strikes[i]) end
        else
            each_group(strikes.barrage or strikes.bombardment, 'barrage')
            each_group(strikes.eagle, 'eagle')
            each_group(strikes.orbital, 'orbital')
        end
        return 1
    end
end
