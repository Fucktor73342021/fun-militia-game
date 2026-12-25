-- ============================================================================
-- FUN MILITIA — Object Pooling System
-- Reusable object pool for bullets, particles, and temporary effects
-- ============================================================================

local M = {}

--- Create a new object pool.
-- @param factory_url URL of the factory component for creating objects
-- @param initial_size Number of objects to pre-create
-- @param max_size Maximum pool capacity
-- @return Pool instance
function M.create(factory_url, initial_size, max_size)
    local pool = {
        factory_url = factory_url,
        available = {},
        active = {},
        max_size = max_size or 256,
        total_created = 0,
    }

    -- Pre-populate pool
    if initial_size and initial_size > 0 then
        for i = 1, initial_size do
            local id = factory.create(factory_url)
            if id then
                msg.post(id, "disable")
                go.set_position(vmath.vector3(-9999, -9999, 0), id)
                table.insert(pool.available, id)
                pool.total_created = pool.total_created + 1
            end
        end
    end

    return pool
end

--- Acquire an object from the pool.
-- Returns an existing inactive object or creates a new one if under max capacity.
-- @param pool The pool instance
-- @param position Initial position (vmath.vector3)
-- @param properties Optional table of properties to set on the object
-- @return Game object ID, or nil if pool is exhausted
function M.acquire(pool, position, properties)
    local id = nil

    if #pool.available > 0 then
        -- Reuse from pool
        id = table.remove(pool.available)
        go.set_position(position or vmath.vector3(0, 0, 0), id)
        msg.post(id, "enable")
    elseif pool.total_created < pool.max_size then
        -- Create new
        id = factory.create(pool.factory_url, position, nil, properties)
        pool.total_created = pool.total_created + 1
    else
        -- Pool exhausted — recycle oldest active
        if #pool.active > 0 then
            id = table.remove(pool.active, 1)
            go.set_position(position or vmath.vector3(0, 0, 0), id)
        end
    end

    if id then
        pool.active[#pool.active + 1] = id
    end

    return id
end

--- Release an object back to the pool.
-- @param pool The pool instance
-- @param id Game object ID to release
function M.release(pool, id)
    -- Remove from active list
    for i, active_id in ipairs(pool.active) do
        if active_id == id then
            table.remove(pool.active, i)
            break
        end
    end

    -- Disable and move offscreen
    msg.post(id, "disable")
    go.set_position(vmath.vector3(-9999, -9999, 0), id)
    table.insert(pool.available, id)
end

--- Release all active objects back to the pool.
-- @param pool The pool instance
function M.release_all(pool)
    for i = #pool.active, 1, -1 do
        local id = pool.active[i]
        msg.post(id, "disable")
        go.set_position(vmath.vector3(-9999, -9999, 0), id)
        table.insert(pool.available, id)
    end
    pool.active = {}
end

--- Destroy all pool objects and reset the pool.
-- @param pool The pool instance
function M.destroy(pool)
    for _, id in ipairs(pool.active) do
        go.delete(id)
    end
    for _, id in ipairs(pool.available) do
        go.delete(id)
    end
    pool.active = {}
    pool.available = {}
    pool.total_created = 0
end

--- Get pool statistics.
-- @param pool The pool instance
-- @return Table with active, available, total counts
function M.stats(pool)
    return {
        active = #pool.active,
        available = #pool.available,
        total = pool.total_created,
        max = pool.max_size,
    }
end

return M
