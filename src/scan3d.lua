-- DIVIhud 2.8.6 · 3D World-Space Holographic Pulse Scan Wave (`M3.scan3d`).
-- Pure Lua 5.1 using native Stingray ProceduralMesh + RenderBuffer APIs
-- (zero FFI, zero bundles.nxa, zero exe offsets, zero new top-level locals).
--
-- Third-party shader asset attribution:
--   Material: `content/HolographicHUD/material/scan_root` (id 0x1a546173117e32ad)
--   Original Author: Ahkmenrah — HolographicHUD (Field Studio v10, GPL-3.0)
--   Separate permission granted directly by Ahkmenrah on 2026-12-24 via Bilibili DM
--   for reuse in DIVIhud (see `licenses/HolographicHUD-scan-shader-AUTH.txt`).
--   All Lua driver logic below is written independently for DIVIhud (MITNC-1.0).
--   Falls back silently to pure 2D dual-wave pulse in `src/pulse.lua` if unavailable.
M3.scan3d = {}
do
    local S3 = M3.scan3d
    local floor, min, max, abs = math.floor, math.min, math.max, math.abs

    S3.MATERIAL = 'content/HolographicHUD/material/scan_root'
    S3.HOST_UNIT = 'core/units/camera'
    S3.SPEED = 68.0         -- meters / second expansion speed
    S3.REACH = 140.0        -- max world-space radius (meters, ~2.06s sweep)
    S3.WIDTH = 2.2          -- wavefront ring width (meters)
    S3.STRENGTH = 4.8       -- shader intensity scalar (daylight readable; scaled by CFG.pulse_3d_strength & pulse_alpha)
    S3.WAVE_COUNT = 3       -- multi-round sweep count (staggered scan waves)
    S3.WAVE_INTERVAL = 3.55 -- seconds between successive sweep waves
    S3.WAVE_GAINS = { 1.00, 0.78, 0.56 } -- per-round shader intensity gain
    S3.BOX = 6.0            -- camera-centered bounding box half-extent
    S3.COLOUR = { 232, 108, 42 } -- TD2 tactical amber-orange (R, G, B)
    S3.RETRY_SEC = 2.0      -- backoff after creation failure
    S3.MAX_FX_QUADS = 20    -- 0-extra-byte hidden modes: up to 8 rings (0.01) + 8 pillars (-20) + 4 strike landing rings (0.01)
    S3.MAX_STRIKE_RINGS = 4 -- D.strikes() landing scan rings (mode 0.01)
    S3.MODE_RING = 0.01
    S3.MODE_PILLAR = -20

    local RING_RED    = { 208, 69, 62 }
    local RING_PURPLE = { 155, 107, 232 }
    local RING_GOLD   = { 229, 184, 66 }
    local PILLAR_AMB  = { 232, 128, 52 }
    local PILLAR_WHT  = { 220, 228, 236 }

    -- Fullscreen/world quad vertices (2 triangles, 6 vertices, 10 floats each)
    local CORNERS = { -1, -1, 1, -1, 1, 1, -1, -1, 1, 1, -1, 1 }

    -- Native namespace probing: Stingray / MDL3 may expose namespaces as tables or
    -- userdata proxies, and constructors as functions or callable tables/userdata.
    local function is_ns(x)
        local t = type(x)
        return t == 'table' or t == 'userdata'
    end

    local function callable(x)
        if type(x) == 'function' then return true end
        if x == nil then return false end
        local ok, mt = pcall(getmetatable, x)
        return ok and type(mt) == 'table' and type(mt.__call) == 'function'
    end

    local function pick_ns(sr, name)
        if type(sr) == 'table' then
            local ok, v = pcall(rawget, sr, name)
            if ok and v ~= nil then return v end
        end
        if sr ~= nil then
            local ok, v = pcall(function() return sr[name] end)
            if ok and v ~= nil then return v end
        end
        if type(_G) == 'table' then
            local ok, v = pcall(rawget, _G, name)
            if ok and v ~= nil then return v end
        end
        return nil
    end

    local function member(ns, key)
        if ns == nil then return nil end
        local ok, v = pcall(function() return ns[key] end)
        if ok then return v end
        return nil
    end

    local function member_type(ns, key)
        if ns == nil then return 'nil' end
        local ok, v = pcall(function() return ns[key] end)
        if not ok then return 'error' end
        return type(v)
    end

    local function api_diag(sr, PM, RB, W, V3)
        return table.concat({
            'sr=' .. type(sr),
            'PM=' .. type(PM),
            'RB=' .. type(RB),
            'W=' .. type(W),
            'PM.create=' .. member_type(PM, 'create'),
            'PM.set_materials=' .. member_type(PM, 'set_materials'),
            'PM.set_visibility=' .. member_type(PM, 'set_visibility'),
            'PM.set_bounding_box=' .. member_type(PM, 'set_bounding_box'),
            'PM.set_batch_info=' .. member_type(PM, 'set_batch_info'),
            'PM.add_resource=' .. member_type(PM, 'add_resource'),
            'RB.format=' .. member_type(RB, 'format'),
            'RB.create_description=' .. member_type(RB, 'create_description'),
            'RB.create_buffer=' .. member_type(RB, 'create_buffer'),
            'RB.update_buffer=' .. member_type(RB, 'update_buffer'),
            'W.spawn_unit=' .. member_type(W, 'spawn_unit'),
            'V3=' .. type(V3) .. '/callable=' .. tostring(callable(V3)),
        }, ' ')
    end

    local function has_native_api(sr)
        local PM = pick_ns(sr, 'ProceduralMesh')
        local RB = pick_ns(sr, 'RenderBuffer')
        local W = pick_ns(sr, 'World')
        local V3 = pick_ns(sr, 'Vector3')
        local diag = api_diag(sr, PM, RB, W, V3)
        local ok = is_ns(PM) and is_ns(RB) and is_ns(W)
        if ok then
            ok = callable(member(PM, 'create'))
                and callable(member(PM, 'set_materials'))
                and callable(member(PM, 'set_visibility'))
                and callable(member(PM, 'set_bounding_box'))
                and callable(member(PM, 'set_batch_info'))
                and callable(member(PM, 'add_resource'))
                and callable(member(RB, 'format'))
                and callable(member(RB, 'create_description'))
                and callable(member(RB, 'create_buffer'))
                and callable(member(RB, 'update_buffer'))
                and callable(member(W, 'spawn_unit'))
                and callable(V3)
        end
        return ok, PM, RB, W, V3, diag
    end

    local st = {
        v = {},
        fx_v = {},
        fx_quads = {},
        fx_count = 0,
        strike_fx = 0,
        world = nil,
        host = nil,
        decl = nil,
        vb = nil,
        ib = nil,
        mesh = nil,
        fx_vb = nil,
        fx_ib = nil,
        fx_mesh = nil,
        fx_shown = false,
        fx_live = false,
        fx_failed = false,
        shown = false,
        failed_at = nil,
        failed_world = nil,
        logged_fail = false,
        logged_ok = false,
        logged_skip = false,
        logged_trigger = false,
        wave_t0 = nil,
        gain = 1.0,
        centre = nil,
        active = false,
        last_radius = -1,
    }

    local function pack_rgb(col)
        local c = col or S3.COLOUR
        local r = max(0, min(255, floor((tonumber(c[1]) or 232) + 0.5)))
        local g = max(0, min(255, floor((tonumber(c[2]) or 108) + 0.5)))
        local b = max(0, min(255, floor((tonumber(c[3]) or 42) + 0.5)))
        return r + 256 * g + 65536 * b
    end

    local function fill_quad(cx, cy, cz, radius, col, width, strength, reach)
        local v = st.v
        local h = (radius and radius > 0) and pack_rgb(col) or 0
        if not radius or radius <= 0 then
            cx, cy, cz, radius, width, strength, reach = 0, 0, 0, -35, 0, 0, 1
        end
        for i = 0, 5 do
            local j = i * 10
            v[j + 1]  = CORNERS[i * 2 + 1]
            v[j + 2]  = CORNERS[i * 2 + 2]
            v[j + 3]  = h
            v[j + 4]  = width or S3.WIDTH
            v[j + 5]  = cx or 0
            v[j + 6]  = cy or 0
            v[j + 7]  = cz or 0
            v[j + 8]  = radius
            v[j + 9]  = strength or S3.STRENGTH
            v[j + 10] = reach or S3.REACH
        end
        return v
    end

    local function unit_alive(sr, u)
        if not u then return false end
        local U = pick_ns(sr, 'Unit')
        if U == nil then return false end
        local fn = member(U, 'alive')
        if not callable(fn) then return false end
        local ok, res = pcall(fn, u)
        return ok and res == true
    end

    local function hide(PM, sr)
        if not st.shown or not st.mesh then return end
        if PM == nil then PM = pick_ns(sr, 'ProceduralMesh') end
        local fn = member(PM, 'set_visibility')
        if callable(fn) then
            local ok, res = pcall(fn, st.mesh, member(PM, 'MO_VIEWPORT_CONTEXT'), false)
            if ok and res ~= false then st.shown = false end
        else
            st.shown = false
        end
    end

    local function hide_fx(PM)
        st.fx_live = false
        if not st.fx_shown or not st.fx_mesh then return end
        local fn = member(PM, 'set_visibility')
        if callable(fn) then
            local ok, res = pcall(fn, st.fx_mesh, member(PM, 'MO_VIEWPORT_CONTEXT'), false)
            if ok and res ~= false then st.fx_shown = false end
        else
            st.fx_shown = false
        end
    end

    function S3.pack_rgb(col)
        return pack_rgb(col)
    end

    function S3.state()
        return st
    end

    function S3.buffer()
        return st.v
    end

    function S3.fx_quads()
        return st.fx_quads, st.fx_count
    end

    function S3.strikes_live()
        return st.fx_mesh ~= nil and st.fx_shown == true and st.fx_live == true and not st.fx_failed
            and (tonumber(st.strike_fx) or 0) >= 1
    end

    S3.has_native_api = has_native_api

    local function fill_fx_buffer(quads, count, now)
        local fv = st.fx_v
        local phase = (tonumber(now) or 0) % 600
        for qi = 0, S3.MAX_FX_QUADS - 1 do
            local q = (qi < count) and quads[qi + 1] or nil
            local h = q and pack_rgb(q.col) or 0
            local qx = q and q.x or 0
            local qy = q and q.y or 0
            local qz = q and q.z or 0
            local qw = q and q.width or 0
            local qm = q and q.mode or -35
            local qs = q and q.strength or 0
            local qt = q and (q.phase or phase) or 0
            for i = 0, 5 do
                local j = (qi * 6 + i) * 10
                fv[j + 1]  = CORNERS[i * 2 + 1]
                fv[j + 2]  = CORNERS[i * 2 + 2]
                fv[j + 3]  = h
                fv[j + 4]  = qw
                fv[j + 5]  = qx
                fv[j + 6]  = qy
                fv[j + 7]  = qz
                fv[j + 8]  = qm
                fv[j + 9]  = qs
                fv[j + 10] = qt
            end
        end
        return fv
    end

    function S3.build_fx_quads(state, now)
        local q = st.fx_quads
        local n = 0
        st.strike_fx = 0
        local op = max(0, min(1, tonumber(CFG.pulse_alpha) or 1.0))
        if op <= 0.01 then st.fx_count = 0; return q, 0 end
        local p_state = M3.pulse and M3.pulse.state and M3.pulse.state()

        -- (1) Mode 0.01: 3D ground-clamped lock rings under up to 8 scanned enemies
        if CFG.pulse_3d_rings ~= false then
            local list = (type(state.pulse_entities) == 'table' and state.pulse_entities)
                or (p_state and p_state.entities)
            if type(list) == 'table' then
                local r_cnt = 0
                for i = 1, #list do
                    if r_cnt >= 8 or n >= S3.MAX_FX_QUADS then break end
                    local e = list[i]
                    if type(e) == 'table' and tonumber(e.x) and tonumber(e.y)
                        and (not e.t or (now - e.t) < 2.6) then
                        local tier = (M3.pulse and M3.pulse.enemy_tier and M3.pulse.enemy_tier(e)) or 1
                        local col = (tier >= 4 and RING_GOLD) or (tier == 3 and RING_PURPLE) or RING_RED
                        local fade = e.t and max(0, min(1, 1 - (now - e.t) / 2.6)) or 1
                        n = n + 1; r_cnt = r_cnt + 1
                        local dst = q[n]; if not dst then dst = {}; q[n] = dst end
                        dst.x, dst.y, dst.z = tonumber(e.x), tonumber(e.y), tonumber(e.z) or 0
                        dst.mode = S3.MODE_RING
                        dst.col = col
                        dst.width = tier >= 4 and 1.65 or 1.15
                        dst.strength = 1.55 * fade * op
                        dst.phase = (now % 600)
                    end
                end
            end
        end

        -- (2) Mode -20: 3D vertical holo pillars (Jammer center, Extraction, Q-marks)
        if CFG.holo_pillars ~= false then
            local p_cnt = 0
            local function push_pillar(px, py, pz, col, w)
                if p_cnt >= 8 or n >= S3.MAX_FX_QUADS then return end
                px, py = tonumber(px), tonumber(py)
                if not (px and py) then return end
                n = n + 1; p_cnt = p_cnt + 1
                local dst = q[n]; if not dst then dst = {}; q[n] = dst end
                dst.x, dst.y, dst.z = px, py, tonumber(pz) or 0
                dst.mode = S3.MODE_PILLAR
                dst.col = col
                dst.width = w or 0.36
                dst.strength = 1.35 * op
                dst.phase = (now % 600)
            end
            local jammers = state.jammers or (Places and Places.cache and Places.cache.jammers)
            if type(jammers) == 'table' then
                for i = 1, min(#jammers, 3) do
                    local j = jammers[i]
                    if type(j) == 'table' then push_pillar(j.x, j.y, j.z, PILLAR_AMB, 0.42) end
                end
            end
            local near = state.nearest_places
            if type(near) == 'table' then
                for i = 1, min(#near, 3) do
                    local p = near[i]
                    if type(p) == 'table' and (p.kind == 75 or p.kind == 45 or p.kind == 46) then
                        push_pillar(p.x, p.y, p.z, p.kind == 75 and PILLAR_WHT or PILLAR_AMB, 0.34)
                    end
                end
            end
            local marks = state.holo_marks or (p_state and p_state.marks)
            if type(marks) == 'table' then
                for i = 1, min(#marks, 3) do
                    local m = marks[i]
                    if type(m) == 'table' and type(m.position) == 'table' then
                        push_pillar(m.position.x, m.position.y, m.position.z, PILLAR_WHT, 0.28)
                    end
                end
            end
        end

        -- (3) Mode 0.01: TD2 amber-orange D.strikes() landing scan rings (up to 4).
        -- Accepts a flat array, a single strike object, or grouped
        -- { barrage = ..., bombardment = ..., eagle = ..., orbital = ... } tables.
        if type(state.strikes) == 'table' then
            local sk = state.strikes
            local s_cnt = 0
            local function push_strike(stk)
                if s_cnt >= S3.MAX_STRIKE_RINGS or n >= S3.MAX_FX_QUADS then return end
                if type(stk) ~= 'table' then return end
                local p = stk.center
                if type(p) ~= 'table' then p = stk.target end
                if type(p) ~= 'table' then p = stk.position end
                if type(p) ~= 'table' then return end
                local sx = tonumber(p.x or p[1])
                local sy = tonumber(p.y or p[2])
                if not (sx and sy) then return end
                local sz = tonumber(p.z or p[3]) or 0
                local danger = tonumber(stk.danger) or 0
                local w = max(2.0, min(5.5, danger * 0.45))
                n = n + 1; s_cnt = s_cnt + 1
                local dst = q[n]; if not dst then dst = {}; q[n] = dst end
                dst.x, dst.y, dst.z = sx, sy, sz
                dst.mode = S3.MODE_RING
                dst.col = S3.COLOUR
                dst.width = w
                dst.strength = 2.15 * op
                dst.phase = (now % 600)
            end
            local function scan_strikes(node, inherited_kind)
                if type(node) ~= 'table' then return end
                -- Single strike object?
                if node.kind ~= nil or node.type ~= nil or node.center ~= nil
                    or node.target ~= nil or node.position ~= nil
                    or node.from ~= nil or node.to ~= nil or node.next ~= nil
                    or node.in_flight ~= nil or node.envelope ~= nil then
                    push_strike(node)
                    return
                end
                local arr_len = #node
                if arr_len > 0 then
                    for i = 1, arr_len do
                        if s_cnt >= S3.MAX_STRIKE_RINGS then break end
                        local item = node[i]
                        if type(item) == 'table' then
                            scan_strikes(item, inherited_kind)
                        end
                    end
                    return
                end
                -- Grouped dictionary { barrage = ..., eagle = ..., orbital = ... }
                scan_strikes(node.barrage, 'barrage')
                scan_strikes(node.bombardment, 'barrage')
                scan_strikes(node.eagle, 'eagle')
                scan_strikes(node.orbital, 'orbital')
            end
            scan_strikes(sk)
            st.strike_fx = s_cnt
        end
        for i = #q, n + 1, -1 do q[i] = nil end
        st.fx_count = n
        return q, n
    end

    function S3.drop(world_alive, sr)
        sr = sr or rawget(_G, 'stingray') or rawget(_G, 's3d')
        local PM = pick_ns(sr, 'ProceduralMesh')
        local RB = pick_ns(sr, 'RenderBuffer')
        local W = pick_ns(sr, 'World')
        local pm_destroy = member(PM, 'destroy')
        local w_destroy = member(W, 'destroy_unit')
        local rb_destroy_buffer = member(RB, 'destroy_buffer')
        local rb_destroy_description = member(RB, 'destroy_description')
        if st.fx_mesh and world_alive and callable(pm_destroy) then
            pcall(pm_destroy, st.fx_mesh)
        end
        if st.mesh and world_alive and callable(pm_destroy) then
            pcall(pm_destroy, st.mesh)
        end
        if st.host and world_alive and st.world and callable(w_destroy) and unit_alive(sr, st.host) then
            pcall(w_destroy, st.world, st.host)
        end
        if st.fx_ib and callable(rb_destroy_buffer) then
            pcall(rb_destroy_buffer, st.fx_ib)
        end
        if st.fx_vb and callable(rb_destroy_buffer) then
            pcall(rb_destroy_buffer, st.fx_vb)
        end
        if st.ib and callable(rb_destroy_buffer) then
            pcall(rb_destroy_buffer, st.ib)
        end
        if st.vb and callable(rb_destroy_buffer) then
            pcall(rb_destroy_buffer, st.vb)
        end
        if st.decl and callable(rb_destroy_description) then
            pcall(rb_destroy_description, st.decl)
        end
        st.world, st.host, st.decl, st.vb, st.ib, st.mesh = nil, nil, nil, nil, nil, nil
        st.fx_vb, st.fx_ib, st.fx_mesh, st.fx_shown, st.fx_failed = nil, nil, nil, false, false
        st.fx_live = false
        st.shown, st.active, st.last_radius = false, false, -1
        st.strike_fx = 0
    end

    function S3.stop()
        st.wave_t0 = nil
        st.active = false
        st.last_radius = -1
        fill_quad(0, 0, 0, -35)
    end

    function S3.start(now, pos, col, gain)
        now = tonumber(now) or 0
        st.wave_t0 = now
        gain = tonumber(gain) or 1.0
        if gain < 0.2 then gain = 0.2
        elseif gain > 1.5 then gain = 1.5 end
        st.gain = gain
        if type(pos) == 'table' then
            local x = tonumber(pos.x or pos[1])
            local y = tonumber(pos.y or pos[2])
            local z = tonumber(pos.z or pos[3])
            if x and y and z then
                st.centre = { x, y, z }
            end
        end
        if col then st.colour = col end
        return true
    end

    function S3.is_active(now)
        if CFG.pulse_scan == false or CFG.pulse_3d == false then return false end
        if not st.active or not st.mesh or not st.wave_t0 then return false end
        now = tonumber(now) or 0
        local age = now - st.wave_t0
        return age >= 0 and (age * S3.SPEED) < S3.REACH
    end

    local function create(sr, world, PM, RB, W, V3)
        fill_quad(0, 0, 0, -35)
        st.world = world

        local host = W.spawn_unit(world, S3.HOST_UNIT, V3(0, 0, 0))
        if not host then error('scan3d: host unit unavailable') end
        st.host = host

        local desc = {
            {
                format = RB.format(RB.RB_FLOAT_COMPONENT, true, false, 32, 32, 32, 32),
                semantic = RB.RB_POSITION_SEMANTIC,
                vb_index = 0, set = 0, instance = false,
            },
            {
                format = RB.format(RB.RB_FLOAT_COMPONENT, true, false, 32, 32, 32, 32),
                semantic = RB.RB_NORMAL_SEMANTIC,
                vb_index = 0, set = 0, instance = false,
            },
            {
                format = RB.format(RB.RB_FLOAT_COMPONENT, true, false, 32, 32, 0, 0),
                semantic = RB.RB_TEXCOORD_SEMANTIC,
                vb_index = 0, set = 0, instance = false,
            },
        }
        local decl = RB.create_description(RB.RB_VERTEX_DESCRIPTION, desc)
        if not decl then error('scan3d: vertex decl unavailable') end
        st.decl = decl

        local vb = RB.create_buffer(RB.RB_VALIDITY_UPDATABLE, RB.RB_VERTEX_BUFFER_VIEW, 40, st.v)
        if not vb then error('scan3d: vertex buffer unavailable') end
        st.vb = vb

        local idx = { 0, 1, 2, 3, 4, 5 }
        local ib = RB.create_buffer(RB.RB_VALIDITY_STATIC, RB.RB_INDEX_BUFFER_VIEW, 4, idx)
        if not ib then error('scan3d: index buffer unavailable') end
        st.ib = ib

        local mesh = PM.create(host, 'rp_root', 'divihud_scan3d', PM.MO_VIEWPORT_VISIBLE_FLAG)
        if not mesh then error('scan3d: procedural mesh unavailable') end
        st.mesh = mesh

        if PM.set_batch_info(mesh, { {
            primitive_type = PM.MO_TRIANGLE_LIST,
            material_index = 0,
            vertex_offset = 0,
            primitives = 2,
            index_offset = 0,
            vertices = 0,
            instances = 1,
        } }) == false then error('scan3d: set_batch_info rejected') end
        if PM.add_resource(mesh, decl) == false then error('scan3d: add decl rejected') end
        if PM.add_resource(mesh, vb) == false then error('scan3d: add vb rejected') end
        if PM.add_resource(mesh, ib) == false then error('scan3d: add ib rejected') end
        if PM.set_materials(mesh, { S3.MATERIAL }) == false then error('scan3d: scan_root material rejected') end
        PM.set_visibility(mesh, PM.MO_VIEWPORT_CONTEXT, false)
        st.shown = false

        -- Optional secondary FX mesh sharing exact same material & vertex decl (0 extra archive bytes).
        local ok_fx = pcall(function()
            fill_fx_buffer(st.fx_quads, 0, 0)
            local fvb = RB.create_buffer(RB.RB_VALIDITY_UPDATABLE, RB.RB_VERTEX_BUFFER_VIEW, 40, st.fx_v)
            local fidx = {}
            for i = 0, S3.MAX_FX_QUADS * 6 - 1 do fidx[i + 1] = i end
            local fib = RB.create_buffer(RB.RB_VALIDITY_STATIC, RB.RB_INDEX_BUFFER_VIEW, 4, fidx)
            local fmesh = PM.create(host, 'rp_root', 'divihud_scan3d_fx', PM.MO_VIEWPORT_VISIBLE_FLAG)
            if not (fvb and fib and fmesh) then error('fx mesh unavailable') end
            PM.set_batch_info(fmesh, { {
                primitive_type = PM.MO_TRIANGLE_LIST,
                material_index = 0,
                vertex_offset = 0,
                primitives = S3.MAX_FX_QUADS * 2,
                index_offset = 0,
                vertices = 0,
                instances = 1,
            } })
            PM.add_resource(fmesh, decl)
            PM.add_resource(fmesh, fvb)
            PM.add_resource(fmesh, fib)
            PM.set_materials(fmesh, { S3.MATERIAL })
            PM.set_visibility(fmesh, PM.MO_VIEWPORT_CONTEXT, false)
            st.fx_vb, st.fx_ib, st.fx_mesh, st.fx_shown = fvb, fib, fmesh, false
        end)
        if not ok_fx then st.fx_failed = true end
        return true
    end

    local function read_cam_xyz(sr, cam_pos, world, W, V3)
        if type(cam_pos) == 'table' then
            local x = tonumber(cam_pos.x or cam_pos[1])
            local y = tonumber(cam_pos.y or cam_pos[2])
            local z = tonumber(cam_pos.z or cam_pos[3])
            if x and y and z then return x, y, z end
        end
        local Unit = pick_ns(sr, 'Unit')
        if W ~= nil and is_ns(W) and callable(member(W, 'units_by_resource'))
            and Unit ~= nil and is_ns(Unit) and callable(member(Unit, 'world_position')) and world then
            local oku, units = pcall(function() return W.units_by_resource(world, S3.HOST_UNIT) end)
            if oku and type(units) == 'table' then
                for _, cu in pairs(units) do
                    local okp, p = pcall(function() return Unit.world_position(cu, 1) end)
                    if okp and p then
                        if V3 ~= nil and callable(member(V3, 'to_elements')) then
                            local oke, ex, ey, ez = pcall(function() return V3.to_elements(p) end)
                            if oke and tonumber(ex) then return ex, ey, ez end
                        end
                        if type(p) == 'table' and tonumber(p.x or p[1]) then
                            return tonumber(p.x or p[1]), tonumber(p.y or p[2]), tonumber(p.z or p[3])
                        end
                    end
                    break
                end
            end
        end
        if st.centre then return st.centre[1], st.centre[2], st.centre[3] end
        return nil
    end

    function S3.step(state, sr_override)
        if type(state) ~= 'table' then return false end
        local now = tonumber(state.now) or 0
        local sr = sr_override or state.sr or rawget(_G, 'stingray') or rawget(_G, 's3d')
        local world = state.world
        local log_fn = M3.scan3d_log
        local api_ok, PM, RB, W, V3, diag = has_native_api(sr)

        -- Mirror Pulse wave trigger seamlessly if Pulse fired externally (e.g. manual_trigger)
        local p_wave = state.pulse_wave_t0 or (M3.pulse and M3.pulse.state and M3.pulse.state().wave_t0)
        if p_wave and p_wave ~= st.wave_t0 then
            local age_p = now - p_wave
            if age_p >= 0 and (age_p * S3.SPEED) < S3.REACH then
                local wave_gain = state.pulse_wave_gain
                if wave_gain == nil and M3.pulse and type(M3.pulse.state) == 'function' then
                    local ok_ps, ps = pcall(M3.pulse.state)
                    if ok_ps and type(ps) == 'table' then wave_gain = ps.wave_gain end
                end
                S3.start(p_wave, state.me_pos, nil, wave_gain)
            end
        end

        if CFG.pulse_scan == false or CFG.pulse_3d == false or not state.in_mission or state.ui_open then
            st.active = false
            st.strike_fx = 0
            hide(PM, sr)
            hide_fx(PM)
            return false
        end

        local op = max(0, min(1, tonumber(CFG.pulse_alpha) or 1.0))
        if op <= 0.01 then
            st.active = false
            st.strike_fx = 0
            hide(PM, sr)
            hide_fx(PM)
            return false
        end

        -- One-shot forced diagnostics whenever the native API probe fails (or world is missing),
        -- regardless of whether a scan wave is currently expanding.
        if not api_ok or not world then
            if not st.logged_skip and type(log_fn) == 'function' then
                st.logged_skip = true
                local reason
                if api_ok then
                    reason = 'world nil'
                else
                    reason = (not world and 'world nil; ' or '') .. (diag or 'API unavailable')
                end
                pcall(log_fn, 'scan3d: unavailable, skipped (' .. reason .. ')')
            end
            st.active = false
            st.strike_fx = 0
            if st.shown or st.last_radius > 0 then
                fill_quad(0, 0, 0, -35)
                st.last_radius = -1
            end
            hide(PM, sr)
            hide_fx(PM)
            return false
        end

        local radius = -1
        if st.wave_t0 then
            local age = now - st.wave_t0
            if age >= 0 and (age * S3.SPEED) < S3.REACH then
                radius = age * S3.SPEED
            else
                st.wave_t0 = nil
            end
        end

        local fx_q, fx_n = S3.build_fx_quads(state, now)

        if radius <= 0 then
            st.active = false
            if st.shown or st.last_radius > 0 then
                fill_quad(0, 0, 0, -35)
                if st.vb and api_ok and RB then
                    local upd = member(RB, 'update_buffer')
                    if callable(upd) then
                        pcall(upd, st.vb, member(RB, 'RB_FLOAT_COMPONENT'), st.v)
                    end
                end
                st.last_radius = -1
                hide(PM, sr)
            end
            if fx_n == 0 or not st.fx_mesh or st.fx_failed or not api_ok or not world then
                hide_fx(PM)
                return false
            end
        end

        if st.mesh and st.world ~= world then
            S3.drop(false, sr)
        end

        if not st.mesh then
            if st.failed_at and st.failed_world == world and (now >= st.failed_at) and (now - st.failed_at) < S3.RETRY_SEC then
                st.active = false
                return false
            end
            local okc, err = pcall(create, sr, world, PM, RB, W, V3)
            if not okc then
                st.failed_at, st.failed_world, st.active = now, world, false
                S3.drop(true, sr)
                if not st.logged_fail and type(log_fn) == 'function' then
                    st.logged_fail = true
                    pcall(log_fn, 'scan3d: unavailable, falling back to 2D pulse (' .. tostring(err) .. ')')
                end
                return false
            end
            st.failed_at, st.failed_world = nil, nil
            if not st.logged_ok and type(log_fn) == 'function' then
                st.logged_ok = true
                pcall(log_fn, 'scan3d: initialized with ' .. S3.MATERIAL)
            end
        end

        -- Lock centre on first active frame if missing (me_pos -> cam_pos fallback)
        if not st.centre and type(state.me_pos) == 'table' then
            local mx = tonumber(state.me_pos.x or state.me_pos[1])
            local my = tonumber(state.me_pos.y or state.me_pos[2])
            local mz = tonumber(state.me_pos.z or state.me_pos[3])
            if mx and my and mz then st.centre = { mx, my, mz } end
        end
        local cx, cy, cz = read_cam_xyz(sr, state.cam_pos, world, W, V3)
        if not cx then
            st.active = false
            hide(PM, sr)
            hide_fx(PM)
            return false
        end
        if not st.centre then st.centre = { cx, cy, cz } end
        local ctr = st.centre

        -- Gentle fade in/out curve near origin and max reach
        local base_str = max(0.5, min(8.0, tonumber(CFG.pulse_3d_strength) or S3.STRENGTH))
        local k = max(0, min(1, radius / S3.REACH))
        local env = min(1, k * 6.0) * min(1, (1 - k) * 3.2)
        local strength = max(0.05, base_str * (tonumber(st.gain) or 1.0) * env * op)
        if not st.logged_trigger and type(log_fn) == 'function' then
            st.logged_trigger = true
            pcall(log_fn, string.format('scan3d: first trigger centre=(%.1f,%.1f,%.1f) reach=%.1f strength=%.2f width=%.2f gain=%.2f',
                ctr[1], ctr[2], ctr[3], S3.REACH, base_str, S3.WIDTH, tonumber(st.gain) or 1.0))
        end
        fill_quad(ctr[1], ctr[2], ctr[3], radius, st.colour or S3.COLOUR, S3.WIDTH, strength, S3.REACH)

        local b = S3.BOX
        local did_any = false

        if radius > 0 then
            local upd = member(RB, 'update_buffer')
            local set_bb = member(PM, 'set_bounding_box')
            local set_vis = member(PM, 'set_visibility')
            local okv, resv = pcall(upd, st.vb, member(RB, 'RB_FLOAT_COMPONENT'), st.v)
            if okv and resv ~= false then
                local okb, resb = pcall(set_bb, st.mesh, V3(cx - b, cy - b, cz - b), V3(cx + b, cy + b, cz + b))
                if okb and resb ~= false then
                    if not st.shown then
                        local oks, ress = pcall(set_vis, st.mesh, member(PM, 'MO_VIEWPORT_CONTEXT'), true)
                        if oks and ress ~= false then st.shown = true end
                    end
                    st.active = st.shown
                    st.last_radius = radius
                    did_any = st.shown
                end
            end
        end

        -- Update 0-extra-byte secondary FX mesh (mode 0.01 ground rings + mode -20 vertical pillars
        -- + mode 0.01 TD2 amber-orange strike landing rings)
        if st.fx_mesh and not st.fx_failed then
            if fx_n > 0 then
                fill_fx_buffer(fx_q, fx_n, now)
                local upd = member(RB, 'update_buffer')
                local set_bb = member(PM, 'set_bounding_box')
                local set_vis = member(PM, 'set_visibility')
                local okfv, resfv = pcall(upd, st.fx_vb, member(RB, 'RB_FLOAT_COMPONENT'), st.fx_v)
                local okfb, resfb = okfv and resfv ~= false
                    and pcall(set_bb, st.fx_mesh, V3(cx - b, cy - b, cz - b), V3(cx + b, cy + b, cz + b))
                if okfb and resfb ~= false then
                    if not st.fx_shown then
                        local okfs, resfs = pcall(set_vis, st.fx_mesh, member(PM, 'MO_VIEWPORT_CONTEXT'), true)
                        if okfs and resfs ~= false then st.fx_shown = true end
                    end
                    st.fx_live = st.fx_shown
                    did_any = did_any or st.fx_shown
                else
                    st.fx_live = false
                end
            elseif st.fx_shown then
                hide_fx(PM)
                st.fx_live = false
            end
        else
            st.fx_live = false
        end
        return did_any
    end
end
