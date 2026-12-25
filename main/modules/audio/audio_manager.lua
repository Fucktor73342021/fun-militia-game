-- ============================================================================
-- FUN MILITIA — Audio Manager
-- Handles music, SFX, volume control, audio pooling
-- ============================================================================
local M = {}

-- State
local music_playing = false
local music_url = nil
local master_volume = 1.0
local music_volume = 0.7
local sfx_volume = 1.0
local muted = false

-- Sound URLs (set after components are registered)
local sound_urls = {}

--- Initialize audio system
function M.init()
    music_playing = false
    muted = false
end

--- Register a sound component URL
function M.register_sound(name, url)
    sound_urls[name] = url
end

--- Play lobby theme music (looping)
function M.play_lobby_music()
    if music_playing then return end
    local url = sound_urls["lobby_music"]
    if url then
        local gain = muted and 0 or (master_volume * music_volume)
        sound.play(url, { gain = gain })
        music_url = url
        music_playing = true
    end
end

--- Stop lobby music
function M.stop_lobby_music()
    if music_playing and music_url then
        sound.stop(music_url)
        music_playing = false
    end
end

--- Fade out lobby music over duration seconds
function M.fade_out_lobby_music(duration)
    -- Defold doesn't have built-in fade, so we stop immediately
    -- For proper fade, use a coroutine or timer
    M.stop_lobby_music()
end

--- Play a sound effect by name
function M.play_sfx(name, gain_override)
    if muted then return end
    local url = sound_urls[name]
    if url then
        local gain = gain_override or (master_volume * sfx_volume)
        sound.play(url, { gain = gain })
    end
end

--- Play weapon fire sound
function M.play_weapon_fire(sfx_type)
    M.play_sfx("weapon_" .. (sfx_type or "pistol"))
end

--- Play explosion sound
function M.play_explosion()
    M.play_sfx("explosion")
end

--- Play jetpack sound
function M.play_jetpack(is_active)
    if is_active then
        M.play_sfx("jetpack")
    end
end

--- Set master volume (0-1)
function M.set_master_volume(vol)
    master_volume = math.max(0, math.min(1, vol))
end

--- Set music volume (0-1)
function M.set_music_volume(vol)
    music_volume = math.max(0, math.min(1, vol))
    -- Update playing music volume
    if music_playing and music_url then
        sound.set_gain(music_url, master_volume * music_volume)
    end
end

--- Set SFX volume (0-1)
function M.set_sfx_volume(vol)
    sfx_volume = math.max(0, math.min(1, vol))
end

--- Toggle mute
function M.toggle_mute()
    muted = not muted
    if muted then
        if music_playing and music_url then
            sound.set_gain(music_url, 0)
        end
    else
        if music_playing and music_url then
            sound.set_gain(music_url, master_volume * music_volume)
        end
    end
    return muted
end

--- Get current volume settings
function M.get_volumes()
    return {
        master = master_volume,
        music = music_volume,
        sfx = sfx_volume,
        muted = muted
    }
end

--- Handle app lifecycle (pause/resume)
function M.on_app_pause()
    if music_playing and music_url then
        sound.pause(music_url, true)
    end
end

function M.on_app_resume()
    if music_playing and music_url then
        sound.pause(music_url, false)
    end
end

return M
