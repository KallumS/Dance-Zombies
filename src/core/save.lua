-- Persistent profile: rotting brains, meta upgrades, unlocks, lifetime stats, settings.
-- Stored as save.lua in the LÖVE save directory (love.filesystem.getSaveDirectory()),
-- with the one before it beside it (save-before.lua) in case it's damaged.
local Serialize = require("src.core.serialize")
local U = require("src.core.util")

local Save = {}

local FILE = "save.lua"
local BACKUP = "save-before.lua" -- the last whole one but this
local VERSION = 1

local DEFAULT = {
  version = VERSION,
  brains = 0,
  meta = {},            -- upgrade id -> rank
  unlocked = {},        -- unlock id -> true (characters, stages, weapons, modes)
  achievements = {},    -- achievement id -> true
  stats = { totalKills = 0, bestKills = 0, runs = 0, brainsEarned = 0, ruinsFound = 0, evolutions = 0, completions = 0 },
  settings = { musicVolume = 0.8, sfxVolume = 0.8, audioOffsetMs = 0, fullscreen = false, showBeatGrid = false },
}

Save.data = U.deepcopy(DEFAULT)

-- Fill any keys missing from an older save with defaults.
local function merge(into, defaults)
  for k, v in pairs(defaults) do
    if into[k] == nil then into[k] = U.deepcopy(v)
    elseif type(v) == "table" and type(into[k]) == "table" then merge(into[k], v) end
  end
end

-- What a file holds, if it's a whole save.
local function readable(name)
  local src = love.filesystem.getInfo(name) and love.filesystem.read(name)
  local data = src and Serialize.decode(src)
  if type(data) == "table" then return data, src end
  return nil, src
end

-- A save that can't be read is put aside under a name of its own, never written over.
local function keepDamaged(src)
  local n = 1
  while love.filesystem.getInfo("save-damaged-" .. n .. ".lua") do n = n + 1 end
  love.filesystem.write("save-damaged-" .. n .. ".lua", src)
end

function Save.load()
  local data, src = readable(FILE)
  if src and not data then -- none at all is a new player, or one who deleted it to start again
    print("[save] save file unreadable, looking for the one before")
    if not Save.readonly then keepDamaged(src) end
    data = readable(BACKUP)
  end
  if data then merge(data, DEFAULT) end
  Save.data = data or U.deepcopy(DEFAULT)
end

Save.readonly = false -- set by the autotest so bots never touch the real save

function Save.write()
  if Save.readonly then return end
  -- The one there is kept first, if it's whole: LÖVE can't swap files, and a crash or a full
  -- disk in the middle of writing leaves half of one.
  local whole, src = readable(FILE)
  if whole then love.filesystem.write(BACKUP, src) end
  local ok, err = love.filesystem.write(FILE, Serialize.encode(Save.data))
  if not ok then print("[save] write failed: " .. tostring(err)) end
end

function Save.reset()
  local settings = Save.data.settings
  Save.data = U.deepcopy(DEFAULT)
  Save.data.settings = settings
  Save.write()
end

function Save.isUnlocked(id) return Save.data.unlocked[id] == true end
function Save.unlock(id) Save.data.unlocked[id] = true end
function Save.metaRank(id) return Save.data.meta[id] or 0 end

return Save
