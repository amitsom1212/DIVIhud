-- DIVIhud 2.8.3 · 3D World-Space Holographic Pulse Scan Wave (`M3.scan3d`).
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
    S3.WIDTH = 1.65         -- wavefront ring width (meters)
    S3.STRENGTH = 3.8       -- shader intensity scalar (daylight readable; scaled by CFG.pulse_3d_strength & pulse_alpha)
    S3.BOX = 6.0            -- camera-centered bounding box half-extent
    S3.COLOUR = { 232, 108, 42 } -- TD2 tactical amber-orange (R, G, B)
    S3.RETRY_SEC = 2.0      -- backoff after creation failure
    S3.MAX_FX_QUADS = 16    -- 0-extra-byte hidden modes: up to 8 rings (0.01) + 8 pillars (-20)
    S3.MODE_RING = 0.01
    S3.MODE_PILLAR = -20

    local RING_RED    = { 208, 69, 62 }
    local RING_PURPLE = { 155, 107, 232 }
    local RING_GOLD   = { 229, 184, 66 }
    local PILLAR_AMB  = { 232, 128, 52 }
    local PILLAR_WHT  = { 220, 228, 236 }

    -- Fullscreen/world quad vertices (2 triangles, 6 vertices, 10 floats each)
    local CORNERS = { -1, -1, 1, -1, 1, 1, -1, -1, 1, 1, -1, 1 }

    local st = {
        v = {},
        fx_v = {},
        fx_quads = {},
        fx_count = 0,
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
        fx_failed = false,
        shown = false,
        failed_at = nil,
        failed_world = nil,
        logged_fail = false,
        logged_ok = false,
        logged_skip = false,
        logged_trigger = false,
        wave_t0 = nil,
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
        if not u or not sr then return false end
        local U = sr.Unit
        if type(U) ~= 'table' or type(U.alive) ~= 'function' then return false end
        local ok, res = pcall(U.alive, u)
        return ok and res == true
    end

    local function hide(sr)
        if not st.shown or not st.mesh then return end
        local PM = sr and sr.ProceduralMesh
        if PM and type(PM.set_visibility) == 'function' then
            local ok, res = pcall(PM.set_visibility, st.mesh, PM.MO_VIEWPORT_CONTEXT, false)
            if ok and res ~= false then st.shown = false end
        else
            st.shown = false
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
            local function push_pillar(px, py, pz, col, w)
                if n >= S3.MAX_FX_QUADS then return end
                px, py = tonumber(px), tonumber(py)
                if not (px and py) then return end
                n = n + 1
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
        for i = #q, n + 1, -1 do q[i] = nil end
        st.fx_count = n
        return q, n
    end

    function S3.drop(world_alive, sr)
        sr = sr or rawget(_G, 'stingray') or rawget(_G, 's3d')
        local PM = sr and sr.ProceduralMesh
        local RB = sr and sr.RenderBuffer
        local W = sr and sr.World
        if st.fx_mesh and world_alive and PM and type(PM.destroy) == 'function' then
            pcall(PM.destroy, st.fx_mesh)
        end
        if st.mesh and world_alive and PM and type(PM.destroy) == 'function' then
            pcall(PM.destroy, st.mesh)
        end
        if st.host and world_alive and st.world and W and type(W.destroy_unit) == 'function' and unit_alive(sr, st.host) then
            pcall(W.destroy_unit, st.world, st.host)
        end
        if st.fx_ib and RB and type(RB.destroy_buffer) == 'function' then
            pcall(RB.destroy_buffer, st.fx_ib)
        end
        if st.fx_vb and RB and type(RB.destroy_buffer) == 'function' then
            pcall(RB.destroy_buffer, st.fx_vb)
        end
        if st.ib and RB and type(RB.destroy_buffer) == 'function' then
            pcall(RB.destroy_buffer, st.ib)
        end
        if st.vb and RB and type(RB.destroy_buffer) == 'function' then
            pcall(RB.destroy_buffer, st.vb)
        end
        if st.decl and RB and type(RB.destroy_description) == 'function' then
            pcall(RB.destroy_description, st.decl)
        end
        st.world, st.host, st.decl, st.vb, st.ib, st.mesh = nil, nil, nil, nil, nil, nil
        st.fx_vb, st.fx_ib, st.fx_mesh, st.fx_shown, st.fx_failed = nil, nil, nil, false, false
        st.shown, st.active, st.last_radius = false, false, -1
    end

    function S3.stop()
        st.wave_t0 = nil
        st.active = false
        st.last_radius = -1
        fill_quad(0, 0, 0, -35)
    end

    function S3.start(now, pos, col)
        now = tonumber(now) or 0
        st.wave_t0 = now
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

    local function has_native_api(sr)
        if type(sr) ~= 'table' then return false end
        local PM, RB, W, V3 = sr.ProceduralMesh, sr.RenderBuffer, sr.World, sr.Vector3
        if type(PM) ~= 'table' or type(RB) ~= 'table' or type(W) ~= 'table' then return false end
        if type(PM.create) ~= 'function' or type(PM.set_materials) ~= 'function'
            or type(PM.set_visibility) ~= 'function' or type(PM.set_bounding_box) ~= 'function'
            or type(PM.set_batch_info) ~= 'function' or type(PM.add_resource) ~= 'function' then
            return false
        end
        if type(RB.format) ~= 'function' or type(RB.create_description) ~= 'function'
            or type(RB.create_buffer) ~= 'function' or type(RB.update_buffer) ~= 'function' then
            return false
        end
        if type(W.spawn_unit) ~= 'function' or type(V3) ~= 'function' then
            return false
        end
        return true
    end

    local function create(sr, world)
        local PM, RB, W, V3 = sr.ProceduralMesh, sr.RenderBuffer, sr.World, sr.Vector3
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

    local function read_cam_xyz(sr, cam_pos, world)
        if type(cam_pos) == 'table' then
            local x = tonumber(cam_pos.x or cam_pos[1])
            local y = tonumber(cam_pos.y or cam_pos[2])
            local z = tonumber(cam_pos.z or cam_pos[3])
            if x and y and z then return x, y, z end
        end
        if sr and type(sr.World) == 'table' and type(sr.World.units_by_resource) == 'function'
            and type(sr.Unit) == 'table' and type(sr.Unit.world_position) == 'function' and world then
            local oku, units = pcall(sr.World.units_by_resource, world, S3.HOST_UNIT)
            if oku and type(units) == 'table' then
                for _, cu in pairs(units) do
                    local okp, p = pcall(sr.Unit.world_position, cu, 1)
                    if okp and p then
                        local M4 = sr.Vector3
                        if M4 and type(M4.to_elements) == 'function' then
                            local oke, ex, ey, ez = pcall(M4.to_elements, p)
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

        -- Mirror Pulse wave trigger seamlessly if Pulse fired externally (e.g. manual_trigger)
        local p_wave = state.pulse_wave_t0 or (M3.pulse and M3.pulse.state and M3.pulse.state().wave_t0)
        if p_wave and p_wave ~= st.wave_t0 then
            local age_p = now - p_wave
            if age_p >= 0 and (age_p * S3.SPEED) < S3.REACH then
                S3.start(p_wave, state.me_pos)
            end
        end

        if CFG.pulse_scan == false or CFG.pulse_3d == false or not state.in_mission or state.ui_open then
            st.active = false
            hide(sr)
            return false
        end

        local op = max(0, min(1, tonumber(CFG.pulse_alpha) or 1.0))
        if op <= 0.01 then
            st.active = false
            hide(sr)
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
                if st.vb and sr and sr.RenderBuffer then
                    pcall(sr.RenderBuffer.update_buffer, st.vb, sr.RenderBuffer.RB_FLOAT_COMPONENT, st.v)
                end
                st.last_radius = -1
                hide(sr)
            end
            if fx_n == 0 or not st.fx_mesh or st.fx_failed or not has_native_api(sr) or not world then
                if st.fx_shown and st.fx_mesh and sr and sr.ProceduralMesh then
                    pcall(sr.ProceduralMesh.set_visibility, st.fx_mesh, sr.ProceduralMesh.MO_VIEWPORT_CONTEXT, false)
                    st.fx_shown = false
                end
                return false
            end
        end

        if not has_native_api(sr) or not world then
            if not st.logged_skip and type(log_fn) == 'function' then
                st.logged_skip = true
                local reason = not world and 'world nil' or 'ProceduralMesh/RenderBuffer API missing'
                pcall(log_fn, 'scan3d: unavailable, skipped (' .. reason .. ')')
            end
            st.active = false
            return false
        end

        if st.mesh and st.world ~= world then
            S3.drop(false, sr)
        end

        if not st.mesh then
            if st.failed_at and st.failed_world == world and (now >= st.failed_at) and (now - st.failed_at) < S3.RETRY_SEC then
                st.active = false
                return false
            end
            local okc, err = pcall(create, sr, world)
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
        local cx, cy, cz = read_cam_xyz(sr, state.cam_pos, world)
        if not cx then
            st.active = false
            hide(sr)
            return false
        end
        if not st.centre then st.centre = { cx, cy, cz } end
        local ctr = st.centre

        -- Gentle fade in/out curve near origin and max reach
        local base_str = max(0.5, min(8.0, tonumber(CFG.pulse_3d_strength) or S3.STRENGTH))
        local k = max(0, min(1, radius / S3.REACH))
        local env = min(1, k * 6.0) * min(1, (1 - k) * 3.2)
        local strength = max(0.05, base_str * env * op)
        if not st.logged_trigger and type(log_fn) == 'function' then
            st.logged_trigger = true
            pcall(log_fn, string.format('scan3d: first trigger centre=(%.1f,%.1f,%.1f) reach=%.1f strength=%.2f',
                ctr[1], ctr[2], ctr[3], S3.REACH, base_str))
        end
        fill_quad(ctr[1], ctr[2], ctr[3], radius, st.colour or S3.COLOUR, S3.WIDTH, strength, S3.REACH)

        local RB, PM, V3 = sr.RenderBuffer, sr.ProceduralMesh, sr.Vector3
        local b = S3.BOX
        local did_any = false

        if radius > 0 then
            local okv, resv = pcall(RB.update_buffer, st.vb, RB.RB_FLOAT_COMPONENT, st.v)
            if okv and resv ~= false then
                local okb, resb = pcall(PM.set_bounding_box, st.mesh, V3(cx - b, cy - b, cz - b), V3(cx + b, cy + b, cz + b))
                if okb and resb ~= false then
                    if not st.shown then
                        local oks, ress = pcall(PM.set_visibility, st.mesh, PM.MO_VIEWPORT_CONTEXT, true)
                        if oks and ress ~= false then st.shown = true end
                    end
                    st.active = st.shown
                    st.last_radius = radius
                    did_any = st.shown
                end
            end
        end

        -- Update 0-extra-byte secondary FX mesh (mode 0.01 ground rings + mode -20 vertical pillars)
        if st.fx_mesh and not st.fx_failed then
            if fx_n > 0 then
                fill_fx_buffer(fx_q, fx_n, now)
                local okfv = pcall(RB.update_buffer, st.fx_vb, RB.RB_FLOAT_COMPONENT, st.fx_v)
                local okfb = okfv and pcall(PM.set_bounding_box, st.fx_mesh, V3(cx - b, cy - b, cz - b), V3(cx + b, cy + b, cz + b))
                if okfb then
                    if not st.fx_shown then
                        local okfs = pcall(PM.set_visibility, st.fx_mesh, PM.MO_VIEWPORT_CONTEXT, true)
                        if okfs then st.fx_shown = true end
                    end
                    did_any = did_any or st.fx_shown
                end
            elseif st.fx_shown then
                pcall(PM.set_visibility, st.fx_mesh, PM.MO_VIEWPORT_CONTEXT, false)
                st.fx_shown = false
            end
        end
        return did_any
    end
end
