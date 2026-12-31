-- The save survives being damaged: a crash or a full disk in the middle of writing it.
local Serialize = require("src.core.serialize")

return function(t)
  local files, fails
  local was = love
  local function fresh()
    files, fails = {}, {}
    love = { filesystem = {
      getInfo = function(name) return files[name] and { type = "file", size = #files[name] } or nil end,
      read = function(name) return files[name] end,
      write = function(name, text)
        if fails[name] then files[name] = text:sub(1, fails[name]); return false, "disk full" end
        files[name] = text
        return true
      end,
    } }
    package.loaded["src.core.save"] = nil
    return require("src.core.save")
  end
  local function again()
    package.loaded["src.core.save"] = nil
    local Save = require("src.core.save")
    Save.load()
    return Save
  end

  t.test("save: what was written comes back, with what's new filled in", function()
    local Save = fresh()
    Save.load()
    Save.data.brains = 120
    Save.unlock("chef")
    Save.write()
    local back = again()
    t.eq(back.data.brains, 120)
    t.truthy(back.isUnlocked("chef"))
    files["save.lua"] = "return { brains = 7 }"
    t.eq(again().data.settings.musicVolume, 0.8)
  end)

  t.test("save: cut short while writing, the one before is used", function()
    local Save = fresh()
    Save.load()
    Save.data.brains = 500
    Save.write()
    Save.data.brains = 510
    fails["save.lua"] = 20
    Save.write()
    fails["save.lua"] = nil
    local back = again()
    t.eq(back.data.brains, 500)
    back.write()
    t.eq(again().data.brains, 500)
  end)

  t.test("save: a damaged one is never taken for the last good one, however often it's written", function()
    local Save = fresh()
    Save.load()
    Save.data.brains = 500
    Save.write()
    Save.write()
    files["save.lua"] = "return { brains = 5"
    t.eq(again().data.brains, 500)
    files["save.lua"] = "return 12"
    t.eq(again().data.brains, 500)
  end)

  t.test("save: when nothing can be read the game starts, and the damaged file is kept", function()
    fresh()
    files["save.lua"] = "return { brains = 900, meta = {"
    local Save = again()
    t.eq(Save.data.brains, 0)
    Save.write()
    Save.write()
    local kept = false
    for name, text in pairs(files) do kept = kept or (name ~= "save.lua" and text == "return { brains = 900, meta = {") end
    t.truthy(kept, "the damaged save is gone")
  end)

  t.test("save: deleted to start again, it starts again", function()
    local Save = fresh()
    Save.load()
    Save.data.brains = 500
    Save.write()
    Save.write()
    files["save.lua"] = nil
    t.eq(again().data.brains, 0)
  end)

  love = was
end
