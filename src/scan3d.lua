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

    -- Fullscreen/world quad vertices (2 triangles, 6 vertices, 10 floats each)
    local CORNERS = { -1, -1, 1, -1, 1, 1, -1, -1, 1, 1, -1, 1 }

    local st = {
        v = {},
        world = nil,
        host = nil,
        decl = nil,
        vb = nil,
        ib = nil,
        mesh = nil,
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

    function S3.drop(world_alive, sr)
        sr = sr or rawget(_G, 'stingray') or rawget(_G, 's3d')
        local PM = sr and sr.ProceduralMesh
        local RB = sr and sr.RenderBuffer
        local W = sr and sr.World
        if st.mesh and world_alive and PM and type(PM.destroy) == 'function' then
            pcall(PM.destroy, st.mesh)
        end
        if st.host and world_alive and st.world and W and type(W.destroy_unit) == 'function' and unit_alive(sr, st.host) then
            pcall(W.destroy_unit, st.world, st.host)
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
            return false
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
        local okv, resv = pcall(RB.update_buffer, st.vb, RB.RB_FLOAT_COMPONENT, st.v)
        if not okv or resv == false then
            st.active = false
            hide(sr)
            return false
        end

        local b = S3.BOX
        local okb, resb = pcall(PM.set_bounding_box, st.mesh, V3(cx - b, cy - b, cz - b), V3(cx + b, cy + b, cz + b))
        if not okb or resb == false then
            st.active = false
            hide(sr)
            return false
        end

        if not st.shown then
            local oks, ress = pcall(PM.set_visibility, st.mesh, PM.MO_VIEWPORT_CONTEXT, true)
            if not oks or ress == false then
                st.active = false
                return false
            end
            st.shown = true
        end

        st.active = true
        st.last_radius = radius
        return true
    end
end
